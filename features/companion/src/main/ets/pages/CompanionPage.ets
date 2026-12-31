import { promptAction, router } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import {
  Routes,
  StateKeys,
  applyStatusBar,
  tailThresholds,
  tailsAt
} from '@ns/core';
import {
  COMPANION_POLICY_VERSION,
  DEFAULT_COMPANION_ORIGIN,
  VALID_INTERACTION_MODES,
  VALID_INTERACTION_TYPES,
  VALID_REPORT_REASONS,
  CompanionApiError,
  CompanionAuthResponse,
  CompanionClaimResponse,
  CompanionClient,
  CompanionInteractionCreated,
  CompanionInviteCreated,
  CompanionInvitePreview,
  CompanionMeResponse,
  CompanionPresenceResponse,
  CompanionStoredState,
  CompanionStore,
  CompanionSync,
  WidgetSync,
  canEditCompanionOrigin,
  effectivePartnerState,
  formatUpdatedAgo,
  interactionLabel,
  interactionModeLabel,
  isValidCompanionOrigin,
  isValidInviteCode,
  mapCompanionError,
  partnerStateLabel,
  reportReasonLabel,
  resolveCompanionOrigin,
  sanitizeCompanionCoat,
  sanitizeCompanionTails
} from '@ns/data';
import { AningFox, CONTENT_MAX_WIDTH, LineIcon } from '@ns/uikit';
import { HuaweiAuthHelper, HuaweiAuthResult } from '../HuaweiAuthHelper';

@Entry({ routeName: 'Companion' })
@Component
struct CompanionPage {
  @StorageProp('darkMode') @Watch('updateStatusBar') darkMode: boolean = false;
  @StorageProp(StateKeys.FOX_NAME) foxName: string = '阿凝';
  @StorageProp(StateKeys.FOX_COAT) foxCoat: string = 'snow';
  @StorageProp(StateKeys.PRACTICE_HOURS) practiceHours: number = 0;
  @StorageProp(StateKeys.GOAL_TOTAL_HOURS) goalTotalHours: number = 500;
  @StorageLink('pendingCompanionCode') pendingCompanionCode: string = '';

  @State consented: boolean = false;
  @State loggedIn: boolean = false;
  @State paired: boolean = false;
  @State loading: boolean = false;
  @State statusTip: string = '';
  @State originInput: string = '';
  @State showOriginEditor: boolean = false;

  @State nicknameInput: string = '';
  @State userId: string = '';
  @State entitlementStatus: string = 'none';
  @State sharingEnabled: boolean = true;
  @State interactionMode: string = 'live';

  @State partnerId: string = '';
  @State partnerNickname: string = '';
  @State partnerCoat: string = 'snow';
  @State partnerTails: number = 1;
  @State partnerState: string = 'offline';
  @State partnerElapsed: number = 0;
  @State partnerUpdatedAt: number = 0;

  @State createdInviteId: string = '';
  @State createdInviteCode: string = '';
  @State createdInviteExpiresAt: number = 0;
  @State inviteNote: string = '';
  @State inputCode: string = '';
  @State previewData: CompanionInvitePreview | undefined = undefined;

  @State showGovernance: boolean = false;
  @State showReportSheet: boolean = false;
  @State reportReason: string = 'harassment';
  @State reportNote: string = '';
  @State showDeleteConfirm: boolean = false;

  private pageVisible: boolean = false;
  private pollTimer: number = -1;

  private updateStatusBar(): void {
    if (this.pageVisible) {
      applyStatusBar(getContext(this), this.darkMode);
    }
  }

  private myTails(): number {
    return tailsAt(this.practiceHours, tailThresholds(this.goalTotalHours));
  }

  aboutToAppear(): void {
    this.loadLocalState();
  }

  onPageShow(): void {
    this.pageVisible = true;
    this.updateStatusBar();
    this.consumePendingCode();
    if (this.consented && this.loggedIn) {
      this.refreshRemote().catch((): void => {});
      this.startPolling();
    }
  }

  onPageHide(): void {
    this.pageVisible = false;
    this.stopPolling();
  }

  aboutToDisappear(): void {
    this.stopPolling();
  }

  private startPolling(): void {
    this.stopPolling();
    if (!this.paired) { return; }
    this.pollTimer = setInterval((): void => {
      if (this.pageVisible && this.paired && !this.loading) {
        this.refreshRemote().catch((): void => {});
      }
    }, 30000);
  }

  private stopPolling(): void {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private loadLocalState(): void {
    const state: CompanionStoredState = CompanionStore.load(getContext(this));
    this.consented = state.consentedPolicyVersion === COMPANION_POLICY_VERSION;
    this.loggedIn = state.token.length > 0;
    this.originInput = state.origin;
    this.userId = state.userId;
    this.nicknameInput = state.nickname.length > 0 ? state.nickname : this.foxName;
    this.paired = state.paired;
    this.partnerId = state.partnerId;
    this.partnerNickname = state.partnerNickname;
    this.partnerCoat = sanitizeCompanionCoat(state.partnerCoat);
    this.partnerTails = sanitizeCompanionTails(state.partnerTails);
    this.partnerState = state.partnerState;
    this.partnerElapsed = state.partnerElapsed;
    this.partnerUpdatedAt = state.partnerUpdatedAt;
    this.sharingEnabled = state.sharingEnabled;
    this.interactionMode = state.interactionMode;
    this.entitlementStatus = state.entitlementStatus;
  }

  private consumePendingCode(): void {
    if (this.pendingCompanionCode.length === 6) {
      this.inputCode = this.pendingCompanionCode;
      this.pendingCompanionCode = '';
      if (this.consented && this.loggedIn && !this.paired) {
        this.handlePreviewInvite().catch((): void => {});
      }
    }
  }

  private applyError(e: Object): void {
    if (e instanceof CompanionApiError) {
      this.statusTip = mapCompanionError(e.code);
      promptAction.showToast({ message: this.statusTip });
      return;
    }
    this.statusTip = '操作未完成，请稍后重试';
    promptAction.showToast({ message: this.statusTip });
  }

  private activeClient(): CompanionClient | undefined {
    const state: CompanionStoredState = CompanionStore.load(getContext(this));
    return CompanionSync.createClient(state);
  }

  private async handleAgreeAndSignIn(): Promise<void> {
    if (this.loading) { return; }
    const origin: string = resolveCompanionOrigin(this.originInput, DEFAULT_COMPANION_ORIGIN);
    if (!isValidCompanionOrigin(origin, false)) {
      if (canEditCompanionOrigin(DEFAULT_COMPANION_ORIGIN)) {
        this.showOriginEditor = true;
      }
      this.statusTip = '请先填写有效的 HTTPS 共修服务地址';
      promptAction.showToast({ message: this.statusTip });
      return;
    }
    this.loading = true;
    this.statusTip = '';
    try {
      const ctx: common.Context = getContext(this);
      const auth: HuaweiAuthResult = await HuaweiAuthHelper.requestAuthorizationCode(ctx);
      if (!auth.ok) {
        this.statusTip = auth.errorMessage;
        promptAction.showToast({ message: auth.errorMessage });
        return;
      }
      const nickname: string = this.nicknameInput.trim().length > 0 ? this.nicknameInput.trim() : this.foxName;
      const client: CompanionClient = new CompanionClient(origin, COMPANION_POLICY_VERSION, '');
      const res: CompanionAuthResponse = await client.loginWithHuawei(
        auth.authorizationCode,
        nickname,
        sanitizeCompanionCoat(this.foxCoat),
        sanitizeCompanionTails(this.myTails())
      );
      const state: CompanionStoredState = CompanionStore.load(ctx);
      state.origin = origin;
      state.consentedPolicyVersion = COMPANION_POLICY_VERSION;
      state.token = res.token;
      state.userId = res.user.id;
      state.nickname = res.user.nickname;
      await CompanionStore.save(ctx, state);
      this.loadLocalState();
      await this.refreshRemote();
      this.consumePendingCode();
      this.startPolling();
      promptAction.showToast({ message: '已开启案前同桌' });
    } catch (e) {
      this.applyError(e as Object);
    } finally {
      this.loading = false;
    }
  }

  private async refreshRemote(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined) { return; }
    const ctx: common.Context = getContext(this);
    try {
      const me: CompanionMeResponse = await client.getMe();
      const state: CompanionStoredState = CompanionStore.load(ctx);
      state.userId = me.user.id;
      state.nickname = me.user.nickname;
      state.entitlementStatus = me.entitlement.status;
      if (me.space !== null && me.space.partner !== null) {
        state.paired = true;
        state.partnerId = me.space.partner.id;
        state.partnerNickname = me.space.partner.nickname;
        state.partnerCoat = sanitizeCompanionCoat(me.space.partner.foxCoat);
        state.partnerTails = sanitizeCompanionTails(me.space.partner.foxTails);
        state.sharingEnabled = me.space.sharingEnabled;
        state.interactionMode = me.space.interactionMode;

        const presence: CompanionPresenceResponse = await client.getPresence();
        if (presence.partner !== null) {
          state.partnerState = effectivePartnerState(
            presence.partner.state,
            presence.partner.updatedAt ?? 0,
            presence.serverTime,
            presence.partner.sharingEnabled !== false,
            presence.entitlementStatus ?? state.entitlementStatus
          );
          state.partnerElapsed = presence.partner.elapsedSeconds ?? 0;
          state.partnerUpdatedAt = presence.partner.updatedAt ?? 0;
        }
      } else {
        state.paired = false;
        state.partnerId = '';
        state.partnerNickname = '';
        state.partnerState = 'offline';
        state.partnerElapsed = 0;
        state.partnerUpdatedAt = 0;
      }
      await CompanionStore.save(ctx, state);
      await WidgetSync.push(ctx);
      this.loadLocalState();
      this.statusTip = '';
    } catch (e) {
      this.applyError(e as Object);
    }
  }

  private async handleSyncProfile(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.loading) { return; }
    this.loading = true;
    try {
      await client.updateProfile(
        this.nicknameInput.trim(),
        sanitizeCompanionCoat(this.foxCoat),
        sanitizeCompanionTails(this.myTails())
      );
      await this.refreshRemote();
      promptAction.showToast({ message: '已同步昵称与白狐装扮' });
    } catch (e) {
      this.applyError(e as Object);
    } finally {
      this.loading = false;
    }
  }

  private async handleCreateInvite(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.loading) { return; }
    this.loading = true;
    try {
      const inv: CompanionInviteCreated = await client.createInvite(this.inviteNote.trim());
      this.createdInviteId = inv.inviteId;
      this.createdInviteCode = inv.code;
      this.createdInviteExpiresAt = inv.expiresAt;
      promptAction.showToast({ message: '邀请码已生成，10 分钟内有效' });
    } catch (e) {
      this.applyError(e as Object);
    } finally {
      this.loading = false;
    }
  }

  private async handleRevokeInvite(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.createdInviteId.length === 0 || this.loading) { return; }
    this.loading = true;
    try {
      await client.revokeInvite(this.createdInviteId);
      this.createdInviteId = '';
      this.createdInviteCode = '';
      this.createdInviteExpiresAt = 0;
      promptAction.showToast({ message: '已撤销邀请码' });
    } catch (e) {
      this.applyError(e as Object);
    } finally {
      this.loading = false;
    }
  }

  private copyInviteText(): void {
    if (this.createdInviteCode.length === 0) { return; }
    const text: string = `来「凝神」做我的案前同桌吧！打开 App → 案前同桌输入邀请码 ${this.createdInviteCode}（10 分钟内有效），或点开 ningshen://companion?code=${this.createdInviteCode}`;
    const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    pasteboard.getSystemPasteboard().setData(data).then((): void => {
      promptAction.showToast({ message: '已复制邀请文案' });
    }).catch((): void => {
      promptAction.showToast({ message: '复制失败，请手动记录邀请码' });
    });
  }

  private async handlePreviewInvite(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.loading) { return; }
    if (!isValidInviteCode(this.inputCode)) {
      promptAction.showToast({ message: '请输入 6 位数字邀请码' });
      return;
    }
    this.loading = true;
    try {
      this.previewData = await client.previewInvite(this.inputCode.trim());
    } catch (e) {
      this.previewData = undefined;
      this.applyError(e as Object);
    } finally {
      this.loading = false;
    }
  }

  private async handleClaimInvite(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.loading) { return; }
    this.loading = true;
    try {
      const res: CompanionClaimResponse = await client.claimInvite(this.inputCode.trim());
      this.previewData = undefined;
      this.inputCode = '';
      this.createdInviteCode = '';
      this.createdInviteId = '';
      const ctx: common.Context = getContext(this);
      const state: CompanionStoredState = CompanionStore.load(ctx);
      state.paired = true;
      state.entitlementStatus = res.entitlement.status;
      if (res.space.partner !== null) {
        state.partnerId = res.space.partner.id;
        state.partnerNickname = res.space.partner.nickname;
        state.partnerCoat = sanitizeCompanionCoat(res.space.partner.foxCoat);
        state.partnerTails = sanitizeCompanionTails(res.space.partner.foxTails);
      }
      state.sharingEnabled = res.space.sharingEnabled;
      state.interactionMode = res.space.interactionMode;
      await CompanionStore.save(ctx, state);
      await this.refreshRemote();
      this.startPolling();
      promptAction.showToast({ message: '配对成功，一起静坐吧' });
    } catch (e) {
      this.applyError(e as Object);
    } finally {
      this.loading = false;
    }
  }

  private async handleInteraction(type: string): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.loading) { return; }
    try {
      const res: CompanionInteractionCreated = await client.sendInteraction(type);
      const label: string = interactionLabel(type);
      if (res.suppressed) {
        promptAction.showToast({ message: `已送出「${label}」（对方当前静音）` });
      } else if (res.deferredUntilRoundEnd) {
        promptAction.showToast({ message: `已送出「${label}」（对方轮末可见）` });
      } else {
        promptAction.showToast({ message: `已向同桌${label}` });
      }
    } catch (e) {
      this.applyError(e as Object);
    }
  }

  private async handleToggleSharing(enabled: boolean): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined) { return; }
    try {
      await client.updatePreferences(enabled, undefined);
      await this.refreshRemote();
      promptAction.showToast({ message: enabled ? '已开启状态共享' : '已关闭共享，对端将显示离线' });
    } catch (e) {
      this.applyError(e as Object);
    }
  }

  private async handleSelectMode(mode: string): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined) { return; }
    try {
      await client.updatePreferences(undefined, mode);
      await this.refreshRemote();
      promptAction.showToast({ message: `互动模式已切为：${interactionModeLabel(mode)}` });
    } catch (e) {
      this.applyError(e as Object);
    }
  }

  private async handleLeaveSpace(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined) { return; }
    try {
      await client.leaveSpace();
      this.showGovernance = false;
      this.stopPolling();
      await this.refreshRemote();
      promptAction.showToast({ message: '已退出当前同桌空间' });
    } catch (e) {
      this.applyError(e as Object);
    }
  }

  private async handleBlockPartner(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.partnerId.length === 0) { return; }
    try {
      await client.blockUser(this.partnerId);
      this.showGovernance = false;
      await this.refreshRemote();
      promptAction.showToast({ message: '已拉黑该用户并阻断状态与互动' });
    } catch (e) {
      this.applyError(e as Object);
    }
  }

  private async handleSubmitReport(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    if (client === undefined || this.partnerId.length === 0) { return; }
    try {
      await client.reportAbuse(this.partnerId, this.reportReason, this.reportNote);
      this.showReportSheet = false;
      this.reportNote = '';
      promptAction.showToast({ message: '举报已提交，不会附带任何学习明细' });
    } catch (e) {
      this.applyError(e as Object);
    }
  }

  private async handleDeleteAccount(): Promise<void> {
    const client: CompanionClient | undefined = this.activeClient();
    const ctx: common.Context = getContext(this);
    this.loading = true;
    try {
      if (client !== undefined) {
        await client.deleteAccount();
      }
    } catch (e) {
      this.applyError(e as Object);
      this.loading = false;
      return;
    }
    this.stopPolling();
    await CompanionStore.clearAccount(ctx);
    await WidgetSync.push(ctx);
    this.showDeleteConfirm = false;
    this.showGovernance = false;
    this.loadLocalState();
    this.loading = false;
    promptAction.showToast({ message: '同桌账号与联网数据已清除' });
  }

  @Builder
  header() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Normal }) {
        LineIcon({ d: 'M15 5 L8 12 L15 19', iconSize: 20, color: $r('app.color.ink') })
      }
        .width(48).height(48).borderRadius(24)
        .backgroundColor($r('app.color.card_soft'))
        .accessibilityText('返回')
        .onClick((): void => { router.back(); })
      Text('案前同桌')
        .fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
      Blank()
      if (this.consented && this.loggedIn) {
        Button({ type: ButtonType.Normal }) {
          LineIcon({ d: 'M5 12 H19 M12 5 V19', iconSize: 18, color: $r('app.color.ink') })
        }
          .width(48).height(48).borderRadius(24)
          .backgroundColor($r('app.color.card_soft'))
          .accessibilityText('同桌设置与安全')
          .onClick((): void => { this.showGovernance = !this.showGovernance; })
      }
    }.width('100%')
  }

  @Builder
  consentView() {
    Column({ space: 16 }) {
      Column({ space: 12 }) {
        Text('邀一位熟人，安静并坐')
          .fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.ink'))
        Text('「案前同桌」为可选联网功能。在你明确同意并登录华为账号前，应用不会发起任何联网请求；单人专注、白噪音、报告与装扮始终离线免费。')
          .fontSize(14).lineHeight(22).fontColor($r('app.color.muted'))
        Column({ space: 8 }) {
          Text('· 仅使用华为账号基础登录标识（不申请手机号权限）').fontSize(13).fontColor($r('app.color.ink'))
          Text('· 仅同步昵称、白狐毛色/尾数、在线或专注状态与本轮时长').fontSize(13).fontColor($r('app.color.ink'))
          Text('· 状态心跳超过 2 分钟自动离线，不伪造正在专注').fontSize(13).fontColor($r('app.color.ink'))
          Text('· 摄像头画面、切屏记录、科目与学习明细永不离机').fontSize(13).fontColor($r('app.color.ink'))
          Text('· 随时可关闭共享、退出空间或一键注销全部联网数据').fontSize(13).fontColor($r('app.color.ink'))
        }.width('100%').padding(14).borderRadius(14).backgroundColor($r('app.color.card_soft'))

        if (canEditCompanionOrigin(DEFAULT_COMPANION_ORIGIN)) {
          Row() {
            Text('仅用于内测：服务地址设置')
              .fontSize(12).fontColor($r('app.color.muted'))
          }
            .constraintSize({ minHeight: 48 })
            .alignItems(VerticalAlign.Center)
            .accessibilityText('仅用于内测：服务地址设置')
            .onClick((): void => { this.showOriginEditor = !this.showOriginEditor; })
          if (this.showOriginEditor) {
            TextInput({ placeholder: 'https://companion.example.com', text: this.originInput })
              .height(48).borderRadius(12).backgroundColor($r('app.color.card_soft'))
              .onChange((val: string): void => { this.originInput = val; })
          }
        }

        if (this.statusTip.length > 0) {
          Text(this.statusTip).fontSize(13).fontColor($r('app.color.cinnabar_text'))
        }

        Button(this.loading ? '正在开启…' : '同意并用华为账号开启')
          .width('100%').height(48).borderRadius(24)
          .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
          .enabled(!this.loading)
          .onClick((): void => { this.handleAgreeAndSignIn().catch((): void => {}); })

        Button('暂不使用，继续单人专注')
          .width('100%').height(48).borderRadius(24)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .onClick((): void => { router.back(); })
      }
        .width('100%').padding(20).borderRadius(24).backgroundColor($r('app.color.card'))
        .alignItems(HorizontalAlign.Start)
    }.width('100%')
  }

  @Builder
  unpairedView() {
    Column({ space: 14 }) {
      Column({ space: 12 }) {
        Text('我的同桌名片').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Row({ space: 12 }) {
          AningFox({ tails: this.myTails(), foxSize: 64, breathing: false })
          Column({ space: 8 }) {
            TextInput({ placeholder: '输入展示昵称（1–24 字）', text: this.nicknameInput })
              .height(48).borderRadius(12).backgroundColor($r('app.color.card_soft'))
              .onChange((val: string): void => { this.nicknameInput = val; })
            Button('同步昵称与毛色')
              .height(48).borderRadius(24)
              .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
              .onClick((): void => { this.handleSyncProfile().catch((): void => {}); })
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%')
      }.width('100%').padding(16).borderRadius(20).backgroundColor($r('app.color.card'))
        .alignItems(HorizontalAlign.Start)

      Column({ space: 12 }) {
        Text('邀请一位熟人').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Text('鸿蒙与 iOS 用户可互相配对，一组最多两人。邀请码 10 分钟内有效且仅限单次使用。')
          .fontSize(13).fontColor($r('app.color.muted'))
        TextInput({ placeholder: '可选留言（如：今晚一起背单词）', text: this.inviteNote })
          .height(48).borderRadius(12).backgroundColor($r('app.color.card_soft'))
          .onChange((val: string): void => { this.inviteNote = val; })
        if (this.createdInviteCode.length > 0) {
          Column({ space: 8 }) {
            Text(this.createdInviteCode)
              .fontSize(32).fontWeight(FontWeight.Bold).letterSpacing(6)
              .fontColor($r('app.color.ink'))
            Text('请在 10 分钟内分享给对方').fontSize(12).fontColor($r('app.color.muted'))
            Row({ space: 10 }) {
              Button('复制邀请文案').layoutWeight(1).height(48).borderRadius(24)
                .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
                .onClick((): void => { this.copyInviteText(); })
              Button('撤销').height(48).borderRadius(24)
                .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
                .onClick((): void => { this.handleRevokeInvite().catch((): void => {}); })
            }.width('100%')
          }.width('100%').padding(14).borderRadius(16).backgroundColor($r('app.color.card_soft'))
            .alignItems(HorizontalAlign.Center)
        } else {
          Button('生成 6 位邀请码')
            .width('100%').height(48).borderRadius(24)
            .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
            .onClick((): void => { this.handleCreateInvite().catch((): void => {}); })
        }
      }.width('100%').padding(16).borderRadius(20).backgroundColor($r('app.color.card'))
        .alignItems(HorizontalAlign.Start)

      Column({ space: 12 }) {
        Text('输入搭子的邀请码').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
        Row({ space: 10 }) {
          TextInput({ placeholder: '6 位数字', text: this.inputCode })
            .type(InputType.Number).maxLength(6).layoutWeight(1).height(48)
            .borderRadius(12).backgroundColor($r('app.color.card_soft'))
            .onChange((val: string): void => { this.inputCode = val; })
          Button('预览')
            .height(48).borderRadius(24)
            .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
            .onClick((): void => { this.handlePreviewInvite().catch((): void => {}); })
        }.width('100%')
        if (this.previewData !== undefined) {
          Row({ space: 12 }) {
            AningFox({
              tails: this.previewData.inviterFoxTails,
              previewCoat: this.previewData.inviterFoxCoat,
              decorated: false,
              foxSize: 56,
              breathing: false
            })
            Column({ space: 4 }) {
              Text(this.previewData.inviterNickname).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
              if (this.previewData.note.length > 0) {
                Text(this.previewData.note).fontSize(13).fontColor($r('app.color.muted'))
              }
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Button('确认入座').height(48).borderRadius(24)
              .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
              .onClick((): void => { this.handleClaimInvite().catch((): void => {}); })
          }.width('100%').padding(12).borderRadius(16).backgroundColor($r('app.color.card_soft'))
        }
      }.width('100%').padding(16).borderRadius(20).backgroundColor($r('app.color.card'))
        .alignItems(HorizontalAlign.Start)
    }.width('100%')
  }

  @Builder
  pairedView() {
    Column({ space: 14 }) {
      Column({ space: 14 }) {
        if (this.entitlementStatus === 'dormant') {
          Text('当前共修权益已休眠，单人专注与历史周签仍可正常使用')
            .fontSize(13).fontColor($r('app.color.cinnabar_text'))
            .width('100%').padding(12).borderRadius(12).backgroundColor($r('app.color.card_soft'))
        }
        Row({ space: 12 }) {
          Column({ space: 6 }) {
            AningFox({ tails: this.myTails(), foxSize: 108, breathing: true })
            Text(this.nicknameInput.length > 0 ? this.nicknameInput : this.foxName)
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
            Text(`${this.myTails()} 尾 · 我方`)
              .fontSize(12).fontColor($r('app.color.muted'))
          }.layoutWeight(1)
          Column({ space: 6 }) {
            AningFox({
              tails: this.partnerTails,
              previewCoat: this.partnerCoat,
              decorated: false,
              dim: this.partnerState === 'offline' || this.partnerState === 'dormant',
              foxSize: 108,
              breathing: this.partnerState === 'focusing'
            })
            Text(this.partnerNickname.length > 0 ? this.partnerNickname : '同桌')
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
            Text(partnerStateLabel(this.partnerState, this.partnerElapsed))
              .fontSize(12).fontColor($r('app.color.muted'))
          }.layoutWeight(1)
        }.width('100%')
        Text(formatUpdatedAgo(this.partnerUpdatedAt, Date.now()))
          .fontSize(12).fontColor($r('app.color.muted'))
      }.width('100%').padding(20).borderRadius(24).backgroundColor($r('app.color.card'))

      Column({ space: 10 }) {
        Text('轻声互动（无自由文本）').fontSize(14).fontColor($r('app.color.muted'))
        Row({ space: 8 }) {
          ForEach(VALID_INTERACTION_TYPES.slice(0, 2), (item: string): void => {
            Button(interactionLabel(item))
              .layoutWeight(1).height(48).borderRadius(16)
              .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
              .onClick((): void => { this.handleInteraction(item).catch((): void => {}); })
          }, (item: string): string => item)
        }.width('100%')
        Row({ space: 8 }) {
          ForEach(VALID_INTERACTION_TYPES.slice(2, 4), (item: string): void => {
            Button(interactionLabel(item))
              .layoutWeight(1).height(48).borderRadius(16)
              .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
              .onClick((): void => { this.handleInteraction(item).catch((): void => {}); })
          }, (item: string): string => item)
        }.width('100%')
      }.width('100%').padding(16).borderRadius(20).backgroundColor($r('app.color.card'))
        .alignItems(HorizontalAlign.Start)

      Row({ space: 10 }) {
        Button('双狐共修周签')
          .layoutWeight(1).height(48).borderRadius(24)
          .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
          .onClick((): void => {
            router.pushNamedRoute({ name: Routes.COMPANION_WEEKLY }).catch((): void => {});
          })
        Button('开始专注')
          .layoutWeight(1).height(48).borderRadius(24)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .onClick((): void => {
            router.pushNamedRoute({ name: Routes.FOCUS }).catch((): void => {});
          })
      }.width('100%')
    }.width('100%')
  }

  @Builder
  governancePanel() {
    Column({ space: 12 }) {
      Text('隐私与安全管理').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.ink'))
      if (this.paired) {
        Row() {
          Text('向同桌共享我的专注状态').fontSize(14).fontColor($r('app.color.ink'))
          Blank()
          Toggle({ type: ToggleType.Switch, isOn: this.sharingEnabled })
            .onChange((isOn: boolean): void => {
              this.handleToggleSharing(isOn).catch((): void => {});
            })
        }.width('100%').height(48)

        Text('接收互动方式').fontSize(13).fontColor($r('app.color.muted'))
        Row({ space: 8 }) {
          ForEach(VALID_INTERACTION_MODES, (mode: string): void => {
            Button(interactionModeLabel(mode))
              .layoutWeight(1).height(44).borderRadius(14)
              .backgroundColor(this.interactionMode === mode ? $r('app.color.ink') : $r('app.color.card_soft'))
              .fontColor(this.interactionMode === mode ? $r('app.color.on_ink') : $r('app.color.ink'))
              .onClick((): void => { this.handleSelectMode(mode).catch((): void => {}); })
          }, (mode: string): string => mode)
        }.width('100%')

        Row({ space: 8 }) {
          Button('退出换搭子').layoutWeight(1).height(48).borderRadius(24)
            .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
            .onClick((): void => { this.handleLeaveSpace().catch((): void => {}); })
          Button('拉黑同桌').layoutWeight(1).height(48).borderRadius(24)
            .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.cinnabar_text'))
            .onClick((): void => { this.handleBlockPartner().catch((): void => {}); })
        }.width('100%')

        Button('举报不当行为（不附学习明细）').width('100%').height(48).borderRadius(24)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
          .onClick((): void => { this.showReportSheet = !this.showReportSheet; })

        if (this.showReportSheet) {
          Column({ space: 8 }) {
            ForEach(VALID_REPORT_REASONS, (reason: string): void => {
              Button(reportReasonLabel(reason))
                .width('100%').height(44).borderRadius(12)
                .backgroundColor(this.reportReason === reason ? $r('app.color.ink') : $r('app.color.paper'))
                .fontColor(this.reportReason === reason ? $r('app.color.on_ink') : $r('app.color.ink'))
                .onClick((): void => { this.reportReason = reason; })
            }, (reason: string): string => reason)
            TextInput({ placeholder: '可选补充说明（最多 300 字）', text: this.reportNote })
              .height(48).borderRadius(12).backgroundColor($r('app.color.paper'))
              .onChange((val: string): void => { this.reportNote = val; })
            Button('提交举报').width('100%').height(48).borderRadius(24)
              .backgroundColor($r('app.color.ink')).fontColor($r('app.color.on_ink'))
              .onClick((): void => { this.handleSubmitReport().catch((): void => {}); })
          }.width('100%').padding(12).borderRadius(14).backgroundColor($r('app.color.card_soft'))
        }
      }

      if (!this.showDeleteConfirm) {
        Button('注销同桌账号并清除联网数据')
          .width('100%').height(48).borderRadius(24)
          .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.cinnabar_text'))
          .onClick((): void => { this.showDeleteConfirm = true; })
      } else {
        Column({ space: 8 }) {
          Text('确认注销吗？将立即清除令牌、身份绑定、实时状态与未用邀请。')
            .fontSize(13).fontColor($r('app.color.cinnabar_text'))
          Row({ space: 10 }) {
            Button('取消').layoutWeight(1).height(48).borderRadius(24)
              .backgroundColor($r('app.color.card_soft')).fontColor($r('app.color.ink'))
              .onClick((): void => { this.showDeleteConfirm = false; })
            Button('确认注销').layoutWeight(1).height(48).borderRadius(24)
              .backgroundColor($r('app.color.cinnabar_text')).fontColor($r('app.color.on_ink'))
              .onClick((): void => { this.handleDeleteAccount().catch((): void => {}); })
          }.width('100%')
        }.width('100%').padding(12).borderRadius(14).backgroundColor($r('app.color.card_soft'))
      }
    }.width('100%').padding(16).borderRadius(20).backgroundColor($r('app.color.card'))
      .alignItems(HorizontalAlign.Start)
  }

  build() {
    Scroll() {
      Row() {
        Column({ space: 16 }) {
          this.header()
          if (!this.consented || !this.loggedIn) {
            this.consentView()
          } else {
            if (this.statusTip.length > 0) {
              Text(this.statusTip).fontSize(13).fontColor($r('app.color.cinnabar_text'))
            }
            if (this.paired) {
              this.pairedView()
            } else {
              this.unpairedView()
            }
            if (this.showGovernance) {
              this.governancePanel()
            }
          }
        }
          .constraintSize({ maxWidth: CONTENT_MAX_WIDTH })
          .width('100%')
          .padding({ top: 16, left: 20, right: 20, bottom: 32 })
      }.width('100%').justifyContent(FlexAlign.Center)
    }
      .width('100%').height('100%')
      .backgroundColor($r('app.color.paper'))
      .scrollBar(BarState.Off)
  }
}
