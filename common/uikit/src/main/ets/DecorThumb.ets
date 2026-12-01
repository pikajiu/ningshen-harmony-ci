import { LengthMetricsUnit } from '@kit.ArkUI';
import { drawCushion, drawOrnament } from './DecorDraw';

/** 复用场景画法，按物品边界等比居中显示。 */
@Component
export struct DecorThumb {
  @Prop @Watch('redraw') kind: string = 'cushion';
  @Prop @Watch('redraw') itemKey: string = 'none';
  @Prop @Watch('redraw') thumbWidth: number = 80;
  @Prop @Watch('redraw') thumbHeight: number = 64;
  @StorageProp('darkMode') @Watch('redraw') darkMode: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings, LengthMetricsUnit.PX);

  redraw(): void {
    const ctx: CanvasRenderingContext2D = this.ctx;
    const width: number = vp2px(this.thumbWidth);
    const height: number = vp2px(this.thumbHeight);
    ctx.resetTransform();
    ctx.clearRect(0, 0, width, height);
    if (width <= 0 || height <= 0) {
      return;
    }
    const cushion: boolean = this.kind === 'cushion';
    const scale: number = Math.min(width / (cushion ? 108 : 44), height / (cushion ? 28 : 72));
    ctx.translate(width / 2, height / 2);
    ctx.scale(scale, scale);
    ctx.translate(cushion ? -100 : -42, cushion ? -172 : -142);
    if (this.itemKey === 'none') {
      ctx.save();
      ctx.strokeStyle = this.darkMode ? '#8F8478' : '#B9AD9E';
      ctx.lineWidth = 1.2;
      ctx.setLineDash(cushion ? [4, 4] : [3, 3]);
      ctx.beginPath();
      if (cushion) {
        ctx.ellipse(100, 172, 44, 8, 0, 0, Math.PI * 2);
      } else {
        ctx.arc(42, 152, 10, 0, Math.PI * 2);
      }
      ctx.stroke();
      if (!cushion) {
        ctx.beginPath();
        ctx.moveTo(30, 172);
        ctx.lineTo(54, 172);
        ctx.stroke();
      }
      ctx.restore();
    } else if (cushion) {
      drawCushion(ctx, this.itemKey, this.darkMode);
    } else {
      drawOrnament(ctx, this.itemKey, this.darkMode);
    }
  }

  build() {
    Canvas(this.ctx)
      .width(this.thumbWidth)
      .height(this.thumbHeight)
      .onReady(() => this.redraw())
  }
}
