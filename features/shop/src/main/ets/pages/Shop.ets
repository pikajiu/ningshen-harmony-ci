import { WIDE_LAYOUT_KEY, TALL_LAYOUT_KEY } from '@ns/core';
import { LineIcon } from '@ns/uikit';
import { CONTENT_MAX_WIDTH } from '@ns/uikit';
import { promptAction, router } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { StateKeys, tailsAt, tailThresholds, tailName, applyStatusBar } from '@ns/core';
import { Stones, unlockedTails } from '@ns/data';
import { AningFox, DecorThumb, DecorItem, COATS, CUSHIONS, ORNAMENTS } from '@ns/uikit';

interface ShopTab {
  category: string;
  label: string;
}

@Entry({ routeName: 'Shop' })
@Component
struct Shop {
  @StorageProp(WIDE_LAYOUT_KEY) wide: boolean = false;
  @StorageProp(TALL_LAYOUT_KEY) tall: boolean = false;
  @State wideFoxSize: number = 200;
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  @StorageProp('practiceHours') practiceHours: number = 0;
  @StorageProp('goalTotalHours') goalTotalHours: number = 500;
  @StorageLink('stones') balance: number = 0;
  @StorageLink('foxCoat') coat: string = 'snow';
  @StorageLink('cushion') cushion: string = 'plain';
  @StorageLink('ornament') ornament: string = 'none';
  @StorageProp('ownedDecor') ownedDecor: string = '[]';
  @State category: string = 'coat';
  @State pickedCoat: string = 'snow';
  @State pickedCushion: string = 'plain';
  @State pickedOrnament: string = 'none';
  @State unlocked: number = 1;
  private pageVisible: boolean = false;
  private initialized: boolean = false;

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    if (!this.initialized) {
      this.pickedCoat = this.coat;
      this.pickedCushion = this.cushion;
      this.pickedOrnament = this.ornament;
      this.initialized = true;
    }
    this.unlocked = this.tails();
    unlockedTails(this.tails()).then((value: number): void => {
      this.unlocked = value;
    }).catch((e: Object): void => {
      hilog.error(0x0000, 'Shop', '读取装扮解锁失败：%{public}s', String(e));
    });
  }

  onPageHide(): void {
    this.pageVisible = false;
  }

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode).catch((e: Object): void => {
        hilog.error(0x0000, 'Shop', '设置状态栏失败：%{public}s', String(e));
      });
    }
  }

  private tails(): number {
    return tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours));
  }

  private items(): DecorItem[] {
    return this.category === 'coat' ? COATS : (this.category === 'cushion' ? CUSHIONS : ORNAMENTS);
  }

  private pickedKey(): string {
    return this.category === 'coat' ? this.pickedCoat :
      (this.category === 'cushion' ? this.pickedCushion : this.pickedOrnament);
  }

  private pickedItem(): DecorItem {
    const items: DecorItem[] = this.items();
    const found: DecorItem | undefined = items.find((item: DecorItem): boolean => item.key === this.pickedKey());
    return found === undefined ? items[0] : found;
  }

  private equipped(item: DecorItem): boolean {
    const key: string = this.category === 'coat' ? this.coat :
      (this.category === 'cushion' ? this.cushion : this.ornament);
    return key === item.key;
  }

  private free(item: DecorItem): boolean {
    return item.key === 'none' || item.cost === 0;
  }

  private owned(item: DecorItem): boolean {
    // 订阅拥有记录，让兑换后其他卡片的标签也立即刷新。
    return this.ownedDecor.length > 0 && Stones.isOwned(this.category, item.key);
  }

  private locked(item: DecorItem): boolean {
    return item.key !== 'none' && this.free(item) && !this.owned(item) &&
      item.unlockTails > Math.max(this.unlocked, this.tails());
  }

  private tag(item: DecorItem): string {
    if (this.equipped(item)) { return '使用中'; }
    if (this.locked(item)) { return `修到${tailName(item.unlockTails)}`; }
    if (this.owned(item) || this.free(item)) { return '已拥有'; }
    return `◇ ${item.cost}`;
  }

  private tagColor(item: DecorItem): Resource {
    if (this.equipped(item)) { return $r('app.color.cinnabar_text'); }
    if (!this.free(item) && !this.owned(item)) { return $r('app.color.stone_text'); }
    return $r('app.color.muted');
  }

  private pick(item: DecorItem): void {
    if (this.category === 'coat') { this.pickedCoat = item.key; }
    else if (this.category === 'cushion') { this.pickedCushion = item.key; }
    else { this.pickedOrnament = item.key; }
  }

  private canApply(): boolean {
    const item: DecorItem = this.pickedItem();
    return !this.equipped(item) && !this.locked(item) &&
      (this.owned(item) || this.free(item) || this.balance >= item.cost);
  }

  private buttonLabel(): string {
    const item: DecorItem = this.pickedItem();
    if (this.equipped(item)) { return '正在使用'; }
    if (this.locked(item)) { return `修到${tailName(item.unlockTails)}后可用`; }
    if (this.owned(item) || this.free(item)) { return '换上'; }
    if (this.balance < item.cost) { return `还差 ${item.cost - this.balance} 颗灵石`; }
    return `用 ${item.cost} 颗灵石兑换`;
  }

  private applyPicked(): void {
    if (!this.canApply()) { return; }
    const item: DecorItem = this.pickedItem();
    const purchase: boolean = !this.owned(item) && !this.free(item);
    if (purchase && (Stones.balance() < item.cost || !Stones.buy(this.category, item.key, item.cost))) {
      return;
    }
    const storageKey: string = this.category === 'coat' ? StateKeys.FOX_COAT :
      (this.category === 'cushion' ? StateKeys.CUSHION : StateKeys.ORNAMENT);
    AppStorage.setOrCreate<string>(storageKey, item.key);
    promptAction.showToast({ message: purchase ? '兑换成功' : '换好了' });
  }

  @Builder
  tab(p: ShopTab) {
    Button(p.label, { type: ButtonType.Normal })
      .layoutWeight(1).height(44).borderRadius(12).fontSize(15)
      .backgroundColor(this.category === p.category ? $r('app.color.ink') : $r('app.color.card_soft'))
      .fontColor(this.category === p.category ? $r('app.color.on_ink') : $r('app.color.muted'))
      .accessibilityText(`${p.label}${this.category === p.category ? '，已选中' : ''}`)
      .onClick((): void => { this.category = p.category; })
  }

  @Builder
  itemCard(item: DecorItem) {
    Column({ space: 3 }) {
      if (this.category === 'coat') {
        AningFox({ foxSize: 58, tails: 5, decorated: true, previewCoat: item.key,
          previewCushion: 'none', previewOrnament: 'none' })
      } else {
        DecorThumb({ kind: this.category, itemKey: item.key, thumbWidth: 58, thumbHeight: 58 })
      }
      Text(item.name).fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.tag(item)).fontSize(11).fontColor(this.tagColor(item)).maxLines(1)
    }.width('100%').height(104).padding({ top: 4, bottom: 4, left: 2, right: 2 })
    .backgroundColor($r('app.color.card')).borderRadius(16)
    .border({ width: this.pickedKey() === item.key ? 2 : 0, color: $r('app.color.ink') })
    .accessibilityGroup(true)
    .accessibilityText(`${item.name}，${this.tag(item)}${this.pickedKey() === item.key ? '，已选中' : ''}`)
    .onClick((): void => { this.pick(item); })
  }

  @Builder
  wideHeader() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Normal }) {
        LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
      }.width(48).height(48).borderRadius(24).backgroundColor($r('app.color.card_soft'))
        .accessibilityText('返回').onClick((): void => { router.back(); })
      Text('书斋商店').fontSize(34).fontWeight(FontWeight.Bold).letterSpacing(4).fontColor($r('app.color.ink'))
      Blank()
      Text(`${this.balance} 颗灵石`).fontSize(17).fontColor($r('app.color.stone_text'))
    }.width('100%')
  }
  @Builder
  wideBody() {
    Column({ space: 28 }) {
      this.wideHeader()
      Row({ space: 28 }) {
        Column({ space: 22 }) {
          Blank()
          AningFox({ foxSize: this.wideFoxSize, tails: this.tails(), decorated: true,
            previewCoat: this.pickedCoat, previewCushion: this.pickedCushion, previewOrnament: this.pickedOrnament })
          Text(this.pickedItem().name).fontSize(28).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
          Text(this.pickedItem().line).fontSize(16).fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
          Blank()
          Button(this.buttonLabel()).width('100%').height(60).fontSize(17)
            .backgroundColor(this.canApply() ? $r('app.color.ink') : $r('app.color.paper'))
            .fontColor(this.canApply() ? $r('app.color.on_ink') : $r('app.color.muted'))
            .enabled(this.canApply()).onClick((): void => { this.applyPicked(); })
          Text('灵石只能靠专注获得，每专注 1 分钟得 1 颗').fontSize(13).fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
        }.width('38%').constraintSize({ maxWidth: 480 }).height('100%').padding(32).backgroundColor($r('app.color.card_soft')).borderRadius(32)
          .onAreaChange((oldArea: Area, newArea: Area): void => {
            this.wideFoxSize = Math.max(120, Math.min(350, parseFloat(String(newArea.width)) - 64));
          })
        Column({ space: 24 }) {
          Row({ space: 4 }) {
            this.tab({ category: 'coat', label: '毛色' })
            this.tab({ category: 'cushion', label: '蒲团' })
            this.tab({ category: 'ornament', label: '摆件' })
          }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(28)
          Grid() {
            ForEach(this.items(), (item: DecorItem): void => {
              GridItem() {
                Column({ space: 12 }) {
                  if (this.category === 'coat') {
                    AningFox({ foxSize: 96, tails: this.tails(), decorated: true, previewCoat: item.key,
                      previewCushion: 'none', previewOrnament: 'none' })
                  } else {
                    DecorThumb({ kind: this.category, itemKey: item.key, thumbWidth: 96, thumbHeight: 96 })
                  }
                  Text(item.name).fontSize(16).fontColor($r('app.color.ink'))
                  Text(this.tag(item)).fontSize(13).fontColor(this.tagColor(item))
                }.width('100%').height(200).padding(12).backgroundColor($r('app.color.card')).borderRadius(24)
                  .border({ width: this.pickedKey() === item.key ? 2 : 0, color: $r('app.color.ink') })
                  .accessibilityText(`${item.name}，${this.tag(item)}`).onClick((): void => { this.pick(item); })
              }
            }, (item: DecorItem): string => `${this.category}:${item.key}`)
          }.columnsTemplate('1fr 1fr 1fr 1fr').columnsGap(16).rowsGap(16).width('100%').layoutWeight(1)
        }.layoutWeight(1).height('100%')
      }.width('100%').layoutWeight(1).alignItems(VerticalAlign.Top)
    }.width('100%').height('100%').padding({ top: 64, left: 56, right: 56, bottom: 56 })
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor($r('app.color.paper'))
  }


  @Builder
  tallBody() {
    Scroll() {
      Column({ space: 24 }) {
        this.wideHeader()
        Row({ space: 28 }) {
          AningFox({ foxSize: 280, tails: this.tails(), decorated: true,
            previewCoat: this.pickedCoat, previewCushion: this.pickedCushion, previewOrnament: this.pickedOrnament })
          Column({ space: 16 }) {
            Text(this.pickedItem().name).fontSize(28).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
            Text(this.pickedItem().line).fontSize(16).fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
            Button(this.buttonLabel()).width('100%').height(60).fontSize(17)
              .backgroundColor(this.canApply() ? $r('app.color.ink') : $r('app.color.paper'))
              .fontColor(this.canApply() ? $r('app.color.on_ink') : $r('app.color.muted'))
              .enabled(this.canApply()).onClick((): void => { this.applyPicked(); })
            Text('灵石只能靠专注获得，每专注 1 分钟得 1 颗').fontSize(13).fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').padding(32).backgroundColor($r('app.color.card_soft')).borderRadius(32)
        Row({ space: 4 }) {
          this.tab({ category: 'coat', label: '毛色' })
          this.tab({ category: 'cushion', label: '蒲团' })
          this.tab({ category: 'ornament', label: '摆件' })
        }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(28)
        Grid() {
          ForEach(this.items(), (item: DecorItem): void => {
            GridItem() {
              Column({ space: 12 }) {
                if (this.category === 'coat') {
                  AningFox({ foxSize: 96, tails: this.tails(), decorated: true, previewCoat: item.key,
                    previewCushion: 'none', previewOrnament: 'none' })
                } else {
                  DecorThumb({ kind: this.category, itemKey: item.key, thumbWidth: 96, thumbHeight: 96 })
                }
                Text(item.name).fontSize(16).fontColor($r('app.color.ink'))
                Text(this.tag(item)).fontSize(13).fontColor(this.tagColor(item))
              }.width('100%').height(200).padding(12).backgroundColor($r('app.color.card')).borderRadius(24)
                .border({ width: this.pickedKey() === item.key ? 2 : 0, color: $r('app.color.ink') })
                .accessibilityText(`${item.name}，${this.tag(item)}`).onClick((): void => { this.pick(item); })
            }
          }, (item: DecorItem): string => `${this.category}:${item.key}`)
        }.columnsTemplate('1fr 1fr 1fr 1fr').columnsGap(16).rowsGap(16).width('100%').height(Math.ceil(this.items().length / 4) * 216 - 16).enableScrollInteraction(false)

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
    Stack({ alignContent: Alignment.Bottom }) {
      Scroll() {
        Row() {
          Column({ space: 18 }) {
            Row({ space: 8 }) {
              Button('‹', { type: ButtonType.Normal }).width(44).height(44).fontSize(30)
                .backgroundColor($r('app.color.paper')).fontColor($r('app.color.ink'))
                .accessibilityText('返回').onClick((): void => { router.back(); })
              Text('书斋商店').fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Blank()
              Row({ space: 6 }) {
                Path().commands('M 7 1 L 13 8 L 7 15 L 1 8 Z').width(14).height(16)
                  .fill($r('app.color.card')).stroke($r('app.color.gold')).strokeWidth(1.5)
                Text(`${this.balance}`).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              }.height(34).alignItems(VerticalAlign.Center).padding({ left: 12, right: 12 }).borderRadius(17)
                .backgroundColor($r('app.color.card')).accessibilityGroup(true)
                .accessibilityText(`${this.balance} 颗灵石`)
            }.width('100%')
            Column({ space: 4 }) {
              Stack({ alignContent: Alignment.Center }) {
                Circle().width(136).height(136).fill($r('app.color.paper'))
                AningFox({ foxSize: 180, tails: this.tails(), decorated: true,
                  previewCoat: this.pickedCoat, previewCushion: this.pickedCushion,
                  previewOrnament: this.pickedOrnament })
              }.width('100%').height(160)
              Text(this.pickedItem().name).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
              Text(this.pickedItem().line).fontSize(13).fontColor($r('app.color.muted'))
            }.width('100%').height(220).padding({ bottom: 12 })
              .backgroundColor($r('app.color.card_soft')).borderRadius(28).clip(true)
            Row({ space: 4 }) {
              this.tab({ category: 'coat', label: '毛色' })
              this.tab({ category: 'cushion', label: '蒲团' })
              this.tab({ category: 'ornament', label: '摆件' })
            }.width('100%').padding(4).backgroundColor($r('app.color.card_soft')).borderRadius(16)
            Grid() {
              ForEach(this.items(), (item: DecorItem): void => {
                GridItem() { this.itemCard(item) }
              }, (item: DecorItem): string => `${this.category}:${item.key}`)
            }.columnsTemplate('1fr 1fr 1fr 1fr').columnsGap(8).rowsGap(8)
              .width('100%').height(Math.ceil(this.items().length / 4) * 112 - 8)
              .enableScrollInteraction(false)
          }.constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).width('100%').padding({ top: 48, left: 20, right: 20, bottom: 112 })
        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(VerticalAlign.Top).justifyContent(FlexAlign.Center)
      }.width('100%').height('100%').scrollBar(BarState.Off)
      Column({ space: 10 }) {
        // 说明放在底栏里，不会被按钮挡住
        Text('灵石只能靠专注获得，每专注 1 分钟得 1 颗').fontSize(12)
          .fontColor($r('app.color.muted')).textAlign(TextAlign.Center).width('100%')
        Button(this.buttonLabel(), { type: ButtonType.Normal })
          .width('100%').height(54).borderRadius(27).fontSize(16).fontWeight(FontWeight.Medium)
          .backgroundColor(this.canApply() ? $r('app.color.ink') : $r('app.color.card_soft'))
          .fontColor(this.canApply() ? $r('app.color.on_ink') : $r('app.color.muted'))
          .enabled(this.canApply()).onClick((): void => { this.applyPicked(); })
      }.width('100%').constraintSize({ maxWidth: CONTENT_MAX_WIDTH }).padding({ top: 10, bottom: 16, left: 20, right: 20 })
        .backgroundColor($r('app.color.paper'))
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    }.width('100%').height('100%')
      .backgroundColor($r('app.color.paper'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
  }
}
