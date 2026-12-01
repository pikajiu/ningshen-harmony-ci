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

// 每种尾巴数量对应的展开角度（度），正中不放尾巴
const TAIL_ANGLES: number[][] = [
  [],
  [-40],
  [-42, 42],
  [-66, -34, 50],
  [-64, -30, 30, 64],
  [-72, -46, -22, 30, 62],
  [-72, -48, -24, 24, 48, 72],
  [-74, -56, -38, -20, 26, 50, 72],
  [-74, -56, -38, -20, 20, 38, 56, 74],
  [-76, -61, -46, -31, -17, 22, 40, 58, 76]
];

const C_INK: string = '#2A2521';
const C_CINNABAR: string = '#C2462B';
const C_GOLD: string = '#B08F55';
const C_GLOW: string = 'rgba(205, 174, 115, 0.14)';
const C_GLOW_INNER: string = 'rgba(205, 174, 115, 0.10)';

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

  private tailWidth(n: number): number {
    return n <= 2 ? 15 : (n <= 4 ? 13.5 : (n <= 6 ? 12 : 10.5));
  }

  private tailLength(n: number): number {
    return n <= 5 ? 47 : 42;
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
    const w: number = growing ? this.tailWidth(this.oldCount) + (this.tailWidth(n) - this.tailWidth(this.oldCount)) * p : this.tailWidth(n);
    const ry: number = growing ? this.tailLength(this.oldCount) + (this.tailLength(n) - this.tailLength(this.oldCount)) * p : this.tailLength(n);
    const glow: number = n === 9 ? (growing ? this.phase(this.anim, 0.5, 1) : this.phase(t, 0.62, 0.92)) : 0;
    this.drawTailsAt(angles, alphas, w, ry, glow, growing ? this.newIndex : -1);
  }

  private drawTailsAt(angles: number[], alphas: number[], w: number, ry: number,
    glow: number, inkIndex: number): void {
    const colors: CoatColors = coatColors(this.previewCoat || (this.decorated ? this.coat : 'snow'));
    const ctx: CanvasRenderingContext2D = this.tailCtx;
    this.prepare(ctx);
    ctx.globalAlpha = glow;
    if (glow > 0) {
      ctx.fillStyle = C_GLOW;
      ctx.beginPath();
      ctx.arc(100, 112, 92, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = C_GLOW_INNER;
      ctx.beginPath();
      ctx.arc(100, 112, 70, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;
    const cy: number = 166 - ry;
    for (let i: number = 0; i < angles.length; i++) {
      ctx.save();
      ctx.translate(100, 168);
      ctx.rotate(angles[i] * Math.PI / 180);
      ctx.globalAlpha = alphas[i];
      ctx.beginPath();
      ctx.ellipse(0, cy - 168, w, ry, 0, 0, Math.PI * 2);
      ctx.fillStyle = colors.tail;
      ctx.fill();
      ctx.strokeStyle = colors.tailLine;
      ctx.lineWidth = 1.3;
      ctx.stroke();
      ctx.globalAlpha = 1;
      if (i === inkIndex) {
        const p: number = this.phase(this.anim, 0.1, 1);
        ctx.beginPath();
        ctx.arc(0, cy - 168 - ry * 0.6, 4 + 22 * p, 0, Math.PI * 2);
        ctx.fillStyle = `rgba(42,37,33,${0.10 * (1 - p)})`;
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

    // 眉心花钿：九尾时变金色
    ctx.globalAlpha = this.phase(t, 0.88, 1);
    this.fillPath(ctx, 'M100 78.5 Q102.6 83 100 88 Q97.4 83 100 78.5 Z', n === 9 ? C_GOLD : C_CINNABAR);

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
