// 公共基础层：学习记录、狐谱、假期、桌面卡片数据与联网共修数据层
export { unlockedTails } from './src/main/ets/DecorUnlock';
export { FoxEntry, FoxArchive } from './src/main/ets/FoxArchive';
export { leaveDates, saveLeaveDates, idleDaysBetween, LeaveBook } from './src/main/ets/LeaveBook';
export { StudyRecord, DaySummary, DayTotal, SubjectTotal, StudyStore } from './src/main/ets/StudyStore';
export { WidgetSnapshot, WidgetStore } from './src/main/ets/WidgetStore';
export { WidgetSync } from './src/main/ets/WidgetSync';
export { Stones, StoneGain } from './src/main/ets/Stones';
export {
  COMPANION_POLICY_VERSION,
  DEFAULT_COMPANION_ORIGIN,
  PRESENCE_TTL_MS,
  HEARTBEAT_INTERVAL_MS,
  VALID_COMPANION_COATS,
  VALID_INTERACTION_TYPES,
  VALID_INTERACTION_MODES,
  VALID_REPORT_REASONS,
  VALID_PRESENCE_STATES,
  CompanionUser,
  CompanionPartner,
  CompanionSpace,
  CompanionEntitlement,
  CompanionPresenceSelf,
  CompanionPresencePartner,
  CompanionPresenceResponse,
  CompanionInteractionItem,
  CompanionInteractionsResponse,
  CompanionWeeklyShareCard,
  CompanionWeeklySummary,
  CompanionInviteCreated,
  CompanionInvitePreview,
  CompanionMeResponse,
  CompanionAuthResponse,
  CompanionClaimResponse,
  CompanionPresencePayload,
  CompanionWeeklyRoundPayload,
  CompanionProfilePayload,
  CompanionInteractionPayload,
  CompanionReportPayload,
  CompanionHuaweiAuthPayload,
  CompanionPreferencesPayload,
  CompanionInviteCreatePayload,
  CompanionInviteCodePayload,
  CompanionBlockPayload,
  CompanionConsentPayload,
  CompanionHttpRequest,
  CompanionHttpResponse,
  CompanionHttpTransport,
  CompanionApiError,
  CompanionStoredState,
  createEmptyCompanionState
} from './src/main/ets/CompanionModels';
export {
  normalizeCompanionOrigin,
  isValidCompanionOrigin,
  resolveCompanionOrigin,
  canEditCompanionOrigin,
  assertCompanionConsent,
  sanitizeCompanionCoat,
  sanitizeCompanionTails,
  buildPresencePayload,
  buildWeeklyRoundPayload,
  buildProfilePayload,
  buildInteractionPayload,
  buildReportPayload,
  isPartnerPresenceStale,
  effectivePartnerState,
  parseCompanionDeepLink,
  isValidInviteCode,
  isValidInteractionMode,
  formatCompanionElapsed,
  formatUpdatedAgo,
  partnerStateLabel,
  interactionLabel,
  interactionNotice,
  interactionModeLabel,
  reportReasonLabel,
  mapCompanionError,
  makeSessionId
} from './src/main/ets/CompanionProtocol';
export { CompanionStore } from './src/main/ets/CompanionStore';
export {
  CompanionClient,
  CompanionUserWrapper,
  CompanionInteractionCreated,
  CompanionPresenceAck,
  CompanionWeeklyRoundResult,
  CompanionOkResult
} from './src/main/ets/CompanionClient';
export { CompanionSync } from './src/main/ets/CompanionSync';
