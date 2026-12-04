import { LengthMetricsUnit } from '@kit.ArkUI';
import { CoatColors, coatColors } from './Decor';
import { drawCushion, drawOrnament } from './DecorDraw';

/**
 * 阿凝：白狐角色组件（几何造型定稿版）
 *
 * 画法和设计稿完全一致：在一个 224×224 的虚拟坐标里画，再按 size 缩放。
 * 分四层叠起来：尾巴层（会随呼吸摆动）、身体层、闭眼层、睁眼层。
 * 规则：阿凝只在你走神时睁眼（eyesOpen = true），其他时候一律闭眼。
 */

const VIEW: number = 224;
const OFFSET: number = 12;

// 每种尾巴数量对应的展开角度（度），与 iOS AningFox.swift 保持一致
const TAIL_ANGLES: number[][] = [
  [],
  [-42],
  [-46, 46],
  [-58, 0, 58],
  [-68, -26, 26, 68],
  [-74, -38, 0, 38, 74],
  [-78, -48, -18, 18, 48, 78],
  [-82, -56, -28, 0, 28, 56, 82],
  [-84, -60, -36, -13, 13, 36, 60, 84],
  [-84, -63, -42, -21, 0, 21, 42, 63, 84]
];

const C_INK: string = '#2A2521';
const C_CINNABAR: string = '#C2462B';
const C_GOLD: string = '#B08F55';

@Component
export struct AningFox {
  @Prop @Watch('redrawAll') decorated: boolean = true;
  @StorageProp('foxCoat') @Watch('redrawAll') coat: string = 'snow';
  @StorageProp('darkMode') @Watch('redrawAll') darkMode: boolean = false;
  @StorageProp('cushion') @Watch('redrawAll') cushion: string = 'plain';
  @StorageProp('ornament') @Watch('redrawAll') ornament: string = 'none';
  @Prop @Watch('redrawAll') previewCoat: string = '';
  @Prop @Watch('redrawAll') previewCushion: string = '';
  @Prop @Watch('redrawAll') previewOrnament: string = '';
  /** 尾巴数量 1~9 */
  @Prop @Watch('onTailsChange') tails: number = 1;
  @Prop @Watch('onIntroChange') intro: boolean = false;
  @Prop growTail: boolean = false;
  /** 是否睁眼：只在走神时为 true */
  @Prop eyesOpen: boolean = false;
  @Prop dim: boolean = false;
  /** 深色背景上使用（调整蒲团与摆件颜色） */
  @Prop @Watch('redrawAll') night: boolean = false;
  /** 显示尺寸（vp） */
  @Prop foxSize: number = 200;
  /** 专注时尾巴随呼吸摆动 */
  @Prop @Watch('onBreathingChange') breathing: boolean = false;

  @State sway: number = 0;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private tailCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings, LengthMetricsUnit.PX);
  private bodyCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings, LengthMetricsUnit.PX);
  private closedCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings, LengthMetricsUnit.PX);
  private openCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings, LengthMetricsUnit.PX);

  private anim: number = 1;
  private frameTimer: number = -1;
  private animationKind: string = '';
  private bodyReady: boolean = false;
  private introDone: boolean = false;
  private prevTails: number = 1;
  private oldCount: number = 0;
  private newIndex: number = 0;
  private startAngles: number[] = [];

  aboutToAppear(): void {
    this.prevTails = this.tailCount(this.tails);
  }

  aboutToDisappear(): void {
    this.stopFrames();
    this.bodyReady = false;
  }

  private tailCount(value: number): number {
    return Math.max(0, Math.min(9, Math.floor(value)));
  }

  private easeOut(t: number): number {
    return 1 - Math.pow(1 - t, 3);
  }

  private phase(t: number, a: number, b: number): number {
    return Math.max(0, Math.min(1, (t - a) / (b - a)));
  }

  private introProgress(): number {
    if (this.animationKind === 'intro') {
      return this.anim;
    }
    return this.intro && !this.introDone ? 0 : 1;
  }

  private stopFrames(): void {
    if (this.frameTimer !== -1) {
      clearInterval(this.frameTimer);
      this.frameTimer = -1;
    }
  }

  private startFrames(kind: string, duration: number): void {
    this.stopFrames();
    this.animationKind = kind;
    this.anim = 0;
    const started: number = Date.now();
    this.redrawAll();
    this.drawOpenEyes();
    this.frameTimer = setInterval(() => {
      this.anim = Math.min(1, (Date.now() - started) / duration);
      if (this.anim >= 1) {
        if (this.animationKind === 'intro') {
          this.introDone = true;
        }
        this.animationKind = '';
        this.stopFrames();
        this.drawOpenEyes();
      }
      this.redrawAll();
    }, 16);
  }

  onIntroChange(): void {
    if (this.intro && this.bodyReady) {
      this.introDone = false;
      this.startFrames('intro', 2600);
    } else if (!this.intro && this.animationKind === 'intro') {
      this.stopFrames();
      this.animationKind = '';
      this.anim = 1;
      this.redrawAll();
      this.drawOpenEyes();
    }
  }

  private onBodyReady(): void {
    this.bodyReady = true;
    if (this.intro && !this.introDone) {
      this.startFrames('intro', 2600);
    } else {
      this.drawBody();
    }
  }

  onTailsChange(): void {
    const n: number = this.tailCount(this.tails);
    const old: number = this.prevTails;
    this.prevTails = n;
    if (this.growTail && this.bodyReady && n === old + 1 && this.introProgress() === 1) {
      this.oldCount = old;
      const before: number[] = TAIL_ANGLES[old];
      const after: number[] = TAIL_ANGLES[n];
      let best: number = Number.MAX_VALUE;
      this.newIndex = 0;
      for (let k: number = 0; k <= old; k++) {
        let cost: number = 0;
        for (let j: number = 0; j < old; j++) {
          cost += Math.abs(before[j] - after[j < k ? j : j + 1]);
        }
        if (cost < best) {
          best = cost;
          this.newIndex = k;
        }
      }
      this.startAngles = [];
      for (let i: number = 0; i < n; i++) {
        if (i === this.newIndex) {
          // 新尾从相邻两条旧尾的中间长出；在最边上时贴着最近的那条
          const left: number = before[Math.max(0, i - 1)] ?? 0;
          const right: number = before[Math.min(old - 1, i)] ?? 0;
          this.startAngles.push(old === 0 ? 0 : (left + right) / 2);
        } else {
          this.startAngles.push(before[i < this.newIndex ? i : i - 1]);
        }
      }
      this.startFrames('grow', 1800);
    } else {
      if (this.animationKind === 'grow') {
        this.stopFrames();
        this.animationKind = '';
        this.anim = 1;
      }
      this.redrawAll();
    }
  }

  redrawAll(): void {
    this.drawTails();
    this.drawBody();
    this.drawClosedEyes();
    this.drawOpenEyes();
  }

  onBreathingChange(): void {
    if (this.breathing) {
      this.sway = -1.6;
      // 约 4 秒一个来回：2 秒摆过去，2 秒摆回来
      animateTo({
        duration: 2000,
        curve: Curve.EaseInOut,
        iterations: -1,
        playMode: PlayMode.Alternate
      }, () => {
        this.sway = 1.6;
      });
    } else {
      animateTo({ duration: 300 }, () => {
        this.sway = 0;
      });
    }
  }

  /** 把 224 虚拟坐标映射到实际尺寸 */
  private prepare(ctx: CanvasRenderingContext2D): void {
    ctx.resetTransform();
    const sizePx: number = vp2px(this.foxSize);
    ctx.clearRect(0, 0, sizePx, sizePx);
    const k: number = sizePx / VIEW;
    ctx.scale(k, k);
    ctx.translate(OFFSET, OFFSET);
  }

  private fillPath(ctx: CanvasRenderingContext2D, d: string, color: string): void {
    ctx.fillStyle = color;
    ctx.fill(new Path2D(d));
  }

  private strokePath(ctx: CanvasRenderingContext2D, d: string, color: string, width: number): void {
    ctx.strokeStyle = color;
    ctx.lineWidth = width;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.stroke(new Path2D(d));
  }

  private tailScale(n: number): number {
    return n <= 4 ? 1.0 : (n <= 6 ? 0.97 : 0.94);
  }

  private traceSilkyTail(ctx: CanvasRenderingContext2D): void {
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.bezierCurveTo(-92, -116, -112, -292, -58, -448);
    ctx.bezierCurveTo(-34, -518, -6, -566, 38, -612);
    ctx.bezierCurveTo(18, -528, 60, -452, 80, -342);
    ctx.bezierCurveTo(100, -228, 73, -88, 0, 0);
    ctx.closePath();
  }

  private drawTails(): void {
    const n: number = this.tailCount(this.tails);
    const targets: number[] = TAIL_ANGLES[n];
    const angles: number[] = [];
    const alphas: number[] = [];
    const t: number = this.introProgress();
    const growing: boolean = this.animationKind === 'grow';
    const p: number = growing ? this.easeOut(this.anim) : 1;
    for (let i: number = 0; i < targets.length; i++) {
      // 各条尾巴错开依次展开，保证 t = 0.92 前全部到位
      const q: number = this.easeOut(this.phase(this.phase(t, 0.62, 0.92), i * 0.06, 1));
      angles.push(growing ? this.startAngles[i] + (targets[i] - this.startAngles[i]) * p : targets[i] * q);
      alphas.push(growing ? (i === this.newIndex ? this.easeOut(this.phase(this.anim, 0, 0.7)) : 1) : q);
    }
    const scale: number = growing
      ? this.tailScale(this.oldCount) + (this.tailScale(n) - this.tailScale(this.oldCount)) * p
      : this.tailScale(n);
    const glow: number = n === 9 ? (growing ? this.phase(this.anim, 0.5, 1) : this.phase(t, 0.62, 0.92)) : 0;
    this.drawTailsAt(angles, alphas, scale, glow, growing ? this.newIndex : -1);
  }

  private drawTailsAt(angles: number[], alphas: number[], scale: number,
    glow: number, inkIndex: number): void {
    const colors: CoatColors = coatColors(this.previewCoat || (this.decorated ? this.coat : 'snow'));
    const ctx: CanvasRenderingContext2D = this.tailCtx;
    this.prepare(ctx);
    if (glow > 0) {
      const halo: CanvasGradient = ctx.createRadialGradient(100, 102, 8, 100, 102, 96);
      halo.addColorStop(0, `rgba(${colors.tailAura}, ${0.20 * glow})`);
      halo.addColorStop(0.65, `rgba(${colors.tailAura}, ${0.06 * glow})`);
      halo.addColorStop(1, `rgba(${colors.tailAura}, 0)`);
      ctx.fillStyle = halo;
      ctx.beginPath();
      ctx.arc(100, 102, 96, 0, Math.PI * 2);
      ctx.fill();
    }
    const rootX: number = 100;
    const rootY: number = 149.4;
    const unit: number = 0.2054 * scale;
    const ordered: number[] = [];
    for (let i: number = 0; i < angles.length; i++) {
      ordered.push(i);
    }
    ordered.sort((a: number, b: number) => Math.abs(angles[b]) - Math.abs(angles[a]));
    for (let k: number = 0; k < ordered.length; k++) {
      const i: number = ordered[k];
      const baseAngle: number = angles[i];
      const dist: number = Math.abs(baseAngle) / 84.0;
      const lengthFactor: number = 1.05 - dist * 0.11;
      const mirror: number = baseAngle < 0 ? -1 : 1;
      ctx.save();
      ctx.translate(rootX, rootY);
      ctx.rotate(baseAngle * Math.PI / 180);
      ctx.scale(unit * mirror * lengthFactor, unit * lengthFactor);
      ctx.globalAlpha = alphas[i];
      const grad: CanvasGradient = ctx.createLinearGradient(0, 0, 34, -610);
      grad.addColorStop(0.0, colors.tailRoot);
      grad.addColorStop(0.52, colors.tailMid);
      grad.addColorStop(0.92, colors.tailTip);
      grad.addColorStop(1.0, 'rgba(255, 255, 255, 0.95)');
      this.traceSilkyTail(ctx);
      ctx.fillStyle = grad;
      ctx.fill();
      ctx.strokeStyle = 'rgba(255, 255, 255, 0.55)';
      ctx.lineWidth = 2.2;
      ctx.stroke();
      ctx.globalAlpha = 1;
      if (i === inkIndex) {
        const p: number = this.phase(this.anim, 0.1, 1);
        ctx.beginPath();
        ctx.arc(16, -420, 20 + 96 * p, 0, Math.PI * 2);
        ctx.fillStyle = `rgba(${colors.tailAura}, ${0.22 * (1 - p)})`;
        ctx.fill();
      }
      ctx.restore();
    }
    ctx.globalAlpha = 1;
    ctx.setLineDash([]);
  }

  private bodyFill(ctx: CanvasRenderingContext2D, d: string, color: string, t: number): void {
    ctx.globalAlpha = this.phase(t, 0.5, 0.75);
    this.fillPath(ctx, d, color);
    ctx.globalAlpha = 1;
  }

  private bodyStroke(ctx: CanvasRenderingContext2D, d: string, color: string, width: number, t: number): void {
    if (t >= 1) {
      if (width > 0) {
        this.strokePath(ctx, d, color, width);
      }
      return;
    }
    const fill: number = this.phase(t, 0.5, 0.75);
    ctx.globalAlpha = fill;
    if (width > 0) {
      this.strokePath(ctx, d, color, width);
    }
    ctx.globalAlpha = 0.7 * (1 - fill);
    ctx.setLineDash([420, 420]);
    ctx.lineDashOffset = 420 * (1 - this.phase(t, 0.08, 0.55));
    if (t > 0.08 && t < 0.75) {
      this.strokePath(ctx, d, C_INK, 1.4);
    }
    ctx.setLineDash([]);
    ctx.lineDashOffset = 0;
    ctx.globalAlpha = 1;
  }

  private drawBody(): void {
    const colors: CoatColors = coatColors(this.previewCoat || (this.decorated ? this.coat : 'snow'));
    const ctx: CanvasRenderingContext2D = this.bodyCtx;
    this.prepare(ctx);
    const n: number = this.tailCount(this.tails);
    const t: number = this.introProgress();
    ctx.globalAlpha = this.phase(t, 0, 0.15);

    // 蒲团
    drawCushion(ctx, this.previewCushion || (this.decorated ? this.cushion : 'plain'), this.night || this.darkMode);

    ctx.globalAlpha = 1;
    if ((this.decorated || this.previewOrnament !== '') && this.foxSize >= 120) {
      ctx.globalAlpha = this.phase(t, 0.9, 1);
      ctx.save();
      // 左移以避开九尾最外侧尾尖。
      ctx.translate(-6, 0);
      drawOrnament(ctx, this.previewOrnament || this.ornament, this.night || this.darkMode);
      ctx.restore();
      ctx.globalAlpha = 1;
    }

    // 身体、腿、胸前白
    const body: string = 'M100 108 C 84 108, 70 136, 72 170 L128 170 C 130 136, 116 108, 100 108 Z';
    this.bodyFill(ctx, body, colors.body, t);
    this.bodyStroke(ctx, body, colors.bodyLine, 1.2, t);
    this.bodyStroke(ctx, 'M91 170 L91 150 M109 170 L109 150', colors.faceLine, 1.4, t);
    this.bodyFill(ctx, 'M100 116 L110 125 L100 144 L90 125 Z', colors.chest, t);
    if (t < 0.75) {
      this.bodyStroke(ctx, 'M100 116 L110 125 L100 144 L90 125 Z', colors.chest, 0, t);
    }

    // 耳朵
    const earL: string = 'M70 78 L77 44 L94 74 Z';
    const earR: string = 'M130 78 L123 44 L106 74 Z';
    this.bodyFill(ctx, earL, colors.body, t);
    this.bodyStroke(ctx, earL, colors.faceLine, 1.2, t);
    this.bodyFill(ctx, earR, colors.body, t);
    this.bodyStroke(ctx, earR, colors.faceLine, 1.2, t);
    this.bodyFill(ctx, 'M76 73 L79 55 L88 71 Z', colors.earInner, t);
    if (t < 0.75) {
      this.bodyStroke(ctx, 'M76 73 L79 55 L88 71 Z', colors.earInner, 0, t);
    }
    this.bodyFill(ctx, 'M124 73 L121 55 L112 71 Z', colors.earInner, t);
    if (t < 0.75) {
      this.bodyStroke(ctx, 'M124 73 L121 55 L112 71 Z', colors.earInner, 0, t);
    }

    // 三角脸
    const face: string = 'M66 76 Q100 68 134 76 L105 115 Q100 120 95 115 Z';
    this.bodyFill(ctx, face, colors.body, t);
    this.bodyStroke(ctx, face, colors.faceLine, 1.2, t);

    // 眉心三瓣莲花钿：1-8 尾朱砂，九尾鎏金
    const huadianAlpha: number = this.phase(t, 0.88, 1);
    const huadianColor: string = n === 9 ? C_GOLD : C_CINNABAR;
    ctx.globalAlpha = huadianAlpha;
    this.fillPath(ctx, 'M100 77.2 Q102.2 81.6 100 85.2 Q97.8 81.6 100 77.2 Z', huadianColor);
    ctx.globalAlpha = huadianAlpha * 0.92;
    this.fillPath(ctx, 'M95.6 80.2 Q98.0 82.2 98.2 85.0 Q95.4 83.4 95.6 80.2 Z', huadianColor);
    this.fillPath(ctx, 'M104.4 80.2 Q102.0 82.2 101.8 85.0 Q104.6 83.4 104.4 80.2 Z', huadianColor);
    ctx.globalAlpha = huadianAlpha;

    // 鼻子
    this.fillPath(ctx, 'M97.5 108 L102.5 108 L100 111 Z', colors.eye);
    ctx.globalAlpha = 1;
    ctx.setLineDash([]);
  }

  private drawClosedEyes(): void {
    const colors: CoatColors = coatColors(this.previewCoat || (this.decorated ? this.coat : 'snow'));
    const ctx: CanvasRenderingContext2D = this.closedCtx;
    this.prepare(ctx);
    const p: number = this.phase(this.introProgress(), 0.88, 1);
    ctx.globalAlpha = p;
    if (p < 1) {
      ctx.setLineDash([20, 20]);
      ctx.lineDashOffset = 20 * (1 - p);
    }
    this.strokePath(ctx, 'M81 91 Q86 94.6 91 91', colors.eye, 1.8);
    this.strokePath(ctx, 'M109 91 Q114 94.6 119 91', colors.eye, 1.8);
    ctx.globalAlpha = 1;
    ctx.setLineDash([]);
    ctx.lineDashOffset = 0;
  }

  private drawOpenEyes(): void {
    // 豆豆眼：两粒竖着的小圆角长条
    const ctx: CanvasRenderingContext2D = this.openCtx;
    this.prepare(ctx);
    if (this.introProgress() < 1) {
      return;
    }
    ctx.fillStyle = coatColors(this.previewCoat || (this.decorated ? this.coat : 'snow')).eye;
    const centers: number[] = [86, 114];
    for (let i: number = 0; i < centers.length; i++) {
      const x: number = centers[i];
      // 上下各一个半圆，中间直边：宽 4.4、高 8
      ctx.beginPath();
      ctx.arc(x, 90.2, 2.2, Math.PI, 0);
      ctx.lineTo(x + 2.2, 93.8);
      ctx.arc(x, 93.8, 2.2, 0, Math.PI);
      ctx.closePath();
      ctx.fill();
    }
  }

  build() {
    Stack() {
      Canvas(this.tailCtx)
        .width(this.foxSize)
        .height(this.foxSize)
        .onReady(() => this.drawTails())
        // 隐式动画只作用于写在它前面的属性，放在 rotate 前，避免干扰摆尾的 animateTo
        .opacity(this.dim ? 0.45 : 1)
        .animation({ duration: 600, curve: Curve.EaseInOut })
        // 尾巴绕尾根摆动：尾根在虚拟坐标 (100, 168)，换算成比例是 (50%, 80.36%)
        .rotate({ angle: this.sway, centerX: '50%', centerY: '80.36%' })

      Canvas(this.bodyCtx)
        .width(this.foxSize)
        .height(this.foxSize)
        .onReady(() => this.onBodyReady())

      Canvas(this.closedCtx)
        .width(this.foxSize)
        .height(this.foxSize)
        .onReady(() => this.drawClosedEyes())
        .opacity(this.eyesOpen ? 0 : 1)
        .animation({ duration: 600, curve: Curve.EaseInOut })

      Canvas(this.openCtx)
        .width(this.foxSize)
        .height(this.foxSize)
        .onReady(() => this.drawOpenEyes())
        .opacity(this.eyesOpen ? 1 : 0)
        .animation({ duration: 600, curve: Curve.EaseInOut })
    }
    .width(this.foxSize)
    .height(this.foxSize)
    .onAppear(() => this.onBreathingChange())
    .accessibilityText(`阿凝，${this.tails} 尾，${this.eyesOpen ? '睁着眼' : '闭眼静坐'}`)
  }
}
