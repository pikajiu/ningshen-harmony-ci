import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { todayKey } from '@ns/core';

export interface StudyRecord {
  ended_at: number;
  day: string;
  subject: string;
  minutes: number;
  distractions: number;
  distraction_seconds: number;
  gain: number;
}
export interface DaySummary {
  minutes: number;
  sessions: number;
  distractions: number;
}
export interface DayTotal {
  day: string;
  minutes: number;
}
export interface SubjectTotal {
  subject: string;
  minutes: number;
}

// 数据仅保存在设备本地，不配置同步或上传。
export class StudyStore {
  private static store: relationalStore.RdbStore | undefined = undefined;
  private static initializing: Promise<void> | undefined = undefined;

  private static log(operation: string, error: Object): void {
    hilog.error(0x0000, 'StudyStore', '%{public}s：%{public}s', operation, String(error));
  }

  static async init(context: common.Context): Promise<void> {
    if (StudyStore.store !== undefined) {
      return;
    }
    if (StudyStore.initializing !== undefined) {
      const existing: Promise<void> = StudyStore.initializing;
      try {
        await existing;
      } catch (e) {
        StudyStore.log('初始化失败', e);
      }
      return;
    }
    const pending: Promise<void> = StudyStore.open(context);
    StudyStore.initializing = pending;
    try {
      await pending;
    } catch (e) {
      StudyStore.log('初始化失败', e);
    } finally {
      if (StudyStore.initializing === pending) {
        StudyStore.initializing = undefined;
      }
    }
  }

  private static async open(context: common.Context): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: 'ningshen.db', securityLevel: relationalStore.SecurityLevel.S1
    };
    const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
    await store.executeSql('CREATE TABLE IF NOT EXISTS study_session (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, ended_at INTEGER, day TEXT, subject TEXT, ' +
      'minutes INTEGER, distractions INTEGER, distraction_seconds INTEGER, gain INTEGER)');
    StudyStore.store = store;
  }

  private static async ready(): Promise<relationalStore.RdbStore | undefined> {
    if (StudyStore.initializing !== undefined) {
      const pending: Promise<void> = StudyStore.initializing;
      await pending;
    }
    if (StudyStore.store === undefined) {
      hilog.error(0x0000, 'StudyStore', '数据库尚未初始化');
    }
    return StudyStore.store;
  }

  // 清除失败时返回 false，由页面保留状态并提示重试。
  static async clearAll(): Promise<boolean> {
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store === undefined) { return false; }
      await store.executeSql('DELETE FROM study_session');
      return true;
    } catch (e) {
      StudyStore.log('清除失败', e);
      return false;
    }
  }

  private static close(rows: relationalStore.ResultSet | undefined): void {
    try {
      if (rows !== undefined) {
        rows.close();
      }
    } catch (e) {
      StudyStore.log('关闭结果集失败', e);
    }
  }

  static async add(record: StudyRecord): Promise<void> {
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store === undefined) {
        return;
      }
      const values: relationalStore.ValuesBucket = {
        ended_at: record.ended_at, day: record.day, subject: record.subject,
        minutes: record.minutes, distractions: record.distractions,
        distraction_seconds: record.distraction_seconds, gain: record.gain
      };
      await store.insert('study_session', values);
    } catch (e) {
      StudyStore.log('保存失败', e);
    }
  }

  // 写入不抛出异常，回读成功后调用方才设置防重复标记。
  static async contains(record: StudyRecord): Promise<boolean> {
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store === undefined) {
        return false;
      }
      rows = await store.querySql('SELECT id FROM study_session WHERE ended_at = ? AND day = ? ' +
        'AND subject = ? AND minutes = ? AND distractions = ? AND distraction_seconds = ? AND gain = ? LIMIT 1',
        [record.ended_at, record.day, record.subject, record.minutes, record.distractions,
          record.distraction_seconds, record.gain]);
      return rows.goToFirstRow();
    } catch (e) {
      StudyStore.log('保存回读失败', e);
      return false;
    } finally {
      StudyStore.close(rows);
    }
  }

  static async daySummary(day: string): Promise<DaySummary> {
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT COALESCE(SUM(minutes), 0) AS minutes, COUNT(*) AS sessions, ' +
          'COALESCE(SUM(distractions), 0) AS distractions FROM study_session WHERE day = ?', [day]);
        if (rows.goToFirstRow()) {
          return { minutes: rows.getLong(rows.getColumnIndex('minutes')),
            sessions: rows.getLong(rows.getColumnIndex('sessions')),
            distractions: rows.getLong(rows.getColumnIndex('distractions')) };
        }
      }
    } catch (e) {
      StudyStore.log('读取每日汇总失败', e);
    } finally {
      StudyStore.close(rows);
    }
    return { minutes: 0, sessions: 0, distractions: 0 };
  }

  private static parseDay(day: string): Date | undefined {
    const parts: string[] = day.split('-');
    if (parts.length !== 3) {
      return undefined;
    }
    const date: Date = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
    return Number.isFinite(date.getTime()) && todayKey(date) === day ? date : undefined;
  }

  static async range(fromDay: string, toDay: string): Promise<DayTotal[]> {
    const result: DayTotal[] = [];
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const date: Date | undefined = StudyStore.parseDay(fromDay);
      const end: Date | undefined = StudyStore.parseDay(toDay);
      if (date === undefined || end === undefined || date.getTime() > end.getTime()) {
        return result;
      }
      const totals: Map<string, number> = new Map<string, number>();
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT day, SUM(minutes) AS minutes FROM study_session ' +
          'WHERE day >= ? AND day <= ? GROUP BY day ORDER BY day', [fromDay, toDay]);
        while (rows.goToNextRow()) {
          totals.set(rows.getString(rows.getColumnIndex('day')), rows.getLong(rows.getColumnIndex('minutes')));
        }
      }
      while (date.getTime() <= end.getTime()) {
        const key: string = todayKey(date);
        result.push({ day: key, minutes: totals.get(key) ?? 0 });
        date.setDate(date.getDate() + 1);
      }
    } catch (e) {
      StudyStore.log('读取日期范围失败', e);
    } finally {
      StudyStore.close(rows);
    }
    return result;
  }

  static async subjectTotals(fromDay: string, toDay: string): Promise<SubjectTotal[]> {
    const result: SubjectTotal[] = [];
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT subject, SUM(minutes) AS minutes FROM study_session ' +
          'WHERE day >= ? AND day <= ? GROUP BY subject ORDER BY minutes DESC, subject ASC', [fromDay, toDay]);
        while (rows.goToNextRow()) {
          result.push({ subject: rows.getString(rows.getColumnIndex('subject')),
            minutes: rows.getLong(rows.getColumnIndex('minutes')) });
        }
      }
    } catch (e) {
      StudyStore.log('读取科目汇总失败', e);
    } finally {
      StudyStore.close(rows);
    }
    return result;
  }

  static async totalMinutes(): Promise<number> {
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT COALESCE(SUM(minutes), 0) AS minutes FROM study_session');
        if (rows.goToFirstRow()) {
          return rows.getLong(rows.getColumnIndex('minutes'));
        }
      }
    } catch (e) {
      StudyStore.log('读取累计时长失败', e);
    } finally {
      StudyStore.close(rows);
    }
    return 0;
  }

  static async sessionCount(): Promise<number> {
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT COUNT(*) AS cnt FROM study_session WHERE minutes >= ?', [5]);
        if (rows.goToFirstRow()) {
          return rows.getLong(rows.getColumnIndex('cnt'));
        }
      }
    } catch (e) {
      StudyStore.log('读取专注轮数失败', e);
    } finally {
      StudyStore.close(rows);
    }
    return 0;
  }

  static async lastStudiedDay(today: string): Promise<string> {
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT day FROM study_session WHERE day <= ? ' +
          'GROUP BY day HAVING SUM(minutes) >= ? ORDER BY day DESC LIMIT 1', [today, 5]);
        if (rows.goToFirstRow()) {
          return rows.getString(rows.getColumnIndex('day'));
        }
      }
    } catch (e) {
      StudyStore.log('读取最后学习日失败', e);
    } finally {
      StudyStore.close(rows);
    }
    return '';
  }

  static async studiedDays(fromDay: string, toDay: string): Promise<string[]> {
    const result: string[] = [];
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT day FROM study_session WHERE day >= ? AND day <= ? ' +
          'GROUP BY day HAVING SUM(minutes) >= ? ORDER BY day', [fromDay, toDay, 5]);
        while (rows.goToNextRow()) {
          result.push(rows.getString(rows.getColumnIndex('day')));
        }
      }
    } catch (e) {
      StudyStore.log('读取学习日期失败', e);
    } finally {
      StudyStore.close(rows);
    }
    return result;
  }

  static async streakDays(today: string, leave: string[] = []): Promise<number> {
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const date: Date | undefined = StudyStore.parseDay(today);
      const store: relationalStore.RdbStore | undefined = await StudyStore.ready();
      if (date === undefined || store === undefined) {
        return 0;
      }
      rows = await store.querySql('SELECT day FROM study_session WHERE day <= ? ' +
        'GROUP BY day HAVING SUM(minutes) >= ? ORDER BY day DESC', [today, 5]);
      const studied: string[] = [];
      while (rows.goToNextRow()) {
        studied.push(rows.getString(rows.getColumnIndex('day')));
      }
      if (studied.length === 0) {
        return 0;
      }
      if (studied.indexOf(today) < 0) {
        date.setDate(date.getDate() - 1);
      }
      let count: number = 0;
      const earliest: string = studied[studied.length - 1];
      while (todayKey(date) >= earliest) {
        const day: string = todayKey(date);
        if (studied.indexOf(day) >= 0) {
          count++;
        } else if (leave.indexOf(day) < 0) {
          break;
        }
        date.setDate(date.getDate() - 1);
      }
      return count;
    } catch (e) {
      StudyStore.log('读取连续打卡失败', e);
      return 0;
    } finally {
      StudyStore.close(rows);
    }
  }
}
