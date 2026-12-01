import test from 'node:test';
import assert from 'node:assert/strict';
import {
  COATS,
  CUSHIONS,
  ORNAMENTS,
  coatColors,
  cushionColor,
} from '../../common/uikit/src/main/ets/Decor.ets';
import {
  SessionResult,
  loadLastSession,
  saveLastSession,
} from '../../common/core/src/main/ets/SessionResult.ets';

// Minimal AppStorage polyfill for testing SessionResult in Node
const memoryStore = new Map<string, unknown>();
(globalThis as unknown as { AppStorage: unknown }).AppStorage = {
  setOrCreate<T>(key: string, value: T): void {
    memoryStore.set(key, value);
  },
  get<T>(key: string): T | undefined {
    return memoryStore.get(key) as T | undefined;
  },
};

test('Decor catalogs have unique keys and valid tail unlock ranges', () => {
  for (const list of [COATS, CUSHIONS, ORNAMENTS]) {
    const keys = new Set<string>();
    for (const item of list) {
      assert.ok(!keys.has(item.key), `duplicate key: ${item.key}`);
      keys.add(item.key);
      assert.ok(item.unlockTails >= 1 && item.unlockTails <= 9);
      assert.ok(item.cost >= 0);
    }
  }
  assert.equal(coatColors('unknown').body, coatColors('snow').body);
  assert.equal(cushionColor('none', true), 'transparent');
  assert.notEqual(cushionColor('reed', false), cushionColor('reed', true));
});

test('SessionResult saveLastSession/loadLastSession validates fields strictly', () => {
  memoryStore.clear();
  assert.equal(loadLastSession(), undefined);

  const valid: SessionResult = {
    minutes: 25,
    gain: 28,
    distractions: 1,
    switches: 0,
    stonesFocus: 25,
    stonesTotal: 25,
    streakDays: 3,
    distractionSeconds: 31,
    reachedGoal: true,
    tailsBefore: 1,
    tailsAfter: 2,
    practiceHoursAfter: 12.5,
    goalTotalHours: 500,
    firstSession: true,
  };
  saveLastSession(valid);
  assert.deepEqual(loadLastSession(), valid);

  // Invalid: firstSession not boolean
  memoryStore.set('lastSession', JSON.stringify({ ...valid, firstSession: 'yes' }));
  assert.equal(loadLastSession(), undefined);

  // Invalid: minutes < 5
  memoryStore.set('lastSession', JSON.stringify({ ...valid, minutes: 3 }));
  assert.equal(loadLastSession(), undefined);

  // Invalid: tailsAfter < tailsBefore
  memoryStore.set('lastSession', JSON.stringify({ ...valid, tailsBefore: 3, tailsAfter: 2 }));
  assert.equal(loadLastSession(), undefined);

  // Invalid: corrupted JSON
  memoryStore.set('lastSession', '{bad-json');
  assert.equal(loadLastSession(), undefined);
});
