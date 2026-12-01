export type QualityState = 'good' | 'unseen' | 'flicker' | 'stalled';

interface QualitySample {
  fresh: boolean;
  present: boolean;
}

/** 只保存姿态数字，以滚动中位数适应手机摆放。 */
export class YawBaseline {
  private samples: number[] = [];
  private cursor: number = 0;

  get ready(): boolean {
    return this.samples.length >= 15;
  }

  get value(): number {
    if (!this.ready) { return 0; }
    const sorted: number[] = this.samples.slice();
    sorted.sort((a: number, b: number): number => a - b);
    const middle: number = Math.floor(sorted.length / 2);
    return sorted.length % 2 === 0 ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle];
  }

  push(yaw: number): void {
    if (this.samples.length < 180) {
      this.samples.push(yaw);
    } else {
      this.samples[this.cursor] = yaw;
    }
    this.cursor = (this.cursor + 1) % 180;
  }

  deviation(yaw: number): number {
    return this.ready ? Math.abs(yaw - this.value) : 0;
  }
}

/** 最近一分钟的识别质量；累计统计贯穿本次专注。 */
export class DetectionQuality {
  private samples: QualitySample[] = [];
  private staleSeconds: number = 0;
  private totalFresh: number = 0;
  private totalPresent: number = 0;
  private totalPoor: number = 0;

  get freshSeconds(): number { return this.totalFresh; }
  get presentSeconds(): number { return this.totalPresent; }
  get poorSeconds(): number { return this.totalPoor; }

  update(fresh: boolean, present: boolean): QualityState {
    const sample: QualitySample = { fresh: fresh, present: present };
    this.samples.push(sample);
    if (this.samples.length > 60) { this.samples.shift(); }
    this.staleSeconds = fresh ? 0 : this.staleSeconds + 1;
    if (fresh) {
      this.totalFresh++;
      if (present) { this.totalPresent++; }
    }
    const state: QualityState = this.classify();
    if (state !== 'good') { this.totalPoor++; }
    return state;
  }

  reset(): void {
    this.samples = [];
    this.staleSeconds = 0;
  }

  private classify(): QualityState {
    if (this.staleSeconds >= 8) { return 'stalled'; }
    if (this.totalFresh >= 20 && this.totalPresent === 0) { return 'unseen'; }
    let fresh: number = 0;
    let present: number = 0;
    let switches: number = 0;
    let previous: boolean | undefined = undefined;
    for (let i: number = 0; i < this.samples.length; i++) {
      const sample: QualitySample = this.samples[i];
      if (!sample.fresh) { continue; }
      fresh++;
      if (sample.present) { present++; }
      if (previous !== undefined && previous !== sample.present) { switches++; }
      previous = sample.present;
    }
    const ratio: number = fresh > 0 ? present / fresh : 0;
    return fresh >= 30 && ratio >= 0.15 && ratio <= 0.75 && switches >= 8 ? 'flicker' : 'good';
  }
}
