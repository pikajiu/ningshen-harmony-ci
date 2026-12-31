import preferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';
import { StateKeys } from '@ns/core';
import {
  CompanionStoredState,
  DEFAULT_COMPANION_ORIGIN,
  createEmptyCompanionState
} from './CompanionModels';
import {
  isPartnerPresenceStale,
  resolveCompanionOrigin,
  sanitizeCompanionCoat,
  sanitizeCompanionTails
} from './CompanionProtocol';

const STORE_NAME: string = 'companion';

/**
 * 联网共修独立本地存储（与 StudyStore 完全隔离）。
 * 仅在用户主动同意后写入账号令牌与搭子临时展示快照。
 */
export class CompanionStore {
  private static cached: CompanionStoredState | undefined = undefined;

  private static open(context: common.Context): preferences.Preferences {
    const options: preferences.Options = { name: STORE_NAME };
    return preferences.getPreferencesSync(context, options);
  }

  static load(context: common.Context): CompanionStoredState {
    if (CompanionStore.cached !== undefined) {
      return CompanionStore.cached;
    }
    const store: preferences.Preferences = CompanionStore.open(context);
    const state: CompanionStoredState = {
      token: store.getSync('token', '') as string,
      consentedPolicyVersion: store.getSync('consentedPolicyVersion', '') as string,
      origin: resolveCompanionOrigin(store.getSync('origin', '') as string, DEFAULT_COMPANION_ORIGIN),
      userId: store.getSync('userId', '') as string,
      nickname: store.getSync('nickname', '') as string,
      paired: store.getSync('paired', false) as boolean,
      partnerId: store.getSync('partnerId', '') as string,
      partnerNickname: store.getSync('partnerNickname', '') as string,
      partnerCoat: sanitizeCompanionCoat(store.getSync('partnerCoat', 'snow') as string),
      partnerTails: sanitizeCompanionTails(store.getSync('partnerTails', 1) as number),
      partnerState: store.getSync('partnerState', 'offline') as string,
      partnerElapsed: store.getSync('partnerElapsed', 0) as number,
      partnerUpdatedAt: store.getSync('partnerUpdatedAt', 0) as number,
      sharingEnabled: store.getSync('sharingEnabled', true) as boolean,
      interactionMode: store.getSync('interactionMode', 'live') as string,
      entitlementStatus: store.getSync('entitlementStatus', 'none') as string
    };
    CompanionStore.cached = state;
    CompanionStore.syncToAppStorage(state);
    return state;
  }

  static async save(context: common.Context, state: CompanionStoredState): Promise<void> {
    CompanionStore.cached = state;
    const store: preferences.Preferences = CompanionStore.open(context);
    store.putSync('token', state.token);
    store.putSync('consentedPolicyVersion', state.consentedPolicyVersion);
    store.putSync('origin', state.origin);
    store.putSync('userId', state.userId);
    store.putSync('nickname', state.nickname);
    store.putSync('paired', state.paired);
    store.putSync('partnerId', state.partnerId);
    store.putSync('partnerNickname', state.partnerNickname);
    store.putSync('partnerCoat', state.partnerCoat);
    store.putSync('partnerTails', state.partnerTails);
    store.putSync('partnerState', state.partnerState);
    store.putSync('partnerElapsed', state.partnerElapsed);
    store.putSync('partnerUpdatedAt', state.partnerUpdatedAt);
    store.putSync('sharingEnabled', state.sharingEnabled);
    store.putSync('interactionMode', state.interactionMode);
    store.putSync('entitlementStatus', state.entitlementStatus);
    await store.flush();
    CompanionStore.syncToAppStorage(state);
  }

  static async clearAccount(context: common.Context): Promise<void> {
    const empty: CompanionStoredState = createEmptyCompanionState();
    await CompanionStore.save(context, empty);
  }

  static syncToAppStorage(state: CompanionStoredState): void {
    const nowMs: number = Date.now();
    const stale: boolean = isPartnerPresenceStale(state.partnerUpdatedAt, nowMs);
    AppStorage.setOrCreate<boolean>(StateKeys.COMPANION_CONSENTED, state.consentedPolicyVersion.length > 0);
    AppStorage.setOrCreate<boolean>(StateKeys.COMPANION_PAIRED, state.paired);
    AppStorage.setOrCreate<string>(StateKeys.COMPANION_ORIGIN, state.origin);
    AppStorage.setOrCreate<string>(StateKeys.PARTNER_NICKNAME, state.partnerNickname);
    AppStorage.setOrCreate<string>(StateKeys.PARTNER_STATE, stale && state.partnerState !== 'dormant' ? 'offline' : state.partnerState);
    AppStorage.setOrCreate<string>(StateKeys.PARTNER_COAT, sanitizeCompanionCoat(state.partnerCoat));
    AppStorage.setOrCreate<number>(StateKeys.PARTNER_TAILS, sanitizeCompanionTails(state.partnerTails));
    AppStorage.setOrCreate<number>(StateKeys.PARTNER_ELAPSED, stale ? 0 : state.partnerElapsed);
    AppStorage.setOrCreate<number>(StateKeys.PARTNER_UPDATED_AT, state.partnerUpdatedAt);
    AppStorage.setOrCreate<boolean>(StateKeys.PARTNER_STALE, stale);
    AppStorage.setOrCreate<string>(StateKeys.COMPANION_ENTITLEMENT, state.entitlementStatus);
  }

  static getCached(): CompanionStoredState {
    if (CompanionStore.cached !== undefined) {
      return CompanionStore.cached;
    }
    return createEmptyCompanionState();
  }
}
