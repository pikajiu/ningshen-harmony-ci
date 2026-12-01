import test from 'node:test';
import assert from 'node:assert/strict';
import {
  DEFAULT_LONG_TERM_HOURS,
  MAX_LEAVE_DAYS,
  MAX_TAILS,
  clampTails,
  formatHours,
  hoursToNextTail,
  leaveDaysEarned,
  minutesToGain,
  segmentProgress,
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

test('tailThresholds and tailsAt follow monotonic 9-tail progression', () => {
  const thresholds = tailThresholds(DEFAULT_LONG_TERM_HOURS);
  assert.equal(thresholds.length, 9);
  assert.equal(thresholds[0], 0);
  assert.equal(thresholds[8], DEFAULT_LONG_TERM_HOURS);
  for (let i = 1; i < thresholds.length; i++) {
    assert.ok(thresholds[i] > thresholds[i - 1], `threshold[${i}] should strictly increase`);
  }

  assert.equal(tailsAt(0, thresholds), 1);
  assert.equal(tailsAt(thresholds[1] - 0.1, thresholds), 1);
  assert.equal(tailsAt(thresholds[1], thresholds), 2);
  assert.equal(tailsAt(DEFAULT_LONG_TERM_HOURS, thresholds), 9);
  assert.equal(tailsAt(DEFAULT_LONG_TERM_HOURS + 100, thresholds), 9);
});

test('hoursToNextTail and segmentProgress handle mid-segment and max tails', () => {
  const thresholds = tailThresholds(320); // unit = 10 -> [0, 20, 50, 80, 120, 160, 210, 260, 320]
  assert.deepEqual(thresholds, [0, 20, 50, 80, 120, 160, 210, 260, 320]);
  assert.equal(hoursToNextTail(10, thresholds), 10);
  assert.equal(segmentProgress(10, thresholds), 0.5);
  assert.equal(hoursToNextTail(320, thresholds), 0);
  assert.equal(segmentProgress(320, thresholds), 1);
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
