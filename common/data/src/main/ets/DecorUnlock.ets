import { FoxArchive, FoxEntry } from './FoxArchive';

/** 已解锁的最高尾数：当前尾数和狐谱里收过的最高尾数取大者 */
export async function unlockedTails(currentTails: number): Promise<number> {
  let maximum: number = currentTails;
  try {
    const entries: FoxEntry[] = await FoxArchive.list();
    entries.forEach((entry: FoxEntry): void => {
      maximum = Math.max(maximum, entry.tails);
    });
  } catch (e) {
    return maximum;
  }
  return maximum;
}
