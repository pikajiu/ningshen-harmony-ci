import {
  COMPANION_POLICY_VERSION,
  DEFAULT_COMPANION_ORIGIN,
  PRESENCE_TTL_MS,
  VALID_COMPANION_COATS,
  VALID_INTERACTION_MODES,
  VALID_INTERACTION_TYPES,
  VALID_PRESENCE_STATES,
  VALID_REPORT_REASONS,
  CompanionApiError,
  CompanionInteractionPayload,
  CompanionPresencePayload,
  CompanionProfilePayload,
  CompanionReportPayload,
  CompanionWeeklyRoundPayload
} from './CompanionModels';

const HTTPS_ORIGIN_RE: RegExp = new RegExp('^https://[a-zA-Z0-9-]+(\\.[a-zA-Z0-9-]+)+(:\\d{1,5})?$');
const LOCALHOST_ORIGIN_RE: RegExp = new RegExp('^http://(127\\.0\\.0\\.1|localhost)(:\\d{1,5})?$');
const SIX_DIGIT_CODE_RE: RegExp = new RegExp('^\\d{6}$');
const SESSION_ID_RE: RegExp = new RegExp('^[a-zA-Z0-9_-]{8,80}$');

export function normalizeCompanionOrigin(raw: string): string {
  const trimmed: string = raw.trim();
  if (trimmed.endsWith('/')) {
    return trimmed.slice(0, trimmed.length - 1);
  }
  return trimmed;
}

export function isValidCompanionOrigin(origin: string, allowLocalhost: boolean): boolean {
  const normalized: string = normalizeCompanionOrigin(origin);
  if (HTTPS_ORIGIN_RE.test(normalized)) {
    return true;
  }
  if (allowLocalhost && LOCALHOST_ORIGIN_RE.test(normalized)) {
    return true;
  }
  return false;
}

export function resolveCompanionOrigin(
  storedOrigin: string,
  defaultOrigin: string = DEFAULT_COMPANION_ORIGIN
): string {
  const normalizedDefault: string = normalizeCompanionOrigin(defaultOrigin);
  if (normalizedDefault.length > 0 && isValidCompanionOrigin(normalizedDefault, false)) {
    return normalizedDefault;
  }
  return normalizeCompanionOrigin(storedOrigin);
}

export function canEditCompanionOrigin(defaultOrigin: string = DEFAULT_COMPANION_ORIGIN): boolean {
  return !isValidCompanionOrigin(defaultOrigin, false);
}

export function assertCompanionConsent(consentedPolicyVersion: string): void {
  if (consentedPolicyVersion !== COMPANION_POLICY_VERSION) {
    throw new CompanionApiError(403, 'consent_required', '请先阅读并同意联网共修隐私说明');
  }
}

export function sanitizeCompanionCoat(coat: string): string {
  return VALID_COMPANION_COATS.indexOf(coat) >= 0 ? coat : 'snow';
}

export function sanitizeCompanionTails(tails: number): number {
  const n: number = Math.floor(tails);
  if (!Number.isFinite(n) || n < 1) { return 1; }
  if (n > 9) { return 9; }
  return n;
}

export function buildPresencePayload(
  state: string,
  sessionId: string,
  startedAt: number,
  elapsedSeconds: number
): CompanionPresencePayload {
  if (VALID_PRESENCE_STATES.indexOf(state) < 0) {
    throw new CompanionApiError(400, 'invalid_state', '无效的专注状态');
  }
  const safeElapsed: number = Math.floor(elapsedSeconds);
  if (!Number.isFinite(safeElapsed) || safeElapsed < 0 || safeElapsed > 86400) {
    throw new CompanionApiError(400, 'invalid_payload', '无效的专注时长');
  }
  if (sessionId.length > 0 && !SESSION_ID_RE.test(sessionId)) {
    throw new CompanionApiError(400, 'invalid_payload', '无效的轮次标识');
  }
  const payload: CompanionPresencePayload = {
    state: state,
    elapsedSeconds: safeElapsed
  };
  if (sessionId.length > 0) {
    payload.sessionId = sessionId;
  }
  if (startedAt > 0) {
    payload.startedAt = Math.floor(startedAt);
  }
  return payload;
}

export function buildWeeklyRoundPayload(
  sessionId: string,
  endedAt: number,
  effectiveMinutes: number,
  tzOffsetMinutes: number
): CompanionWeeklyRoundPayload {
  if (!SESSION_ID_RE.test(sessionId)) {
    throw new CompanionApiError(400, 'invalid_payload', '无效的轮次标识');
  }
  const safeMinutes: number = Math.floor(effectiveMinutes);
  if (!Number.isFinite(safeMinutes) || safeMinutes < 1 || safeMinutes > 720) {
    throw new CompanionApiError(400, 'invalid_payload', '有效分钟数超出范围');
  }
  const safeEndedAt: number = Math.floor(endedAt);
  if (!Number.isFinite(safeEndedAt) || safeEndedAt <= 0) {
    throw new CompanionApiError(400, 'invalid_payload', '无效的结束时间');
  }
  const safeOffset: number = Math.floor(tzOffsetMinutes);
  if (!Number.isFinite(safeOffset) || safeOffset < -720 || safeOffset > 840) {
    throw new CompanionApiError(400, 'invalid_payload', '无效的时区偏移');
  }
  const payload: CompanionWeeklyRoundPayload = {
    sessionId: sessionId,
    endedAt: safeEndedAt,
    effectiveMinutes: safeMinutes,
    tzOffsetMinutes: safeOffset
  };
  return payload;
}

export function buildProfilePayload(
  nickname: string | undefined,
  foxCoat: string | undefined,
  foxTails: number | undefined
): CompanionProfilePayload {
  const payload: CompanionProfilePayload = {};
  if (nickname !== undefined) {
    const trimmed: string = nickname.trim();
    if (trimmed.length === 0 || trimmed.length > 24) {
      throw new CompanionApiError(400, 'invalid_payload', '昵称需为 1–24 个字');
    }
    payload.nickname = trimmed;
  }
  if (foxCoat !== undefined) {
    if (VALID_COMPANION_COATS.indexOf(foxCoat) < 0) {
      throw new CompanionApiError(400, 'invalid_payload', '无效的毛色编号');
    }
    payload.foxCoat = foxCoat;
  }
  if (foxTails !== undefined) {
    const safeTails: number = Math.floor(foxTails);
    if (!Number.isFinite(safeTails) || safeTails < 1 || safeTails > 9) {
      throw new CompanionApiError(400, 'invalid_payload', '尾数需为 1–9');
    }
    payload.foxTails = safeTails;
  }
  return payload;
}

export function buildInteractionPayload(type: string): CompanionInteractionPayload {
  if (VALID_INTERACTION_TYPES.indexOf(type) < 0) {
    throw new CompanionApiError(400, 'invalid_interaction', '不支持的互动类型');
  }
  const payload: CompanionInteractionPayload = { type: type };
  return payload;
}

export function buildReportPayload(
  targetUserId: string,
  reason: string,
  note: string
): CompanionReportPayload {
  if (targetUserId.trim().length === 0) {
    throw new CompanionApiError(400, 'invalid_payload', '缺少举报对象');
  }
  if (VALID_REPORT_REASONS.indexOf(reason) < 0) {
    throw new CompanionApiError(400, 'invalid_reason', '请选择举报原因');
  }
  const trimmedNote: string = note.trim();
  if (trimmedNote.length > 300) {
    throw new CompanionApiError(400, 'invalid_payload', '补充说明最多 300 字');
  }
  const payload: CompanionReportPayload = {
    targetUserId: targetUserId.trim(),
    reason: reason
  };
  if (trimmedNote.length > 0) {
    payload.note = trimmedNote;
  }
  return payload;
}

export function isPartnerPresenceStale(updatedAt: number, nowMs: number): boolean {
  if (!Number.isFinite(updatedAt) || updatedAt <= 0) {
    return true;
  }
  return nowMs - updatedAt > PRESENCE_TTL_MS;
}

export function effectivePartnerState(
  state: string,
  updatedAt: number,
  nowMs: number,
  sharingEnabled: boolean,
  entitlementStatus: string
): string {
  if (entitlementStatus === 'dormant') {
    return 'dormant';
  }
  if (!sharingEnabled) {
    return 'offline';
  }
  if (isPartnerPresenceStale(updatedAt, nowMs)) {
    return 'offline';
  }
  if (state === 'focusing' || state === 'paused' || state === 'finished' || state === 'online') {
    return state;
  }
  return 'offline';
}

export function parseCompanionDeepLink(uri: string): string {
  if (uri.length === 0) {
    return '';
  }
  const isCustom: boolean = uri.startsWith('ningshen://companion');
  const isAppLink: boolean = uri.startsWith('https://ningshen.drcn.agconnect.link/companion');
  if (!isCustom && !isAppLink) {
    return '';
  }
  const qIndex: number = uri.indexOf('?');
  if (qIndex < 0) {
    return '';
  }
  const pairs: string[] = uri.slice(qIndex + 1).split('&');
  for (let i: number = 0; i < pairs.length; i++) {
    const kv: string[] = pairs[i].split('=');
    const key: string = kv[0] ?? '';
    if (key === 'code') {
      const raw: string = kv[1] ? decodeURIComponent(kv[1]).trim() : '';
      return SIX_DIGIT_CODE_RE.test(raw) ? raw : '';
    }
  }
  return '';
}

export function isValidInviteCode(code: string): boolean {
  return SIX_DIGIT_CODE_RE.test(code.trim());
}

export function isValidInteractionMode(mode: string): boolean {
  return VALID_INTERACTION_MODES.indexOf(mode) >= 0;
}

export function formatCompanionElapsed(seconds: number): string {
  const safe: number = Math.max(0, Math.floor(seconds));
  const mins: number = Math.floor(safe / 60);
  const hours: number = Math.floor(mins / 60);
  const rem: number = mins % 60;
  if (hours > 0) {
    return rem === 0 ? `${hours} 小时` : `${hours} 小时 ${rem} 分`;
  }
  if (mins > 0) {
    return `${mins} 分钟`;
  }
  return '刚刚开始';
}

export function formatUpdatedAgo(updatedAt: number, nowMs: number): string {
  if (updatedAt <= 0) {
    return '尚未同步';
  }
  const diffSec: number = Math.max(0, Math.floor((nowMs - updatedAt) / 1000));
  if (diffSec < 30) {
    return '刚刚更新';
  }
  if (diffSec < 60) {
    return `${diffSec} 秒前更新`;
  }
  const diffMin: number = Math.floor(diffSec / 60);
  if (diffMin < 60) {
    return `${diffMin} 分钟前更新`;
  }
  const diffHour: number = Math.floor(diffMin / 60);
  if (diffHour < 24) {
    return `${diffHour} 小时前更新`;
  }
  return '较久未更新';
}

export function partnerStateLabel(state: string, elapsedSeconds: number): string {
  if (state === 'focusing') {
    return `正在专注 · ${formatCompanionElapsed(elapsedSeconds)}`;
  }
  if (state === 'paused') {
    return '暂离案前';
  }
  if (state === 'finished') {
    return '本轮已完成';
  }
  if (state === 'online') {
    return '在案前准备中';
  }
  if (state === 'dormant') {
    return '共修权益已休眠';
  }
  return '当前离线';
}

export function interactionLabel(type: string): string {
  if (type === 'tea') { return '递一盏茶'; }
  if (type === 'woodfish') { return '轻敲木鱼'; }
  if (type === 'pet_ear') { return '摸摸狐耳'; }
  if (type === 'incense') { return '燃一炷香'; }
  return '轻声问候';
}

export function interactionNotice(type: string, partnerName: string): string {
  const who: string = partnerName.length > 0 ? partnerName : '同桌';
  if (type === 'tea') { return `${who}递来一盏温茶`; }
  if (type === 'woodfish') { return `${who}替你轻敲了一声木鱼`; }
  if (type === 'pet_ear') { return `${who}轻轻摸了摸狐耳`; }
  if (type === 'incense') { return `${who}在案头燃起一炷清香`; }
  return `${who}向你轻轻颔首`;
}

export function interactionModeLabel(mode: string): string {
  if (mode === 'live') { return '实时轻提示'; }
  if (mode === 'round_end') { return '轮末可见'; }
  return '静音';
}

export function reportReasonLabel(reason: string): string {
  if (reason === 'harassment') { return '骚扰或不当行为'; }
  if (reason === 'spam') { return '刷屏打扰'; }
  if (reason === 'impersonation') { return '冒充他人'; }
  return '其他原因';
}

export function mapCompanionError(code: string): string {
  if (code === 'consent_required') { return '请先阅读并同意联网共修隐私说明'; }
  if (code === 'unauthorized') { return '登录已过期，请重新登录'; }
  if (code === 'invalid_huawei_code') { return '华为账号授权已失效，请重试'; }
  if (code === 'auth_provider_unavailable') { return '华为账号服务暂不可用，请稍后重试'; }
  if (code === 'auth_method_disabled') { return '当前服务已关闭该登录方式'; }
  if (code === 'invalid_code') { return '请输入 6 位数字邀请码'; }
  if (code === 'invite_not_found') { return '未找到该邀请码，请核对后重试'; }
  if (code === 'invite_used') { return '这个邀请码已被使用'; }
  if (code === 'invite_expired') { return '邀请码已超过 10 分钟有效期'; }
  if (code === 'invite_revoked') { return '对方已撤销该邀请码'; }
  if (code === 'self_invite') { return '不能认领自己生成的邀请码'; }
  if (code === 'already_paired') { return '你已有同桌，请先退出后再配对'; }
  if (code === 'space_full') { return '对方已有同桌了'; }
  if (code === 'blocked') { return '双方存在拉黑关系，无法互动或配对'; }
  if (code === 'entitlement_required') { return '当前共修权益已休眠，单人专注不受影响'; }
  if (code === 'rate_limited') { return '操作太频繁了，稍歇片刻再试'; }
  if (code === 'sharing_disabled') { return '已关闭状态共享'; }
  if (code === 'unconfigured_origin') { return '共修服务地址尚未配置'; }
  if (code === 'network_error') { return '暂时连不上服务器，单人专注不受影响'; }
  return '操作未完成，请稍后重试';
}

export function makeSessionId(nowMs: number): string {
  const rand: number = Math.floor(Math.random() * 1000000);
  const randStr: string = String(rand).padStart(6, '0');
  return `hm_${Math.floor(nowMs)}_${randStr}`;
}
