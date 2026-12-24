import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { router } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { applyStatusBar } from '@ns/core';

interface PolicyParams {
  doc: string;
}

@Entry({ routeName: 'Policy' })
@Component
struct Policy {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  @State doc: string = 'privacy';
  @State lines: string[] = [];
  @State message: string = '正在读取…';
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  aboutToAppear(): void {
    const params: PolicyParams | undefined = router.getParams() as PolicyParams | undefined;
    this.doc = params !== undefined && params.doc === 'terms' ? 'terms' : 'privacy';
    this.load();
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
  }

  onPageHide(): void {
    this.pageVisible = false;
  }

  private async load(): Promise<void> {
    try {
      const path: string = this.doc === 'terms' ? 'legal/terms.md' : 'legal/privacy.md';
      const content: Uint8Array = await getContext(this).resourceManager.getRawFileContent(path);
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
      const lines: string[] = decoder.decodeToString(content).split('\n');
      const titleIndex: number = lines.findIndex((line: string): boolean => line.startsWith('# '));
      this.lines = lines.filter((line: string, index: number): boolean => index !== titleIndex);
      this.message = '';
    } catch (e) {
      hilog.error(0x0000, 'Policy', '文档读取失败：%{public}s', String(e));
      this.message = '暂时无法读取文档，请返回后重试';
    }
  }

  private clean(line: string): string {
    return line.replace(/\*\*/g, '').replace(/： +/g, '：');
  }

  @Builder
  documentLine(line: string) {
    if (line.trim().length === 0) {
      Blank().height(12)
    } else if (line.startsWith('# ')) {
      Text(this.clean(line.substring(2))).fontSize(26).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.ink')).width('100%').margin({ bottom: 12 })
    } else if (line.startsWith('## ')) {
      Text(this.clean(line.substring(3))).fontSize(18).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).width('100%').margin({ top: 20, bottom: 8 })
    } else if (line.startsWith('### ')) {
      Text(this.clean(line.substring(4))).fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).width('100%').margin({ top: 12, bottom: 6 })
    } else if (line.startsWith('- ')) {
      Row({ space: 8 }) {
        Text('·').fontSize(15).lineHeight(26).fontColor($r('app.color.ink'))
        Text(this.clean(line.substring(2))).fontSize(15).lineHeight(26)
          .fontColor($r('app.color.ink')).layoutWeight(1)
      }.width('100%').alignItems(VerticalAlign.Top)
    } else {
      Text(this.clean(line)).fontSize(15).lineHeight(26).fontColor($r('app.color.ink'))
        .fontWeight(line.startsWith('**') ? FontWeight.Medium : FontWeight.Normal).width('100%')
    }
  }

  @Builder
  wideHeader() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Normal }) {
        LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
      }.width(48).height(48).borderRadius(24).backgroundColor($r('app.color.card_soft'))
        .accessibilityText('返回').onClick((): void => { router.back(); })
      Text(this.doc === 'terms' ? '用户协议' : '隐私政策').fontSize(34).fontWeight(FontWeight.Bold).letterSpacing(4).fontColor($r('app.color.ink'))
      Blank()
      
    }.width('100%')
  }
  private readingScroller: Scroller = new Scroller();
  private headingOffsets: Map<number, number> = new Map<number, number>();
  @State selectedHeading: number = -1;

  @Builder
  wideBody() {
    Column({ space: 28 }) {
      this.wideHeader()
      Row({ space: 48 }) {
        Scroll() {
          Column({ space: 4 }) {
            ForEach(this.lines, (line: string, index: number): void => {
              if (line.startsWith('## ')) {
                Button({ type: ButtonType.Normal }) {
                  Text(this.clean(line.substring(3))).fontSize(15)
                    .fontColor(this.selectedHeading === index ? $r('app.color.on_ink') : $r('app.color.ink'))
                }
                  .width('100%').constraintSize({ minHeight: 48 }).padding(16).borderRadius(16).align(Alignment.Start)
                  .backgroundColor(this.selectedHeading === index ? $r('app.color.ink') : $r('app.color.paper'))
                  .accessibilityText(`${this.clean(line.substring(3))}${this.selectedHeading === index ? '，当前章节' : ''}`)
                  .onClick((): void => {
                    const offset: number | undefined = this.headingOffsets.get(index);
                    if (offset !== undefined) {
                      this.selectedHeading = index;
                      this.readingScroller.scrollTo({ xOffset: 0, yOffset: offset, animation: true });
                    }
                  })
              }
            }, (line: string, index: number): string => `${index}`)
          }.width('100%')
        }.width('24%').constraintSize({ maxWidth: 300 }).height('100%').scrollBar(BarState.Off).align(Alignment.Top)
        Scroll(this.readingScroller) {
          Column() {
            if (this.message.length > 0) { Text(this.message).fontSize(16).fontColor($r('app.color.ink')) }
            ForEach(this.lines, (line: string, index: number): void => {
              Column() { this.wideDocumentLine(line) }.width('100%')
                .onAreaChange((oldArea: Area, newArea: Area): void => {
                  if (line.startsWith('## ')) { this.headingOffsets.set(index, parseFloat(String(newArea.position.y))); }
                })
            }, (line: string, index: number): string => `${index}`)
          }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 44, bottom: 44, left: 48, right: 48 })
        }.layoutWeight(1).height('100%').backgroundColor($r('app.color.card')).borderRadius(32).scrollBar(BarState.Off)
      }.width('100%').layoutWeight(1).alignItems(VerticalAlign.Top)
    }.width('100%').height('100%').padding({ top: 64, bottom: 56, left: 56, right: 56 }).backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  wideDocumentLine(line: string) {
    if (line.trim().length === 0) {
      Blank().height(12)
    } else if (line.startsWith('# ')) {
      Text(this.clean(line.substring(2))).fontSize(26).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.ink')).width('100%').margin({ bottom: 12 })
    } else if (line.startsWith('## ')) {
      Text(this.clean(line.substring(3))).fontSize(24).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).width('100%').margin({ top: 20, bottom: 8 })
    } else if (line.startsWith('### ')) {
      Text(this.clean(line.substring(4))).fontSize(18).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink')).width('100%').margin({ top: 12, bottom: 6 })
    } else if (line.startsWith('- ')) {
      Row({ space: 8 }) {
        Text('·').fontSize(16).lineHeight(30).fontColor($r('app.color.body_text'))
        Text(this.clean(line.substring(2))).fontSize(16).lineHeight(30)
          .fontColor($r('app.color.body_text')).layoutWeight(1)
      }.width('100%').alignItems(VerticalAlign.Top)
    } else {
      Text(this.clean(line)).fontSize(16).lineHeight(30).fontColor($r('app.color.body_text'))
        .fontWeight(line.startsWith('**') ? FontWeight.Medium : FontWeight.Normal).width('100%')
    }
  }


  @Builder
  tallBody() {
    Column({ space: 24 }) {
      this.wideHeader()
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.lines, (line: string, index: number): void => {
          if (line.startsWith('## ')) {
            Button({ type: ButtonType.Normal }) {
              Text(this.clean(line.substring(3))).fontSize(15)
                .fontColor(this.selectedHeading === index ? $r('app.color.on_ink') : $r('app.color.ink'))
            }
              .constraintSize({ minHeight: 48 }).margin({ right: 8, bottom: 8 }).padding(16).borderRadius(16).align(Alignment.Start)
              .backgroundColor(this.selectedHeading === index ? $r('app.color.ink') : $r('app.color.paper'))
              .accessibilityText(`${this.clean(line.substring(3))}${this.selectedHeading === index ? '，当前章节' : ''}`)
              .onClick((): void => {
              const offset: number | undefined = this.headingOffsets.get(index);
              if (offset !== undefined) {
                this.selectedHeading = index;
                this.readingScroller.scrollTo({ xOffset: 0, yOffset: offset, animation: true });
              }
            })
          }
        }, (line: string, index: number): string => `${index}`)
      }.width('100%')
      Scroll(this.readingScroller) {
        Column() {
          if (this.message.length > 0) { Text(this.message).fontSize(16).fontColor($r('app.color.ink')) }
          ForEach(this.lines, (line: string, index: number): void => {
            Column() { this.wideDocumentLine(line) }.width('100%')
              .onAreaChange((oldArea: Area, newArea: Area): void => {
              if (line.startsWith('## ')) { this.headingOffsets.set(index, parseFloat(String(newArea.position.y))); }
            })
          }, (line: string, index: number): string => `${index}`)
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 44, bottom: 44, left: 48, right: 48 })
      }.layoutWeight(1).width('100%').backgroundColor($r('app.color.card')).borderRadius(32).scrollBar(BarState.Off).align(Alignment.Top)
    }.width('100%').height('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
      .backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  build() {
    if (this.wide) {
      this.wideBody()
    } else if (this.tall) {
      this.tallBody()
    } else {
    Stack() {
      Scroll() {
        Row() {
          Column() {
            Row({ space: 8 }) {
              Button('←', { type: ButtonType.Normal }).width(48).height(48).fontSize(26)
                .backgroundColor(Color.Transparent).fontColor($r('app.color.ink'))
                .accessibilityText('返回').onClick((): void => { router.back(); })
              Text(this.doc === 'terms' ? '用户协议' : '隐私政策').fontSize(26)
                .fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            }.width('100%').margin({ bottom: 20 })
            if (this.message.length > 0) {
              Text(this.message).fontSize(15).lineHeight(26).fontColor($r('app.color.ink'))
            }
            ForEach(this.lines, (line: string): void => {
              this.documentLine(line)
            }, (line: string, index: number): string => `${index}`)
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%').alignItems(HorizontalAlign.Start)
            .padding({ top: 48, left: 24, right: 24, bottom: 36 })

        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
