import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { applyStatusBar } from '@ns/core';
import { promptAction, router } from '@kit.ArkUI';
import { AningFox } from '@ns/uikit';
import { COATS, CUSHIONS, ORNAMENTS, DecorItem, cushionColor } from '@ns/uikit';
import { unlockedTails } from '@ns/data';
import { tailsAt, tailThresholds, tailName } from '@ns/core';

interface WideDecorGroup {
  title: string;
  items: DecorItem[];
  storageKey: string;
}

interface WideDecorChoice {
  item: DecorItem;
  storageKey: string;
}

@Entry({ routeName: 'Decor' })
@Component
struct Decor {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State wideFoxSize: number = 200;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  private pageVisible: boolean = false;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  @StorageLink('practiceHours') practiceHours: number = 0;
  @StorageLink('goalTotalHours') goalTotalHours: number = 500;
  @StorageLink('foxCoat') coat: string = 'snow';
  @StorageLink('cushion') cushion: string = 'plain';
  @StorageLink('ornament') ornament: string = 'none';
  @State unlocked: number = 1;

  onPageHide(): void {
    this.pageVisible = false;
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.unlocked = this.tails();
    unlockedTails(this.tails()).then((value: number): void => {
      this.unlocked = value;
    }).catch((e: Object): void => {
      this.unlocked = this.tails();
    });
  }

  private tails(): number {
    return tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours));
  }

  private available(item: DecorItem): boolean {
    return item.unlockTails <= Math.max(this.unlocked, this.tails());
  }

  private selected(storageKey: string): string {
    if (storageKey === 'foxCoat') {
      return this.coat;
    }
    return storageKey === 'cushion' ? this.cushion : this.ornament;
  }

  private choose(item: DecorItem, storageKey: string): void {
    if (!this.available(item)) {
      promptAction.showToast({ message: `修到${tailName(item.unlockTails)}解锁` });
      return;
    }
    AppStorage.setOrCreate<string>(storageKey, item.key);
  }

  @Builder
  chip(item: DecorItem, storageKey: string) {
    Row({ space: 8 }) {
      if (storageKey === 'ornament' && item.key === 'none') {
        Column().width(20).height(20).borderRadius(10).backgroundColor(Color.Transparent)
          .border({ width: 1, color: $r('app.color.line') })
          .opacity(this.available(item) ? 1 : 0.5)
      } else {
        Column().width(20).height(20).borderRadius(10).backgroundColor(storageKey === 'cushion' && this.darkMode ? cushionColor(item.key, true) : item.swatch)
          .border({ width: 1, color: $r('app.color.line') })
          .opacity(this.available(item) ? 1 : 0.5)
      }
      Column({ space: 4 }) {
        Text(item.name).fontSize(14)
          .fontColor(this.available(item) ? $r('app.color.ink') : $r('app.color.muted'))
        if (!this.available(item)) {
          Text(`${tailName(item.unlockTails)}解锁`).fontSize(11).fontColor($r('app.color.muted'))
        }
      }.alignItems(HorizontalAlign.Start)
    }.constraintSize({ minHeight: 48 }).padding(12).borderRadius(14)
    .backgroundColor($r('app.color.card'))
    .border({ width: this.selected(storageKey) === item.key ? 1.5 : 1,
      color: this.selected(storageKey) === item.key ? $r('app.color.ink') : $r('app.color.line') })
    .opacity(1)
    .margin({ right: 8, bottom: 8 })
    .accessibilityGroup(true)
    .accessibilityText(`${item.name}${this.selected(storageKey) === item.key ? '，已选中' : ''}${this.available(item) ? '' : '，' + tailName(item.unlockTails) + '解锁'}`)
    .onClick((): void => { this.choose(item, storageKey); })
  }

  @Builder
  options(title: string, items: DecorItem[], storageKey: string) {
    Column({ space: 16 }) {
      Text(title).fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(items, (item: DecorItem): void => {
          this.chip(item, storageKey)
        }, (item: DecorItem): string => item.key)
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start).padding(22)
    .backgroundColor($r('app.color.card')).borderRadius(24)
  }

  @Builder
  wideChoice(p: WideDecorChoice) {
    Column({ space: 8 }) {
      Circle().width(44).height(44)
        .fill(p.storageKey === 'cushion' && this.darkMode ? cushionColor(p.item.key, true) : p.item.swatch)
        .stroke($r('app.color.line')).strokeWidth(1)
      Text(p.item.name).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text(!this.available(p.item) ? `${tailName(p.item.unlockTails)}解锁` :
        (this.selected(p.storageKey) === p.item.key ? '使用中' : ''))
        .fontSize(11).fontColor($r('app.color.muted'))
    }.width(112).height(116).justifyContent(FlexAlign.Center).borderRadius(22)
      .backgroundColor(this.selected(p.storageKey) === p.item.key ? $r('app.color.paper') : $r('app.color.card'))
      .border({ width: this.selected(p.storageKey) === p.item.key ? 2 : 1,
        color: this.selected(p.storageKey) === p.item.key ? $r('app.color.ink') : $r('app.color.list_separator') })
      .opacity(this.available(p.item) ? 1 : 0.5).margin({ right: 12, bottom: 12 })
      .accessibilityGroup(true)
      .accessibilityText(`${p.item.name}，${this.selected(p.storageKey) === p.item.key ? '使用中' :
        (this.available(p.item) ? '可使用' : tailName(p.item.unlockTails) + '解锁')}`)
      .onClick((): void => { this.choose(p.item, p.storageKey); })
  }

  private wideSummary(): string {
    const coat: DecorItem | undefined = COATS.find((item: DecorItem): boolean => item.key === this.coat);
    const cushion: DecorItem | undefined = CUSHIONS.find((item: DecorItem): boolean => item.key === this.cushion);
    const ornament: DecorItem | undefined = ORNAMENTS.find((item: DecorItem): boolean => item.key === this.ornament);
    return `${coat === undefined ? '' : coat.name} · ${cushion === undefined ? '' : cushion.name} · ${ornament === undefined ? '' : ornament.name}`;
  }

  @Builder
  wideOptions(p: WideDecorGroup) {
    Column({ space: 14 }) {
      Text(p.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(p.items, (item: DecorItem): void => {
          this.wideChoice({ item: item, storageKey: p.storageKey })
        }, (item: DecorItem): string => item.key)
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  wideHeader() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Normal }) {
        LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
      }.width(48).height(48).borderRadius(24).backgroundColor($r('app.color.card_soft'))
        .accessibilityText('返回').onClick((): void => { router.back(); })
      Text('书斋装扮').fontSize(34).fontWeight(FontWeight.Bold).letterSpacing(4).fontColor($r('app.color.ink'))
      Blank()
      
    }.width('100%')
  }
  @Builder
  wideBody() {
    Column({ space: 28 }) {
      this.wideHeader()
      Row({ space: 24 }) {
        Column({ space: 22 }) {
          AningFox({ tails: this.tails(), foxSize: this.wideFoxSize, eyesOpen: false, breathing: true })
          Text(this.wideSummary()).fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Text('修到更多尾巴，会解锁新的装扮').fontSize(14).fontColor($r('app.color.muted'))
        }.width('40%').height('100%').justifyContent(FlexAlign.Center).backgroundColor($r('app.color.card_soft')).borderRadius(32)
          .onAreaChange((oldArea: Area, newArea: Area): void => {
            this.wideFoxSize = Math.max(120, Math.min(350, parseFloat(String(newArea.width)) - 64));
          })
        Scroll() {
          Column({ space: 26 }) {
            this.wideOptions({ title: '毛色', items: COATS, storageKey: 'foxCoat' })
            this.wideOptions({ title: '蒲团', items: CUSHIONS, storageKey: 'cushion' })
            this.wideOptions({ title: '摆件', items: ORNAMENTS, storageKey: 'ornament' })
          }.width('100%').padding(30).backgroundColor($r('app.color.card')).borderRadius(32)
        }.layoutWeight(1).height('100%').scrollBar(BarState.Off)
      }.width('100%').layoutWeight(1).alignItems(VerticalAlign.Top)
    }.width('100%').height('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor($r('app.color.paper'))
  }

  @Builder
  tallChoice(p: WideDecorChoice) {
    Column({ space: 8 }) {
      Circle().width(44).height(44)
        .fill(p.storageKey === 'cushion' && this.darkMode ? cushionColor(p.item.key, true) : p.item.swatch)
        .stroke($r('app.color.line')).strokeWidth(1)
      Text(p.item.name).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      Text(!this.available(p.item) ? `${tailName(p.item.unlockTails)}解锁` :
      (this.selected(p.storageKey) === p.item.key ? '使用中' : ''))
        .fontSize(11).fontColor($r('app.color.muted'))
    }.width('100%').height(116).justifyContent(FlexAlign.Center).borderRadius(22)
      .backgroundColor(this.selected(p.storageKey) === p.item.key ? $r('app.color.paper') : $r('app.color.card'))
      .border({ width: this.selected(p.storageKey) === p.item.key ? 2 : 1,
      color: this.selected(p.storageKey) === p.item.key ? $r('app.color.ink') : $r('app.color.list_separator') })
      .opacity(this.available(p.item) ? 1 : 0.5)
      .accessibilityGroup(true)
      .accessibilityText(`${p.item.name}，${this.selected(p.storageKey) === p.item.key ? '使用中' :
      (this.available(p.item) ? '可使用' : tailName(p.item.unlockTails) + '解锁')}`)
      .onClick((): void => { this.choose(p.item, p.storageKey); })
  }

  @Builder
  tallOptions(p: WideDecorGroup) {
    Column({ space: 14 }) {
      Text(p.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink')).width('100%')
      Grid() {
        ForEach(p.items, (item: DecorItem): void => {
          GridItem() { this.tallChoice({ item: item, storageKey: p.storageKey }) }
        }, (item: DecorItem): string => item.key)
      }.columnsTemplate('1fr 1fr 1fr 1fr 1fr').columnsGap(12).rowsGap(12)
        .width('100%').height(Math.ceil(p.items.length / 5) * 128 - 12).enableScrollInteraction(false)
    }.width('100%').padding(24).backgroundColor($r('app.color.card')).borderRadius(28)
  }

  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 24 }) {
        this.wideHeader()
        Column({ space: 12 }) {
          AningFox({ tails: this.tails(), foxSize: 280, eyesOpen: false, breathing: true })
          Text(this.wideSummary()).fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Text('修到更多尾巴，会解锁新的装扮').fontSize(14).fontColor($r('app.color.muted'))
        }.width('100%').padding(28).backgroundColor($r('app.color.card_soft')).borderRadius(32)
        this.tallOptions({ title: '毛色', items: COATS, storageKey: 'foxCoat' })
        this.tallOptions({ title: '蒲团', items: CUSHIONS, storageKey: 'cushion' })
        this.tallOptions({ title: '摆件', items: ORNAMENTS, storageKey: 'ornament' })
      }.width('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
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
          Column({ space: 20 }) {
            Row({ space: 8 }) {
              Button('←', { type: ButtonType.Normal }).width(44).height(44).fontSize(26)
                .backgroundColor(Color.Transparent).fontColor($r('app.color.ink'))
                .accessibilityText('返回').onClick((): void => { router.back(); })
              Text('书斋装扮').fontSize(26).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            }.width('100%')
            Stack({ alignContent: Alignment.Center }) {
              Column().width(200).height(200).borderRadius(100).backgroundColor($r('app.color.card_soft'))
              AningFox({ tails: this.tails(), foxSize: 220, eyesOpen: false, breathing: true })
            }.width('100%').height(264).padding(22)
              .backgroundColor($r('app.color.card')).borderRadius(24)
            this.options('毛色', COATS, 'foxCoat')
            this.options('蒲团', CUSHIONS, 'cushion')
            this.options('摆件', ORNAMENTS, 'ornament')
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%').alignItems(HorizontalAlign.Start)
            .padding({ top: 48, left: 24, right: 24, bottom: 36 })

        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off)
    }.width('100%').height('100%').backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
