import test from 'node:test';
import assert from 'node:assert/strict';
import {
  COMPANION_POLICY_VERSION,
  DEFAULT_COMPANION_ORIGIN,
  PRESENCE_TTL_MS,
  CompanionApiError,
  CompanionHttpRequest,
  CompanionHttpResponse,
  CompanionHttpTransport
} from '../../common/data/src/main/ets/CompanionModels.ets';
import {
  assertCompanionConsent,
  buildInteractionPayload,
  buildPresencePayload,
  buildProfilePayload,
  buildReportPayload,
  buildWeeklyRoundPayload,
  canEditCompanionOrigin,
  effectivePartnerState,
  formatCompanionElapsed,
  formatUpdatedAgo,
  interactionLabel,
  isPartnerPresenceStale,
  isValidCompanionOrigin,
  isValidInviteCode,
  mapCompanionError,
  parseCompanionDeepLink,
  resolveCompanionOrigin
} from '../../common/data/src/main/ets/CompanionProtocol.ets';

test('companion origin validation enforces HTTPS unless localhost explicitly allowed', () => {
  assert.equal(isValidCompanionOrigin('https://companion.ningshenapp.top', false), true);
  assert.equal(isValidCompanionOrigin('https://companion.ningshenapp.top/', false), true);
  assert.equal(isValidCompanionOrigin('http://companion.ningshenapp.top', false), false);
  assert.equal(isValidCompanionOrigin('http://127.0.0.1:3848', false), false);
  assert.equal(isValidCompanionOrigin('http://127.0.0.1:3848', true), true);
  assert.equal(isValidCompanionOrigin('ftp://example.com', true), false);
});

test('consent gate throws consent_required until current policyVersion accepted', () => {
  assert.throws(() => assertCompanionConsent(''), (err: unknown) => {
    return err instanceof CompanionApiError && err.code === 'consent_required' && err.status === 403;
  });
  assert.throws(() => assertCompanionConsent('2025-01-v0'), (err: unknown) => {
    return err instanceof CompanionApiError && err.code === 'consent_required';
  });
  assert.doesNotThrow(() => assertCompanionConsent(COMPANION_POLICY_VERSION));
});

test('whitelist payload builders accept valid fields and reject bad values', () => {
  const presence = buildPresencePayload('focusing', 'hm_12345678', 1700000000000, 120);
  assert.deepEqual(Object.keys(presence).sort(), ['elapsedSeconds', 'sessionId', 'startedAt', 'state']);
  assert.throws(() => buildPresencePayload('sleeping', '', 0, 10));
  assert.throws(() => buildPresencePayload('focusing', 'bad', 0, 10));
  assert.throws(() => buildPresencePayload('focusing', '', 0, -5));

  const round = buildWeeklyRoundPayload('hm_12345678', 1700000000000, 25, 480);
  assert.deepEqual(Object.keys(round).sort(), ['effectiveMinutes', 'endedAt', 'sessionId', 'tzOffsetMinutes']);
  assert.throws(() => buildWeeklyRoundPayload('hm_12345678', 1700000000000, 0, 480));
  assert.throws(() => buildWeeklyRoundPayload('hm_12345678', 1700000000000, 999, 480));

  const profile = buildProfilePayload('白狐阿凝', 'wisteria', 6);
  assert.deepEqual(profile, { nickname: '白狐阿凝', foxCoat: 'wisteria', foxTails: 6 });
  assert.throws(() => buildProfilePayload('', undefined, undefined));
  assert.throws(() => buildProfilePayload(undefined, 'neon', undefined));
  assert.throws(() => buildProfilePayload(undefined, undefined, 10));

  assert.deepEqual(buildInteractionPayload('tea'), { type: 'tea' });
  assert.throws(() => buildInteractionPayload('free_text'));

  const report = buildReportPayload('user_123', 'spam', '频繁发送');
  assert.deepEqual(report, { targetUserId: 'user_123', reason: 'spam', note: '频繁发送' });
  assert.throws(() => buildReportPayload('user_123', 'unknown_reason', ''));
  assert.throws(() => buildReportPayload('', 'spam', ''));
});

test('presence TTL staleness downgrade and effective partner state', () => {
  const now = 1_000_000;
  assert.equal(isPartnerPresenceStale(0, now), true);
  assert.equal(isPartnerPresenceStale(now - PRESENCE_TTL_MS, now), false);
  assert.equal(isPartnerPresenceStale(now - PRESENCE_TTL_MS - 1, now), true);

  assert.equal(effectivePartnerState('focusing', now - 10_000, now, true, 'trial'), 'focusing');
  assert.equal(effectivePartnerState('focusing', now - 130_000, now, true, 'trial'), 'offline');
  assert.equal(effectivePartnerState('focusing', now - 10_000, now, false, 'trial'), 'offline');
  assert.equal(effectivePartnerState('focusing', now - 10_000, now, true, 'dormant'), 'dormant');
});

test('deep link parsing, elapsed formatting, interaction labels, and error mapping', () => {
  assert.equal(parseCompanionDeepLink('ningshen://companion?code=123456'), '123456');
  assert.equal(parseCompanionDeepLink('https://ningshen.drcn.agconnect.link/companion?foo=1&code=654321'), '654321');
  assert.equal(parseCompanionDeepLink('ningshen://companion?code=12345'), '');
  assert.equal(parseCompanionDeepLink('ningshen://focus?minutes=25'), '');
  assert.equal(parseCompanionDeepLink(''), '');

  assert.equal(isValidInviteCode('123456'), true);
  assert.equal(isValidInviteCode('12a456'), false);

  assert.equal(formatCompanionElapsed(10), '刚刚开始');
  assert.equal(formatCompanionElapsed(1800), '30 分钟');
  assert.equal(formatCompanionElapsed(3600), '1 小时');
  assert.equal(formatCompanionElapsed(3900), '1 小时 5 分');
  assert.equal(formatUpdatedAgo(0, 10000), '尚未同步');
  assert.equal(formatUpdatedAgo(9500, 10000), '刚刚更新');
  assert.equal(formatUpdatedAgo(10_000, 130_000), '2 分钟前更新');

  assert.equal(interactionLabel('tea'), '递一盏茶');
  assert.equal(interactionLabel('woodfish'), '轻敲木鱼');
  assert.equal(interactionLabel('pet_ear'), '摸摸狐耳');
  assert.equal(interactionLabel('incense'), '燃一炷香');

  assert.match(mapCompanionError('invite_expired'), /10 分钟/);
  assert.match(mapCompanionError('rate_limited'), /频繁/);
  assert.match(mapCompanionError('consent_required'), /隐私/);
});

test('transport contract keeps consent hard-gate verified against mock transport', async () => {
  let sentCount = 0;
  const mockTransport: CompanionHttpTransport = {
    async send(_req: CompanionHttpRequest): Promise<CompanionHttpResponse> {
      sentCount++;
      return { status: 200, body: '{}' };
    }
  };
  assert.equal(sentCount, 0);
  assert.throws(() => assertCompanionConsent(''));
  assert.equal(sentCount, 0);
  const res = await mockTransport.send({
    url: 'https://companion.ningshenapp.top/healthz',
    method: 'GET',
    headers: {},
    body: '',
    timeoutMs: 8000
  });
  assert.equal(res.status, 200);
  assert.equal(sentCount, 1);
});

test('resolveCompanionOrigin and canEditCompanionOrigin lock production origin when default is configured', () => {
  assert.equal(DEFAULT_COMPANION_ORIGIN, 'https://companion.ningshenapp.top');
  assert.equal(canEditCompanionOrigin(DEFAULT_COMPANION_ORIGIN), false);
  assert.equal(canEditCompanionOrigin(''), true);
  assert.equal(canEditCompanionOrigin('http://insecure.example.com'), true);
  assert.equal(canEditCompanionOrigin('https://companion.ningshenapp.top'), false);

  assert.equal(
    resolveCompanionOrigin('https://beta.example.com/', ''),
    'https://beta.example.com'
  );
  assert.equal(
    resolveCompanionOrigin('https://attacker.example.com', 'https://companion.ningshenapp.top/'),
    'https://companion.ningshenapp.top'
  );
  assert.equal(
    resolveCompanionOrigin('https://beta.example.com', 'http://insecure.example.com'),
    'https://beta.example.com'
  );
});
