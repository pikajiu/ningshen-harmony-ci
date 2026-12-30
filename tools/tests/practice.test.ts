import test from 'node:test';
import assert from 'node:assert/strict';
import {
  CoatRequirement,
  DEFAULT_LONG_TERM_HOURS,
  DonePromptKind,
  EARLY_SECOND_TAIL_HOURS,
  MAX_LEAVE_DAYS,
  MAX_TAILS,
  MIN_SESSIONS_FOR_REVIEW_PROMPT,
  clampTails,
  formatHours,
  foxTouchLine,
  hoursToNextTail,
  leaveDaysEarned,
  minutesToGain,
  nextCoatProgress,
  nextTailProgress,
  resolveDonePrompt,
  segmentProgress,
  sessionCompanionNote,
  tailName,
  tailThresholds,
  tailsAt,
  totalHoursForExam,
} from '../../common/core/src/main/ets/Practice.ets';

test('clampTails and tailName handle boundaries', () => {
  assert.equal(clampTails(0), 1);
  assert.equal(clampTails(-3), 1);
  assert.equal(clampTails(3.9), 3);
  assert.equal(clampTails(12), MAX_TAILS);
  assert.equal(tailName(1), '一尾');
  assert.equal(tailName(9), '九尾');
  assert.equal(tailName(99), '九尾');
});

test('totalHoursForExam computes positive days * dailyHours', () => {
  const today = new Date(2026, 9, 1, 23, 50, 0);
  const exam = new Date(2026, 9, 11, 8, 0, 0);
  assert.equal(totalHoursForExam(today, exam, 4), 40);
  // Exam in the past still clamps to at least 1 day
  assert.equal(totalHoursForExam(exam, today, 3), 3);
});

test('tailThresholds caps second tail at EARLY_SECOND_TAIL_HOURS and keeps monotonic 9-tail progression', () => {
  const thresholds = tailThresholds(DEFAULT_LONG_TERM_HOURS);
  assert.equal(thresholds.length, 9);
  assert.equal(thresholds[0], 0);
  assert.equal(thresholds[1], EARLY_SECOND_TAIL_HOURS);
  assert.equal(thresholds[8], DEFAULT_LONG_TERM_HOURS);
  for (let i = 1; i < thresholds.length; i++) {
    assert.ok(thresholds[i] > thresholds[i - 1], `threshold[${i}] should strictly increase`);
  }

  assert.equal(tailsAt(0, thresholds), 1);
  assert.equal(tailsAt(thresholds[1] - 0.1, thresholds), 1);
  assert.equal(tailsAt(thresholds[1], thresholds), 2);
  assert.equal(tailsAt(DEFAULT_LONG_TERM_HOURS, thresholds), 9);
  assert.equal(tailsAt(DEFAULT_LONG_TERM_HOURS + 100, thresholds), 9);

  // Small goals still scale below EARLY_SECOND_TAIL_HOURS cleanly
  const small = tailThresholds(16);
  assert.equal(small[1], 1);
  assert.equal(small[8], 16);
});

test('hoursToNextTail and segmentProgress handle mid-segment and max tails', () => {
  const thresholds = tailThresholds(320);
  assert.equal(thresholds[1], EARLY_SECOND_TAIL_HOURS);
  assert.equal(thresholds[8], 320);
  assert.equal(hoursToNextTail(0.75, thresholds), 0.75);
  assert.equal(segmentProgress(0.75, thresholds), 0.5);
  assert.equal(hoursToNextTail(320, thresholds), 0);
  assert.equal(segmentProgress(320, thresholds), 1);
});

test('foxTouchLine and sessionCompanionNote return personalized companion copy', () => {
  const line0 = foxTouchLine(0, '小白');
  const line1 = foxTouchLine(1, '小白');
  assert.ok(line0.startsWith('小白：「'));
  assert.notEqual(line0, line1);
  assert.ok(foxTouchLine(0, '  ').startsWith('阿凝：「'));

  assert.ok(sessionCompanionNote(25, false, true, '阿凝').includes('初见纪念卡'));
  assert.ok(sessionCompanionNote(25, true, false, '阿凝').includes('圆满'));
  assert.ok(sessionCompanionNote(50, false, false, '阿凝').includes('50 分钟'));
  assert.ok(sessionCompanionNote(25, false, false, '阿凝').includes('25 分钟'));
});

test('minutesToGain applies minimum threshold and streak/goal bonuses', () => {
  assert.equal(minutesToGain(4, true, 20), 0);
  assert.equal(minutesToGain(5, false, 0), 5);
  assert.equal(minutesToGain(100, true, 0), 110);
  assert.equal(minutesToGain(100, false, 7), 105);
  assert.equal(minutesToGain(100, false, 14), 110);
  assert.equal(minutesToGain(100, true, 14), 120);
});

test('leaveDaysEarned caps at MAX_LEAVE_DAYS and never goes negative', () => {
  assert.equal(leaveDaysEarned(9.9, 0), 0);
  assert.equal(leaveDaysEarned(10, 0), 1);
  assert.equal(leaveDaysEarned(55, 2), 3);
  assert.equal(leaveDaysEarned(200, 0), MAX_LEAVE_DAYS);
  assert.equal(leaveDaysEarned(10, 5), 0);
});

test('formatHours formats minutes, whole hours, and mixed hours', () => {
  assert.equal(formatHours(0.5), '30 分钟');
  assert.equal(formatHours(2), '2 小时');
  assert.equal(formatHours(2.25), '2 小时 15 分');
});

test('nextTailProgress reports remaining minutes and max-tail completion', () => {
  const first = nextTailProgress(0.5, DEFAULT_LONG_TERM_HOURS);
  assert.equal(first.currentTails, 1);
  assert.equal(first.isMaxTail, false);
  assert.equal(first.nextTailName, '二尾');
  assert.equal(first.remainingMinutes, 60);
  assert.ok(first.summaryText.includes('二尾'));

  const maxed = nextTailProgress(DEFAULT_LONG_TERM_HOURS, DEFAULT_LONG_TERM_HOURS);
  assert.equal(maxed.currentTails, MAX_TAILS);
  assert.equal(maxed.isMaxTail, true);
  assert.equal(maxed.remainingMinutes, 0);
  assert.equal(maxed.summaryText, '已修满九尾');

  const safeNeg = nextTailProgress(-5, DEFAULT_LONG_TERM_HOURS);
  assert.equal(safeNeg.currentTails, 1);
  assert.equal(safeNeg.remainingMinutes, 90);
});

test('nextCoatProgress chooses closest unlock, ready-to-redeem stone coat, tail coat, and max state', () => {
  const coats = [
    new CoatRequirement('snow', '雪白', 0, 1),
    new CoatRequirement('wisteria', '紫藤', 60, 1),
    new CoatRequirement('bamboo', '竹青', 0, 2),
  ];

  // Stone coat closer than tail coat (20m vs 90m)
  const stoneCloser = nextCoatProgress(coats, ['snow'], 1, 40, 0, DEFAULT_LONG_TERM_HOURS);
  assert.equal(stoneCloser.isMaxCoat, false);
  assert.equal(stoneCloser.coatKey, 'wisteria');
  assert.equal(stoneCloser.isStoneCoat, true);
  assert.equal(stoneCloser.stonesNeeded, 20);
  assert.equal(stoneCloser.minutesNeeded, 20);

  // Ready to redeem when enough stones
  const ready = nextCoatProgress(coats, ['snow'], 1, 75, 0, DEFAULT_LONG_TERM_HOURS);
  assert.equal(ready.coatKey, 'wisteria');
  assert.equal(ready.stonesNeeded, 0);
  assert.ok(ready.summaryText.includes('已够兑换'));

  // Tail coat closer when stone coat costs more remaining minutes
  const tailCloser = nextCoatProgress(coats, ['snow'], 1, 0, 1.25, DEFAULT_LONG_TERM_HOURS);
  assert.equal(tailCloser.coatKey, 'bamboo');
  assert.equal(tailCloser.isStoneCoat, false);
  assert.equal(tailCloser.minutesNeeded, 15);
  assert.ok(tailCloser.summaryText.includes('二尾'));

  // All unlocked
  const allUnlocked = nextCoatProgress(coats, ['snow', 'wisteria'], 2, 100, 10, DEFAULT_LONG_TERM_HOURS);
  assert.equal(allUnlocked.isMaxCoat, true);
  assert.equal(allUnlocked.summaryText, '8 款毛色已全部解锁');
});

test('resolveDonePrompt selects NONE, REVIEW, and COMPANION without interrupting first or short sessions', () => {
  assert.equal(MIN_SESSIONS_FOR_REVIEW_PROMPT, 3);
  // First session never triggers secondary review/companion prompt
  assert.equal(resolveDonePrompt(5, 25, 2, 1, true, false, false, false), DonePromptKind.NONE);
  // Short session (< 5 min) never triggers prompt
  assert.equal(resolveDonePrompt(5, 4, 1, 1, false, false, false, false), DonePromptKind.NONE);
  // Before 3rd session and without new tail, unpaired user sees subtle companion card
  assert.equal(resolveDonePrompt(2, 25, 1, 1, false, false, false, false), DonePromptKind.COMPANION);
  // At >= 3 sessions, review takes priority over companion
  assert.equal(resolveDonePrompt(3, 25, 1, 1, false, false, false, false), DonePromptKind.REVIEW);
  // New tail also triggers review before 3rd session
  assert.equal(resolveDonePrompt(2, 25, 2, 1, false, false, false, false), DonePromptKind.REVIEW);
  // After review dismissed, unpaired user sees companion prompt
  assert.equal(resolveDonePrompt(3, 25, 1, 1, false, true, false, false), DonePromptKind.COMPANION);
  // Paired or companion dismissed suppresses companion prompt
  assert.equal(resolveDonePrompt(3, 25, 1, 1, false, true, true, false), DonePromptKind.NONE);
  assert.equal(resolveDonePrompt(3, 25, 1, 1, false, true, false, true), DonePromptKind.NONE);
});
