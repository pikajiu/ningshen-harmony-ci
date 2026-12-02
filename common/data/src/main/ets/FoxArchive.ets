import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

export interface FoxEntry {
  id?: number;
  fox_name: string;
  goal_name: string;
  start_day: string;
  end_day: string;
  hours: number;
  goal_hours: number;
  tails: number;
  complete: number;
  archived_at: number;
}

export class FoxArchive {
  private static store: relationalStore.RdbStore | undefined = undefined;
  private static initializing: Promise<void> | undefined = undefined;

  private static log(operation: string, error: Object): void {
    hilog.error(0x0000, 'FoxArchive', '%{public}s：%{public}s', operation, String(error));
  }

  static async init(context: common.Context): Promise<void> {
    if (FoxArchive.store !== undefined) {
      return;
    }
    if (FoxArchive.initializing !== undefined) {
      const existing: Promise<void> = FoxArchive.initializing;
      try {
        await existing;
      } catch (e) {
        FoxArchive.log('初始化失败', e);
      }
      return;
    }
    const pending: Promise<void> = FoxArchive.open(context);
    FoxArchive.initializing = pending;
    try {
      await pending;
    } catch (e) {
      FoxArchive.log('初始化失败', e);
    } finally {
      if (FoxArchive.initializing === pending) {
        FoxArchive.initializing = undefined;
      }
    }
  }

  private static async open(context: common.Context): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: 'ningshen_archive.db',
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
    await store.executeSql('CREATE TABLE IF NOT EXISTS fox_archive (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, fox_name TEXT, goal_name TEXT, start_day TEXT, ' +
      'end_day TEXT, hours REAL, goal_hours REAL, tails INTEGER, complete INTEGER, archived_at INTEGER)');
    FoxArchive.store = store;
  }

  private static async ready(): Promise<relationalStore.RdbStore | undefined> {
    if (FoxArchive.initializing !== undefined) {
      const pending: Promise<void> = FoxArchive.initializing;
      await pending;
    }
    if (FoxArchive.store === undefined) {
      hilog.error(0x0000, 'FoxArchive', '数据库尚未初始化');
    }
    return FoxArchive.store;
  }

  // 清除失败时返回 false，由页面保留状态并提示重试。
  static async clearAll(): Promise<boolean> {
    try {
      const store: relationalStore.RdbStore | undefined = await FoxArchive.ready();
      if (store === undefined) { return false; }
      await store.executeSql('DELETE FROM fox_archive');
      return true;
    } catch (e) {
      FoxArchive.log('清除失败', e);
      return false;
    }
  }

  private static close(rows: relationalStore.ResultSet | undefined): void {
    try {
      if (rows !== undefined) {
        rows.close();
      }
    } catch (e) {
      FoxArchive.log('关闭结果集失败', e);
    }
  }

  // 返回行号供调用方回读核对；失败时保留当前修行。
  static async add(entry: FoxEntry): Promise<number> {
    try {
      const store: relationalStore.RdbStore | undefined = await FoxArchive.ready();
      if (store === undefined) {
        return -1;
      }
      const values: relationalStore.ValuesBucket = {
        fox_name: entry.fox_name,
        goal_name: entry.goal_name,
        start_day: entry.start_day,
        end_day: entry.end_day,
        hours: entry.hours,
        goal_hours: entry.goal_hours,
        tails: entry.tails,
        complete: entry.complete,
        archived_at: entry.archived_at
      };
      return await store.insert('fox_archive', values);
    } catch (e) {
      FoxArchive.log('保存失败', e);
      return -1;
    }
  }

  static async list(): Promise<FoxEntry[]> {
    const result: FoxEntry[] = [];
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await FoxArchive.ready();
      if (store === undefined) {
        return result;
      }
      rows = await store.querySql('SELECT * FROM fox_archive ORDER BY archived_at DESC, id DESC');
      if (rows.goToFirstRow()) {
        do {
          const entry: FoxEntry = {
            id: rows.getLong(rows.getColumnIndex('id')),
            fox_name: rows.getString(rows.getColumnIndex('fox_name')),
            goal_name: rows.getString(rows.getColumnIndex('goal_name')),
            start_day: rows.getString(rows.getColumnIndex('start_day')),
            end_day: rows.getString(rows.getColumnIndex('end_day')),
            hours: rows.getDouble(rows.getColumnIndex('hours')),
            goal_hours: rows.getDouble(rows.getColumnIndex('goal_hours')),
            tails: rows.getLong(rows.getColumnIndex('tails')),
            complete: rows.getLong(rows.getColumnIndex('complete')),
            archived_at: rows.getLong(rows.getColumnIndex('archived_at'))
          };
          result.push(entry);
        } while (rows.goToNextRow());
      }
    } catch (e) {
      FoxArchive.log('读取狐谱失败', e);
      return [];
    } finally {
      FoxArchive.close(rows);
    }
    return result;
  }

  static async count(): Promise<number> {
    let rows: relationalStore.ResultSet | undefined = undefined;
    try {
      const store: relationalStore.RdbStore | undefined = await FoxArchive.ready();
      if (store !== undefined) {
        rows = await store.querySql('SELECT COUNT(*) AS total FROM fox_archive');
        if (rows.goToFirstRow()) {
          return rows.getLong(rows.getColumnIndex('total'));
        }
      }
    } catch (e) {
      FoxArchive.log('统计狐谱失败', e);
    } finally {
      FoxArchive.close(rows);
    }
    return 0;
  }
}
