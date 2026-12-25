import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CompanionClient } from './CompanionClient';
import {
  COMPANION_POLICY_VERSION,
  HEARTBEAT_INTERVAL_MS,
  CompanionInteractionItem,
  CompanionInteractionsResponse,
  CompanionMeResponse,
  CompanionPresenceResponse,
  CompanionStoredState
} from './CompanionModels';
import {
  effectivePartnerState,
  interactionNotice,
  makeSessionId,
  sanitizeCompanionCoat,
  sanitizeCompanionTails
} from './CompanionProtocol';
import { CompanionStore } from './CompanionStore';
import { WidgetSync } from './WidgetSync';

const TAG: string = 'CompanionSync';

/**
 * 联网共修运行态同步器：
 * - 未同意或未配对时直接早退，绝不发起任何网络请求；
 * - 所有网络异常内部降级，永不阻塞单机计时与结算。
 */
export class CompanionSync {
  private static currentSessionId: string = '';
  private static sessionStartedAt: number = 0;
  private static lastHeartbeatAt: number = 0;
  private static lastInteractionId: string = '';
  private static initialized: boolean = false;

  static createClient(state: CompanionStoredState): CompanionClient | undefined {
    if (state.consentedPolicyVersion !== COMPANION_POLICY_VERSION || state.token.length === 0) {
      return undefined;
    }
    if (state.origin.length === 0) {
      return undefined;
    }
    return new CompanionClient(state.origin, state.consentedPolicyVersion, state.token);
  }

  static async refresh(context: common.Context): Promise<void> {
    const state: CompanionStoredState = CompanionStore.load(context);
    const client: CompanionClient | undefined = CompanionSync.createClient(state);
    if (client === undefined) {
      CompanionStore.syncToAppStorage(state);
      return;
    }
    try {
      const me: CompanionMeResponse = await client.getMe();
      state.userId = me.user.id;
      state.nickname = me.user.nickname;
      state.entitlementStatus = me.entitlement.status;
      if (me.space !== null && me.space.partner !== null) {
        state.paired = true;
        state.partnerId = me.space.partner.id;
        state.partnerNickname = me.space.partner.nickname;
        state.partnerCoat = sanitizeCompanionCoat(me.space.partner.foxCoat);
        state.partnerTails = sanitizeCompanionTails(me.space.partner.foxTails);
        state.sharingEnabled = me.space.sharingEnabled;
        state.interactionMode = me.space.interactionMode;

        const presence: CompanionPresenceResponse = await client.getPresence();
        if (presence.partner !== null) {
          state.partnerState = effectivePartnerState(
            presence.partner.state,
            presence.partner.updatedAt ?? 0,
            presence.serverTime,
            presence.partner.sharingEnabled !== false,
            presence.entitlementStatus ?? state.entitlementStatus
          );
          state.partnerElapsed = presence.partner.elapsedSeconds ?? 0;
          state.partnerUpdatedAt = presence.partner.updatedAt ?? 0;
        }
      } else {
        state.paired = false;
        state.partnerId = '';
        state.partnerNickname = '';
        state.partnerState = 'offline';
        state.partnerElapsed = 0;
        state.partnerUpdatedAt = 0;
      }
      await CompanionStore.save(context, state);
      await WidgetSync.push(context);
    } catch (e) {
      CompanionStore.syncToAppStorage(state);
      hilog.warn(0x0000, TAG, '同步同桌状态失败（已降级离线）：%{public}s', String(e));
    }
  }

  static async onFocusStarted(context: common.Context): Promise<void> {
    const state: CompanionStoredState = CompanionStore.load(context);
    if (!state.paired || !state.sharingEnabled) {
      CompanionSync.currentSessionId = '';
      CompanionSync.sessionStartedAt = 0;
      return;
    }
    const client: CompanionClient | undefined = CompanionSync.createClient(state);
    if (client === undefined) { return; }
    const nowMs: number = Date.now();
    CompanionSync.currentSessionId = makeSessionId(nowMs);
    CompanionSync.sessionStartedAt = nowMs;
    CompanionSync.lastHeartbeatAt = nowMs;
    CompanionSync.initialized = true;
    try {
      await client.updatePresence('focusing', CompanionSync.currentSessionId, nowMs, 0);
    } catch (e) {
      hilog.warn(0x0000, TAG, '开始专注状态上报失败：%{public}s', String(e));
    }
  }

  static async onFocusHeartbeat(context: common.Context, elapsedSeconds: number): Promise<void> {
    if (!CompanionSync.initialized || CompanionSync.currentSessionId.length === 0) {
      return;
    }
    const nowMs: number = Date.now();
    if (nowMs - CompanionSync.lastHeartbeatAt < HEARTBEAT_INTERVAL_MS) {
      return;
    }
    const state: CompanionStoredState = CompanionStore.load(context);
    if (!state.paired || !state.sharingEnabled) {
      return;
    }
    const client: CompanionClient | undefined = CompanionSync.createClient(state);
    if (client === undefined) { return; }
    CompanionSync.lastHeartbeatAt = nowMs;
    try {
      await client.updatePresence(
        'focusing',
        CompanionSync.currentSessionId,
        CompanionSync.sessionStartedAt,
        Math.max(0, Math.floor(elapsedSeconds))
      );
    } catch (e) {
      hilog.warn(0x0000, TAG, '专注心跳上报失败：%{public}s', String(e));
    }
  }

  static async onFocusPaused(context: common.Context, elapsedSeconds: number): Promise<void> {
    if (!CompanionSync.initialized || CompanionSync.currentSessionId.length === 0) {
      return;
    }
    const state: CompanionStoredState = CompanionStore.load(context);
    if (!state.paired || !state.sharingEnabled) {
      return;
    }
    const client: CompanionClient | undefined = CompanionSync.createClient(state);
    if (client === undefined) { return; }
    try {
      await client.updatePresence(
        'paused',
        CompanionSync.currentSessionId,
        CompanionSync.sessionStartedAt,
        Math.max(0, Math.floor(elapsedSeconds))
      );
    } catch (e) {
      hilog.warn(0x0000, TAG, '暂离状态上报失败：%{public}s', String(e));
    }
  }

  static async onFocusFinished(context: common.Context, effectiveMinutes: number): Promise<void> {
    const sessionId: string = CompanionSync.currentSessionId;
    const startedAt: number = CompanionSync.sessionStartedAt;
    CompanionSync.currentSessionId = '';
    CompanionSync.sessionStartedAt = 0;
    CompanionSync.initialized = false;

    const state: CompanionStoredState = CompanionStore.load(context);
    if (!state.paired) {
      return;
    }
    const client: CompanionClient | undefined = CompanionSync.createClient(state);
    if (client === undefined) { return; }
    const nowMs: number = Date.now();
    const safeMinutes: number = Math.floor(effectiveMinutes);
    try {
      if (state.sharingEnabled && sessionId.length > 0) {
        await client.updatePresence('finished', sessionId, startedAt, Math.max(0, safeMinutes * 60));
      }
      if (safeMinutes >= 1 && sessionId.length > 0) {
        const tzOffsetMinutes: number = -new Date(nowMs).getTimezoneOffset();
        await client.recordWeeklyRound(sessionId, nowMs, safeMinutes, tzOffsetMinutes);
      }
    } catch (e) {
      hilog.warn(0x0000, TAG, '轮末状态/周签上报失败：%{public}s', String(e));
    }
  }

  static async pollLiveInteraction(context: common.Context): Promise<string> {
    const state: CompanionStoredState = CompanionStore.load(context);
    if (!state.paired || state.interactionMode !== 'live') {
      return '';
    }
    const client: CompanionClient | undefined = CompanionSync.createClient(state);
    if (client === undefined) { return ''; }
    try {
      const res: CompanionInteractionsResponse = await client.listInteractions();
      if (res.items.length === 0) {
        return '';
      }
      const newest: CompanionInteractionItem = res.items[0];
      if (CompanionSync.lastInteractionId.length === 0) {
        CompanionSync.lastInteractionId = newest.id;
        return '';
      }
      if (newest.id === CompanionSync.lastInteractionId) {
        return '';
      }
      CompanionSync.lastInteractionId = newest.id;
      return interactionNotice(newest.type, state.partnerNickname);
    } catch (e) {
      return '';
    }
  }
}
