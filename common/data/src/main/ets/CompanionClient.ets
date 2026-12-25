import { http } from '@kit.NetworkKit';
import {
  COMPANION_POLICY_VERSION,
  CompanionApiError,
  CompanionAuthResponse,
  CompanionBlockPayload,
  CompanionClaimResponse,
  CompanionEntitlement,
  CompanionErrorBody,
  CompanionHttpRequest,
  CompanionHttpResponse,
  CompanionHttpTransport,
  CompanionHuaweiAuthPayload,
  CompanionInteractionPayload,
  CompanionInteractionsResponse,
  CompanionInviteCodePayload,
  CompanionInviteCreatePayload,
  CompanionInviteCreated,
  CompanionInvitePreview,
  CompanionMeResponse,
  CompanionPreferencesPayload,
  CompanionPresencePayload,
  CompanionPresenceResponse,
  CompanionProfilePayload,
  CompanionReportPayload,
  CompanionSpace,
  CompanionUser,
  CompanionWeeklyRoundPayload,
  CompanionWeeklySummary
} from './CompanionModels';
import {
  assertCompanionConsent,
  buildInteractionPayload,
  buildPresencePayload,
  buildProfilePayload,
  buildReportPayload,
  buildWeeklyRoundPayload,
  isValidCompanionOrigin,
  isValidInteractionMode,
  isValidInviteCode,
  normalizeCompanionOrigin
} from './CompanionProtocol';

const DEFAULT_TIMEOUT_MS: number = 8000;

function toHttpMethod(method: string): http.RequestMethod {
  if (method === 'POST') { return http.RequestMethod.POST; }
  if (method === 'PUT') { return http.RequestMethod.PUT; }
  if (method === 'PATCH') { return http.RequestMethod.PATCH; }
  if (method === 'DELETE') { return http.RequestMethod.DELETE; }
  return http.RequestMethod.GET;
}

class HarmonyHttpTransport implements CompanionHttpTransport {
  async send(req: CompanionHttpRequest): Promise<CompanionHttpResponse> {
    const options: http.HttpRequestOptions = {
      method: toHttpMethod(req.method),
      header: req.headers,
      extraData: req.body.length > 0 ? req.body : undefined,
      usingCache: false,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: req.timeoutMs,
      readTimeout: req.timeoutMs,
      maxLimit: 32768
    };
    const client: http.HttpRequest = http.createHttp();
    try {
      const response: http.HttpResponse = await client.request(req.url, options);
      const raw: string = typeof response.result === 'string' ? response.result : String(response.result ?? '');
      const result: CompanionHttpResponse = {
        status: response.responseCode,
        body: raw
      };
      return result;
    } catch (e) {
      throw new CompanionApiError(0, 'network_error', '暂时连不上服务器');
    } finally {
      client.destroy();
    }
  }
}

export interface CompanionUserWrapper {
  user: CompanionUser;
}

export interface CompanionInteractionCreated {
  id: string;
  type: string;
  suppressed: boolean;
  deferredUntilRoundEnd: boolean;
  createdAt: number;
}

export interface CompanionWeeklyRoundResult {
  recorded: boolean;
  idempotent: boolean;
  weekKey: string;
}

export interface CompanionOkResult {
  ok?: boolean;
  revoked?: boolean;
  deleted?: boolean;
  left?: boolean;
  spaceId?: string;
  blocked?: boolean;
  unblocked?: boolean;
  reportId?: string;
}

export interface CompanionPresenceAck {
  state: string;
  sessionId: string | null;
  startedAt: number | null;
  elapsedSeconds: number;
  updatedAt: number;
}

export class CompanionClient {
  private readonly origin: string;
  private readonly consentedPolicyVersion: string;
  private readonly token: string;
  private readonly allowLocalhost: boolean;
  private readonly transport: CompanionHttpTransport;

  constructor(
    origin: string,
    consentedPolicyVersion: string,
    token: string,
    transport?: CompanionHttpTransport,
    allowLocalhost: boolean = false
  ) {
    this.origin = normalizeCompanionOrigin(origin);
    this.consentedPolicyVersion = consentedPolicyVersion;
    this.token = token;
    this.allowLocalhost = allowLocalhost;
    this.transport = transport !== undefined ? transport : new HarmonyHttpTransport();
  }

  private ensureReady(): void {
    // 硬熔断：未同意当前隐私政策版本前，严禁触发任何网络请求
    assertCompanionConsent(this.consentedPolicyVersion);
    if (!isValidCompanionOrigin(this.origin, this.allowLocalhost)) {
      throw new CompanionApiError(0, 'unconfigured_origin', '共修服务地址尚未配置');
    }
  }

  private async request<T>(method: string, path: string, bodyJson: string, needsAuth: boolean): Promise<T> {
    this.ensureReady();
    if (needsAuth && this.token.length === 0) {
      throw new CompanionApiError(401, 'unauthorized', '尚未登录');
    }
    const headers: Record<string, string> = {
      'Accept': 'application/json'
    };
    if (bodyJson.length > 0) {
      headers['Content-Type'] = 'application/json';
    }
    if (needsAuth) {
      headers['Authorization'] = `Bearer ${this.token}`;
    }
    const req: CompanionHttpRequest = {
      url: `${this.origin}${path}`,
      method: method,
      headers: headers,
      body: bodyJson,
      timeoutMs: DEFAULT_TIMEOUT_MS
    };
    const res: CompanionHttpResponse = await this.transport.send(req);
    if (res.status < 200 || res.status >= 300) {
      let code: string = 'http_error';
      try {
        const parsed: CompanionErrorBody = JSON.parse(res.body) as CompanionErrorBody;
        if (parsed.error !== undefined && parsed.error.length > 0) {
          code = parsed.error;
        }
      } catch (e) {
        code = 'http_error';
      }
      throw new CompanionApiError(res.status, code, code);
    }
    return JSON.parse(res.body) as T;
  }

  async loginWithHuawei(
    authorizationCode: string,
    nickname: string,
    foxCoat: string,
    foxTails: number
  ): Promise<CompanionAuthResponse> {
    const profile: CompanionProfilePayload = buildProfilePayload(nickname, foxCoat, foxTails);
    const payload: CompanionHuaweiAuthPayload = {
      authorizationCode: authorizationCode.trim(),
      consentPolicyVersion: COMPANION_POLICY_VERSION,
      nickname: profile.nickname,
      foxCoat: profile.foxCoat,
      foxTails: profile.foxTails
    };
    return this.request<CompanionAuthResponse>('POST', '/v1/auth/huawei', JSON.stringify(payload), false);
  }

  async getMe(): Promise<CompanionMeResponse> {
    return this.request<CompanionMeResponse>('GET', '/v1/me', '', true);
  }

  async updateProfile(
    nickname: string | undefined,
    foxCoat: string | undefined,
    foxTails: number | undefined
  ): Promise<CompanionUserWrapper> {
    const payload: CompanionProfilePayload = buildProfilePayload(nickname, foxCoat, foxTails);
    return this.request<CompanionUserWrapper>('PATCH', '/v1/me/profile', JSON.stringify(payload), true);
  }

  async createInvite(note: string): Promise<CompanionInviteCreated> {
    const trimmed: string = note.trim();
    const payload: CompanionInviteCreatePayload = trimmed.length > 0 ? { note: trimmed } : {};
    return this.request<CompanionInviteCreated>('POST', '/v1/invites', JSON.stringify(payload), true);
  }

  async revokeInvite(inviteId: string): Promise<CompanionOkResult> {
    return this.request<CompanionOkResult>('DELETE', `/v1/invites/${encodeURIComponent(inviteId)}`, '', true);
  }

  async previewInvite(code: string): Promise<CompanionInvitePreview> {
    if (!isValidInviteCode(code)) {
      throw new CompanionApiError(400, 'invalid_code', '请输入 6 位数字邀请码');
    }
    const payload: CompanionInviteCodePayload = { code: code.trim() };
    return this.request<CompanionInvitePreview>('POST', '/v1/invites/preview', JSON.stringify(payload), true);
  }

  async claimInvite(code: string): Promise<CompanionClaimResponse> {
    if (!isValidInviteCode(code)) {
      throw new CompanionApiError(400, 'invalid_code', '请输入 6 位数字邀请码');
    }
    const payload: CompanionInviteCodePayload = { code: code.trim() };
    return this.request<CompanionClaimResponse>('POST', '/v1/invites/claim', JSON.stringify(payload), true);
  }

  async leaveSpace(): Promise<CompanionOkResult> {
    return this.request<CompanionOkResult>('POST', '/v1/spaces/leave', '', true);
  }

  async updatePreferences(sharingEnabled?: boolean, interactionMode?: string): Promise<CompanionSpace> {
    const payload: CompanionPreferencesPayload = {};
    if (sharingEnabled !== undefined) {
      payload.sharingEnabled = sharingEnabled;
    }
    if (interactionMode !== undefined) {
      if (!isValidInteractionMode(interactionMode)) {
        throw new CompanionApiError(400, 'invalid_payload', '无效的互动模式');
      }
      payload.interactionMode = interactionMode;
    }
    return this.request<CompanionSpace>('PATCH', '/v1/spaces/preferences', JSON.stringify(payload), true);
  }

  async getEntitlement(): Promise<CompanionEntitlement> {
    return this.request<CompanionEntitlement>('GET', '/v1/entitlements', '', true);
  }

  async updatePresence(
    state: string,
    sessionId: string,
    startedAt: number,
    elapsedSeconds: number
  ): Promise<CompanionPresenceAck> {
    const payload: CompanionPresencePayload = buildPresencePayload(state, sessionId, startedAt, elapsedSeconds);
    return this.request<CompanionPresenceAck>('PUT', '/v1/presence', JSON.stringify(payload), true);
  }

  async getPresence(): Promise<CompanionPresenceResponse> {
    return this.request<CompanionPresenceResponse>('GET', '/v1/presence', '', true);
  }

  async sendInteraction(type: string): Promise<CompanionInteractionCreated> {
    const payload: CompanionInteractionPayload = buildInteractionPayload(type);
    return this.request<CompanionInteractionCreated>('POST', '/v1/interactions', JSON.stringify(payload), true);
  }

  async listInteractions(): Promise<CompanionInteractionsResponse> {
    return this.request<CompanionInteractionsResponse>('GET', '/v1/interactions', '', true);
  }

  async recordWeeklyRound(
    sessionId: string,
    endedAt: number,
    effectiveMinutes: number,
    tzOffsetMinutes: number
  ): Promise<CompanionWeeklyRoundResult> {
    const payload: CompanionWeeklyRoundPayload = buildWeeklyRoundPayload(
      sessionId, endedAt, effectiveMinutes, tzOffsetMinutes
    );
    return this.request<CompanionWeeklyRoundResult>('POST', '/v1/weekly/rounds', JSON.stringify(payload), true);
  }

  async getWeeklySummary(weekKey?: string): Promise<CompanionWeeklySummary> {
    const query: string = weekKey !== undefined && weekKey.length > 0 ? `?week=${encodeURIComponent(weekKey)}` : '';
    return this.request<CompanionWeeklySummary>('GET', `/v1/weekly/summary${query}`, '', true);
  }

  async blockUser(targetUserId: string): Promise<CompanionOkResult> {
    const payload: CompanionBlockPayload = { targetUserId: targetUserId };
    return this.request<CompanionOkResult>('POST', '/v1/safety/block', JSON.stringify(payload), true);
  }

  async unblockUser(targetUserId: string): Promise<CompanionOkResult> {
    return this.request<CompanionOkResult>('DELETE', `/v1/safety/block/${encodeURIComponent(targetUserId)}`, '', true);
  }

  async reportAbuse(targetUserId: string, reason: string, note: string): Promise<CompanionOkResult> {
    const payload: CompanionReportPayload = buildReportPayload(targetUserId, reason, note);
    return this.request<CompanionOkResult>('POST', '/v1/safety/report', JSON.stringify(payload), true);
  }

  async logout(): Promise<CompanionOkResult> {
    return this.request<CompanionOkResult>('POST', '/v1/auth/logout', '', true);
  }

  async deleteAccount(): Promise<CompanionOkResult> {
    return this.request<CompanionOkResult>('DELETE', '/v1/account', '', true);
  }
}
