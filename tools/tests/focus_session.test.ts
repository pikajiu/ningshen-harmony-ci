import test from 'node:test';
import assert from 'node:assert/strict';
import {
  DEFAULT_FOCUS_CONFIG,
  FocusConfig,
  FocusSession,
  formatAway,
  formatClock,
} from '../../features/focus/src/main/ets/FocusSession.ets';
import {
  DetectionQuality,
  YawBaseline,
} from '../../features/focus/src/main/ets/detection/PresenceQuality.ets';

function makeConfig(overrides: Partial<FocusConfig> = {}): FocusConfig {
  return { ...DEFAULT_FOCUS_CONFIG, ...overrides };
}

test('YawBaseline requires 15 samples and computes rolling median', () => {
  const baseline = new YawBaseline();
  for (let i = 0; i < 14; i++) {
    baseline.push(10);
  }
  assert.equal(baseline.ready, false);
  assert.equal(baseline.value, 0);
  assert.equal(baseline.deviation(50), 0);

  baseline.push(10);
  assert.equal(baseline.ready, true);
  assert.equal(baseline.value, 10);
  assert.equal(baseline.deviation(55), 45);

  // Overwrite ring buffer (>180 samples) with new posture -20
  for (let i = 0; i < 180; i++) {
    baseline.push(-20);
  }
  assert.equal(baseline.value, -20);
  assert.equal(baseline.deviation(0), 20);
});

test('DetectionQuality classifies good, stalled, unseen, and flicker states', () => {
  const qStalled = new DetectionQuality();
  for (let i = 0; i < 7; i++) {
    assert.equal(qStalled.update(false, false), 'good');
  }
  assert.equal(qStalled.update(false, false), 'stalled');
  assert.equal(qStalled.poorSeconds, 1);

  const qUnseen = new DetectionQuality();
  for (let i = 0; i < 19; i++) {
    assert.equal(qUnseen.update(true, false), 'good');
  }
  assert.equal(qUnseen.update(true, false), 'unseen');

  const qFlicker = new DetectionQuality();
  let last = 'good';
  for (let i = 0; i < 30; i++) {
    last = qFlicker.update(true, i % 2 === 0);
  }
  assert.equal(last, 'flicker');
  qFlicker.reset();
  assert.equal(qFlicker.update(true, true), 'good');
});

test('FocusSession away flow: grace -> warn -> alert -> return & cooldown', () => {
  const session = new FocusSession(makeConfig({
    plannedSeconds: 600,
    graceSeconds: 10,
    warnSeconds: 30,
    alertIntervalSeconds: 120,
  }));

  // 10s grace: still focus and counts effectiveSeconds
  for (let i = 0; i < 10; i++) {
    const r = session.tick(false, 0);
    assert.equal(session.phase, 'focus');
    assert.equal(r.startedWarn, false);
  }
  assert.equal(session.effectiveSeconds, 10);

  // 11th second enters warn
  const warnTick = session.tick(false, 0);
  assert.equal(session.phase, 'warn');
  assert.equal(warnTick.startedWarn, true);
  assert.equal(session.effectiveSeconds, 10);

  // 12..30s stay warn
  for (let i = 12; i <= 30; i++) {
    const r = session.tick(false, 0);
    assert.equal(session.phase, 'warn');
    assert.equal(r.startedAlert, false);
  }

  // 31st second enters alert
  const alertTick = session.tick(false, 0);
  assert.equal(session.phase, 'alert');
  assert.equal(alertTick.startedAlert, true);

  // Returning settles 1 away distraction of 31s
  const ret = session.tick(true, 0);
  assert.equal(session.phase, 'focus');
  assert.equal(ret.returnedAfter, 31);
  assert.equal(session.distractionCount, 1);
  assert.equal(session.distractionSeconds, 31);

  // Second away within 120s cooldown counts distraction on return but suppresses alert popup
  for (let i = 0; i < 31; i++) {
    const r = session.tick(false, 0);
    assert.equal(r.startedAlert, false);
  }
  assert.equal(session.phase, 'warn');
  session.tick(true, 0);
  assert.equal(session.distractionCount, 2);
});

test('FocusSession untrusted detection keeps timing quietly without false return', () => {
  const session = new FocusSession(makeConfig({ plannedSeconds: 300 }));
  for (let i = 0; i < 15; i++) {
    session.tick(false, 0, true);
  }
  assert.equal(session.phase, 'warn');

  const r = session.tick(false, 0, false);
  assert.equal(session.phase, 'focus');
  assert.equal(r.returnedAfter, 0);
  assert.equal(session.distractionCount, 0);
});

test('FocusSession timerOnly, unlimited, markFalseAlarm, recordSwitch, and formatters', () => {
  const session = new FocusSession(makeConfig({ plannedSeconds: 0 }));
  assert.equal(session.unlimited, true);
  session.timerOnly = true;
  for (let i = 0; i < 5; i++) {
    const r = session.tick(false, 0);
    assert.equal(r.finished, false);
  }
  assert.equal(session.clockSeconds, 5);

  const normal = new FocusSession(makeConfig({ plannedSeconds: 100 }));
  for (let i = 0; i < 15; i++) {
    normal.tick(false, 0);
  }
  normal.markFalseAlarm();
  assert.equal(normal.phase, 'focus');
  assert.equal(normal.effectiveSeconds, 25); // 10 grace + 15 restored

  normal.recordSwitch(12);
  assert.equal(normal.switchCount, 1);
  assert.equal(normal.distractionCount, 0);

  assert.equal(formatClock(65), '01:05');
  assert.equal(formatAway(45), '45 秒');
  assert.equal(formatAway(120), '2 分钟');
  assert.equal(formatAway(125), '2 分 5 秒');
});

test('FocusSession keeps timing when user is present even if head is turned', () => {
  const session = new FocusSession(makeConfig({ plannedSeconds: 300 }));
  for (let i = 0; i < 20; i++) {
    session.tick(true, 0, true);
  }
  for (let i = 0; i < 60; i++) {
    const r = session.tick(true, 65, true);
    assert.equal(session.phase, 'focus');
    assert.equal(r.startedWarn, false);
    assert.equal(r.startedAlert, false);
  }
  assert.equal(session.effectiveSeconds, 80);
  assert.equal(session.distractionCount, 0);
});

test('FocusSession advanceBackground accumulates, caps timed sessions, ignores switches, and guards non-positive input', () => {
  const timed = new FocusSession(makeConfig({ plannedSeconds: 600 }));
  for (let i = 0; i < 15; i++) {
    timed.tick(false, 0);
  }
  assert.equal(timed.phase, 'warn');
  assert.equal(timed.effectiveSeconds, 10);

  // Mid-session background advance adds effective seconds without counting a switch
  assert.equal(timed.advanceBackground(120), false);
  assert.equal(timed.effectiveSeconds, 130);
  assert.equal(timed.switchCount, 0);
  assert.equal(timed.distractionCount, 0);
  assert.equal(timed.phase, 'focus');

  // Zero and negative deltas are safely ignored
  assert.equal(timed.advanceBackground(0), false);
  assert.equal(timed.advanceBackground(-45), false);
  assert.equal(timed.effectiveSeconds, 130);

  // Exceeding remaining time caps exactly at plannedSeconds and marks finished
  assert.equal(timed.advanceBackground(900), true);
  assert.equal(timed.effectiveSeconds, 600);
  assert.equal(timed.remainingSeconds, 0);
  assert.equal(timed.finished, true);
  assert.equal(timed.switchCount, 0);

  // Unlimited session accumulates fractional floored seconds and never finishes
  const unlimited = new FocusSession(makeConfig({ plannedSeconds: 0 }));
  assert.equal(unlimited.advanceBackground(185.9), false);
  assert.equal(unlimited.effectiveSeconds, 185);
  assert.equal(unlimited.finished, false);
  assert.equal(unlimited.switchCount, 0);
});
