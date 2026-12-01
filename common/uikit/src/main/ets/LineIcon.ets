/**
 * 线条图标：路径按设计稿的 box×box 坐标写，显示为 iconSize vp。
 * Path 的 commands 单位是 px，这里先按屏幕密度把坐标换算好，图标在各种设备上大小一致。
 * 只支持绝对坐标的 M/L/H/V/C/Q/Z（不要用 A，弧线标志位会被一起缩放）。
 */
export function scaleCommands(d: string, k: number): string {
  let out: string = '';
  let num: string = '';
  for (let i: number = 0; i < d.length; i++) {
    const ch: string = d.charAt(i);
    const isNumChar: boolean = (ch >= '0' && ch <= '9') || ch === '.' || (ch === '-' && num === '');
    if (isNumChar) {
      num += ch;
    } else {
      if (num !== '') {
        out += (parseFloat(num) * k).toFixed(2);
        num = '';
      }
      out += ch;
    }
  }
  if (num !== '') {
    out += (parseFloat(num) * k).toFixed(2);
  }
  return out;
}

@Component
export struct LineIcon {
  @Prop d: string = '';
  /** 显示尺寸（vp） */
  @Prop iconSize: number = 22;
  /** 路径坐标系的边长 */
  @Prop box: number = 24;
  @Prop color: ResourceColor = Color.Black;
  /** true 为实心填充，false 为描边 */
  @Prop filled: boolean = false;
  /** 线宽，按 box 坐标计 */
  @Prop lineWidth: number = 1.8;

  build() {
    Path()
      .commands(scaleCommands(this.d, vp2px(this.iconSize) / this.box))
      .width(this.iconSize)
      .height(this.iconSize)
      .fill(this.filled ? this.color : Color.Transparent)
      .stroke(this.filled ? Color.Transparent : this.color)
      .strokeWidth(this.lineWidth * this.iconSize / this.box)
      .strokeLineCap(LineCapStyle.Round)
      .strokeLineJoin(LineJoinStyle.Round)
  }
}
