/**
 * 联网共修（案前同桌）协议模型定义。
 * 纯 ArkTS 接口与常量，无系统 Kit 依赖，便于单元测试直接导入。
 */

export const COMPANION_POLICY_VERSION: string = '2026-12-v1';
export const DEFAULT_COMPANION_ORIGIN: string = 'https://companion.ningshenapp.top';
export const PRESENCE_TTL_MS: number = 120000;
export const HEARTBEAT_INTERVAL_MS: number = 30000;

export const VALID_COMPANION_COATS: string[] = [
  'snow', 'wisteria', 'moon', 'autumn', 'apricot', 'dai', 'maple', 'jade'
];

export const VALID_INTERACTION_TYPES: string[] = [
  'tea', 'woodfish', 'pet_ear', 'incense'
];

export const VALID_INTERACTION_MODES: string[] = [
  'live', 'round_end', 'muted'
];

export const VALID_REPORT_REASONS: string[] = [
  'harassment', 'spam', 'impersonation', 'other'
];

export const VALID_PRESENCE_STATES: string[] = [
  'online', 'focusing', 'paused', 'finished'
];

export interface CompanionUser {
  id: string;
  nickname: string;
  foxCoat: string;
  foxTails: number;
  consentedPolicyVersion: string | null;
  consentedAt: number | null;
  createdAt: number;
}

export interface CompanionPartner {
  id: string;
  nickname: string;
  foxCoat: string;
  foxTails: number;
}

export interface CompanionSpace {
  id: string;
  seatRole: string;
  partner: CompanionPartner | null;
  sharingEnabled: boolean;
  interactionMode: string;
  createdAt: number;
}

export interface CompanionEntitlement {
  status: string;
  seatRole: string;
  source: string | null;
  productId: string;
  startedAt: number | null;
  expiresAt: number | null;
  canInvite: boolean;
}

export interface CompanionPresenceSelf {
  state: string;
  sessionId: string | null;
  startedAt: number | null;
  elapsedSeconds: number;
  updatedAt: number | null;
  stale: boolean;
}

export interface CompanionPresencePartner {
  nickname?: string;
  foxCoat?: string;
  foxTails?: number;
  state: string;
  sessionId?: string | null;
  startedAt?: number | null;
  elapsedSeconds?: number;
  updatedAt: number | null;
  stale: boolean;
  sharingEnabled?: boolean;
}

export interface CompanionPresenceResponse {
  self: CompanionPresenceSelf;
  partner: CompanionPresencePartner | null;
  blocked?: boolean;
  entitlementStatus?: string;
  serverTime: number;
}

export interface CompanionInteractionItem {
  id: string;
  type: string;
  createdAt: number;
}

export interface CompanionInteractionsResponse {
  items: CompanionInteractionItem[];
  mode?: string;
  deferred?: boolean;
  blocked?: boolean;
}

export interface CompanionWeeklyShareCard {
  title: string;
  summary: string;
  containsPersonalBreakdown: boolean;
  containsInviteCode: boolean;
}

export interface CompanionWeeklySummary {
  weekKey: string;
  totalMinutes: number;
  sharedRounds: number;
  shareCard: CompanionWeeklyShareCard;
}

export interface CompanionInviteCreated {
  inviteId: string;
  code: string;
  expiresAt: number;
}

export interface CompanionInvitePreview {
  inviteId: string;
  inviterNickname: string;
  inviterFoxCoat: string;
  inviterFoxTails: number;
  note: string;
  expiresAt: number;
}

export interface CompanionMeResponse {
  user: CompanionUser;
  space: CompanionSpace | null;
  entitlement: CompanionEntitlement;
}

export interface CompanionAuthResponse {
  token: string;
  user: CompanionUser;
}

export interface CompanionClaimResponse {
  space: CompanionSpace;
  entitlement: CompanionEntitlement;
}

export interface CompanionPresencePayload {
  state: string;
  sessionId?: string;
  startedAt?: number;
  elapsedSeconds: number;
}

export interface CompanionWeeklyRoundPayload {
  sessionId: string;
  endedAt: number;
  effectiveMinutes: number;
  tzOffsetMinutes: number;
}

export interface CompanionProfilePayload {
  nickname?: string;
  foxCoat?: string;
  foxTails?: number;
}

export interface CompanionInteractionPayload {
  type: string;
}

export interface CompanionReportPayload {
  targetUserId: string;
  reason: string;
  note?: string;
}

export interface CompanionHuaweiAuthPayload {
  authorizationCode: string;
  nickname?: string;
  consentPolicyVersion: string;
  foxCoat?: string;
  foxTails?: number;
}

export interface CompanionPreferencesPayload {
  sharingEnabled?: boolean;
  interactionMode?: string;
}

export interface CompanionInviteCreatePayload {
  note?: string;
}

export interface CompanionInviteCodePayload {
  code: string;
}

export interface CompanionBlockPayload {
  targetUserId: string;
}

export interface CompanionConsentPayload {
  policyVersion: string;
}

export interface CompanionHttpRequest {
  url: string;
  method: string;
  headers: Record<string, string>;
  body: string;
  timeoutMs: number;
}

export interface CompanionHttpResponse {
  status: number;
  body: string;
}

export interface CompanionHttpTransport {
  send(request: CompanionHttpRequest): Promise<CompanionHttpResponse>;
}

export interface CompanionErrorBody {
  error?: string;
  requiredPolicyVersion?: string;
}

export class CompanionApiError extends Error {
  readonly status: number;
  readonly code: string;

  constructor(status: number, code: string, message: string = code) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

export interface CompanionStoredState {
  token: string;
  consentedPolicyVersion: string;
  origin: string;
  userId: string;
  nickname: string;
  paired: boolean;
  partnerId: string;
  partnerNickname: string;
  partnerCoat: string;
  partnerTails: number;
  partnerState: string;
  partnerElapsed: number;
  partnerUpdatedAt: number;
  sharingEnabled: boolean;
  interactionMode: string;
  entitlementStatus: string;
}

export function createEmptyCompanionState(): CompanionStoredState {
  const empty: CompanionStoredState = {
    token: '',
    consentedPolicyVersion: '',
    origin: DEFAULT_COMPANION_ORIGIN,
    userId: '',
    nickname: '',
    paired: false,
    partnerId: '',
    partnerNickname: '',
    partnerCoat: 'snow',
    partnerTails: 1,
    partnerState: 'offline',
    partnerElapsed: 0,
    partnerUpdatedAt: 0,
    sharingEnabled: true,
    interactionMode: 'live',
    entitlementStatus: 'none'
  };
  return empty;
}
