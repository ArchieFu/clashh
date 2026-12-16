import { showClashToast, showClashDialog } from '../common/ClashPopup';
// ConfigurationPage：配置页
// 功能：订阅列表、扫码/链接/文件导入、新建、启用/更新/删除

import { immersiveDestinationTitle, immersiveRootTitle, observeDestinationVisibility, ROOT_TITLE_HEIGHT } from '../common/ImmersiveDestinationTitle';
import { ClashClient, I18n, Profile, ProfileType } from 'proxy_core';
import { SymbolGlyphModifier } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { picker } from '@kit.CoreFileKit';
import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { ProfileRepository, ProfileStoreData } from '../service/ProfileRepository';
import { VpnControlService, VpnStopResult } from '../service/VpnControlService';
import { inspectSubscriptionUrl, isHttpSubscription, normalizeProfileInput, shouldRestoreCurrentProfile } from '../service/ProfileInput';
import { isShareLinkPayload, ShareLinkConvertError } from '../service/ShareLinkParser';
import { ensureCoreProfile } from '../service/CoreSession';
import { EdgeToEdgeScroll, ScrollInsets } from '../common/EdgeToEdgeScroll';
import { isWidePhoneBreakpoint } from '../common/breakpoint/BreakPointSystem2D';


@Component
export struct ConfigurationPage {
  private configurationTitle: NavigationTitleOptions = immersiveRootTitle();
  private readonly fileImportIcon: SymbolGlyphModifier =
    new SymbolGlyphModifier($r('sys.symbol.doc_text_badge_arrow_up'));
  private readonly qrImportIcon: SymbolGlyphModifier = new SymbolGlyphModifier($r('sys.symbol.qrcode'));
  private readonly saveIcon: SymbolGlyphModifier = new SymbolGlyphModifier($r('sys.symbol.checkmark'));
  private destinationTitle: NavigationTitleOptions = immersiveDestinationTitle();
  @StorageLink('currentWidthBreakpoint') widthBp: number = 1;
  @Prop @Watch('onActiveChanged') active: boolean = false;
  @State private scrollInsets: ScrollInsets = { top: 0, bottom: 0 };
  private readonly edgeToEdge = new EdgeToEdgeScroll((insets: ScrollInsets): void => { this.scrollInsets = insets; });
  @Prop dockClearance: number = 0;
  private client: ClashClient = ClashClient.getInstance();
  private pathStack: NavPathStack = new NavPathStack();
  private onDestinationVisibilityChanged: (visible: boolean) => void = () => {};
  @State profiles: Profile[] = [];
  @State currentUid: string = '';
  @State urlInput: string = '';
  @State loading: boolean = false;
  @State editingUid: string = '';
  @State editingName: string = '';
  @State editingUrl: string = '';
  @State editingDesc: string = '';
  @State savingMetadata: boolean = false;
  @State loadError: string = '';
  private repository: ProfileRepository | null = null;

  aboutToAppear(): void {
    observeDestinationVisibility(this.pathStack, this.onDestinationVisibilityChanged);
    this.refresh();
  }

  onActiveChanged(): void {
    if (this.active) {
      this.refresh();
    }
  }

  async refresh(): Promise<void> {
    try {
      const repository = this.getRepository();
      const data: ProfileStoreData = await repository.list();
      this.profiles = data.profiles;
      this.currentUid = data.current;
      this.loadError = '';
      // 索引损坏后从备份/配置文件恢复时提示一次，避免用户以为配置被清空。
      const warning = repository.takeIndexWarning();
      if (warning.length > 0) {
        this.toast(warning);
      }
    } catch (e) {
      // 只记录错误类型，不记录订阅地址等私密端点。
      console.error('[ConfigurationPage] 读取配置失败: ' + (e as Error).message);
      this.loadError = (e as Error).message;
    }
  }

  // 当前选中的订阅置顶，其余保持原有顺序。配置页只负责“切换订阅”，
  // 节点切换归首页/代理页（ProxyViewModel.ChangeProxy），两者分工明确、互不交叉。
  sortedProfiles(): Profile[] {
    const current = this.profiles.find((p: Profile) => p.uid === this.currentUid);
    const rest = this.profiles.filter((p: Profile) => p.uid !== this.currentUid);
    return current !== undefined ? [current, ...rest] : rest;
  }

  /** 解析扫描结果：兼容订阅地址与 ss/vmess/vless/trojan/hysteria/tuic 分享链接 */
  parseScanResult(rawValue: string): string {
    return normalizeProfileInput(rawValue);
  }

  /** 扫码导入（调用 @kit.ScanKit） */
  async scanQR(): Promise<void> {
    try {
      if (!canIUse('SystemCapability.Multimedia.Scan.Core')) {
        this.toast(I18n.t('config_scan_unsupported'));
        return;
      }
      const options: scanBarcode.ScanOptions = {
        scanTypes: [scanCore.ScanType.QR_CODE],
        enableMultiMode: true,
        enableAlbum: true
      };
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const permissionResult = await abilityAccessCtrl.createAtManager()
        .requestPermissionsFromUser(ctx, ['ohos.permission.CAMERA']);
      if (permissionResult.authResults[0] !== 0) {
        this.toast(I18n.t('config_camera_required'));
        return;
      }
      if (canIUse('SystemCapability.Multimedia.Scan.ScanBarcode')) {
        const result = await scanBarcode.startScanForResult(ctx, options);
        const url = this.parseScanResult(result.originalValue);
        if (url) {
          this.urlInput = url;
          this.toast(I18n.t('config_scan_recognized'));
        } else {
          this.toast(I18n.t('config_scan_invalid'));
        }
      } else {
        this.toast(I18n.t('config_scan_unsupported'));
      }
    } catch (e) {
      const err = e as BusinessError;
      this.toast(I18n.t('config_scan_failed', err.message));
    }
  }

  /** 从链接导入：HTTPS 走订阅下载，节点分享链接在本地转成 Clash 配置 */
  async importFromUrl(): Promise<void> {
    const value = normalizeProfileInput(this.urlInput);
    if (!value) {
      this.toast(I18n.t('config_enter_link'));
      return;
    }
    const subscription = isHttpSubscription(value);
    if (!subscription && !isShareLinkPayload(value)) {
      this.toast(I18n.t('config_unrecognized_link'));
      return;
    }
    let allowInsecureHttp = false;
    if (subscription) {
      const urlInfo = inspectSubscriptionUrl(value);
      if (!urlInfo.valid) {
        if (!urlInfo.secure && urlInfo.host.length > 0) {
          // http 只在用户明确确认风险后才放行，不做静默降级。
          const riskConfirmed = await this.confirm(I18n.t('config_http_risk_import'));
          if (!riskConfirmed) {
            this.toast(I18n.t('config_import_cancelled'));
            return;
          }
          allowInsecureHttp = true;
        } else {
          this.toast(urlInfo.reason);
          return;
        }
      }
    }
    this.loading = true;
    try {
      const repository = this.getRepository();
      const profile = subscription
        ? await repository.importFromUrl(value, allowInsecureHttp)
        : await repository.importFromShareLinks(value);
      await this.activateProfile(profile.uid, I18n.t('config_import_enabled', profile.name));
      this.urlInput = '';
    } catch (e) {
      this.showImportFailure(e as Error);
    } finally {
      this.loading = false;
      await this.refresh();
    }
  }

  async importFromFile(): Promise<void> {
    try {
      const documentPicker = new picker.DocumentViewPicker();
      const result = await documentPicker.select({ maxSelectNumber: 1 });
      if (result.length > 0) {
        const profile = await this.getRepository().importFromFile(result[0]);
        await this.activateProfile(profile.uid, I18n.t('config_import_enabled', profile.name));
        await this.refresh();
      }
    } catch (e) {
      this.showImportFailure(e as Error);
    }
  }

  async useProfile(uid: string): Promise<void> {
    await this.activateProfile(uid, I18n.t('config_enabled'));
  }

  /**
   * 启用/切换配置：必须等内核 Load 成功后才把 current 持久化。
   * 失败时把索引 current 复原为原配置并尽力让内核重新加载原配置；
   * 新导入的配置本体已经保存，不会因为启用失败而丢失。
   */
  private async activateProfile(uid: string, successMessage: string): Promise<void> {
    const repository = this.getRepository();
    const previousUid = this.currentUid;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      this.client = await ensureCoreProfile(context, uid, true);
      await repository.setCurrent(uid);
      this.currentUid = uid;
      this.toast(successMessage);
    } catch (e) {
      const message = (e as Error).message;
      console.error('[ConfigurationPage] 配置加载失败: ' + message);
      const hadPrevious = shouldRestoreCurrentProfile(previousUid, uid);
      if (hadPrevious) {
        // 先复原索引 current，再尽力恢复内核里正在使用的旧配置。
        try {
          await repository.setCurrent(previousUid);
        } catch (restoreIndexError) {
          console.warn('[ConfigurationPage] 复原当前配置指针失败: ' + (restoreIndexError as Error).message);
        }
        this.currentUid = previousUid;
        try {
          this.client = await ensureCoreProfile(context, previousUid, true);
        } catch (restoreError) {
          console.warn('[ConfigurationPage] 恢复原配置失败: ' + (restoreError as Error).message);
        }
      }
      this.showActivationFailure(message, hadPrevious);
      await this.refresh();
    }
  }

  /** 分享链接批量导入失败时，逐条列出每一行的失败原因（对话框可滚动，不丢弃明细）。 */
  private describeImportFailure(error: Error): string {
    if (error instanceof ShareLinkConvertError && error.errors.length > 0) {
      const lines: string[] = [];
      for (let i = 0; i < error.errors.length; i++) {
        const item = error.errors[i];
        const scheme = item.scheme.length > 0 ? item.scheme : I18n.t('config_unknown_scheme');
        const prefix = item.line > 0 ? I18n.t('config_line_prefix', item.line, scheme) : '';
        lines.push(prefix + item.reason);
      }
      return I18n.t('config_import_share_errors', error.errors.length) + lines.join('\n');
    }
    return error.message.length > 0 ? error.message : I18n.t('config_unknown_error');
  }

  /** 导入失败用对话框展示完整原因（含逐条分享链接错误），toast 放不下多行文本。 */
  private showImportFailure(error: Error): void {
    const message = this.describeImportFailure(error);
    console.error('[ConfigurationPage] 导入失败: ' + message);
    try {
      showClashDialog(this.getUIContext(), {
        title: I18n.t('config_import_failed_title'),
        message: message,
        buttons: [{ text: I18n.t('config_got_it'), color: '#E84026' }]
      }).catch(() => {});
    } catch (dialogError) {
      this.toast(I18n.t('config_import_failed_toast', message));
    }
  }

  private showActivationFailure(message: string, hadPrevious: boolean): void {
    const hint = hadPrevious ? I18n.t('config_activation_kept_previous') : I18n.t('config_activation_saved');
    try {
      showClashDialog(this.getUIContext(), {
        title: I18n.t('config_activation_failed_title'),
        message: message + '\n' + hint,
        buttons: [{ text: I18n.t('config_got_it'), color: '#E84026' }]
      }).catch(() => {});
    } catch (dialogError) {
      this.toast(I18n.t('config_activation_failed_toast', message));
    }
  }

  async updateProfile(profile: Profile): Promise<void> {
    let allowInsecureHttp = false;
    const profileUrl = profile.url;
    if (profile.type === ProfileType.Remote && profileUrl !== undefined) {
      const urlInfo = inspectSubscriptionUrl(profileUrl);
      if (!urlInfo.valid) {
        if (!urlInfo.secure && urlInfo.host.length > 0) {
          const riskConfirmed = await this.confirm(I18n.t('config_http_risk_update'));
          if (!riskConfirmed) {
            this.toast(I18n.t('config_update_cancelled'));
            return;
          }
          allowInsecureHttp = true;
        } else {
          this.toast(urlInfo.reason);
          return;
        }
      }
    }
    try {
      await this.getRepository().update(profile, allowInsecureHttp);
    } catch (e) {
      console.error('[ConfigurationPage] 更新订阅失败:', (e as Error).message);
      this.toast(I18n.t('config_update_failed', (e as Error).message));
      return;
    }
    // 文件已经更新成功，重新加载失败不应被误报成“更新失败”，否则用户可能重复下载覆盖。
    let reloadError = '';
    if (profile.uid === this.currentUid) {
      try {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        this.client = await ensureCoreProfile(context, profile.uid, true);
      } catch (e) {
        reloadError = (e as Error).message;
      }
    }
    await this.refresh();
    this.toast(reloadError.length > 0 ? I18n.t('config_updated_reload_failed', reloadError) : I18n.t('config_updated'));
  }

  async deleteProfile(profile: Profile): Promise<void> {
    const confirmed = await this.confirm(I18n.t('config_delete_confirm', profile.name));
    if (!confirmed) return;
    try {
      if (profile.uid === this.currentUid) {
        // 删除当前配置前必须先停止 VPN，否则内核会继续使用已删除的 YAML。
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        let result: VpnStopResult;
        try {
          result = await VpnControlService.stop(context);
        } catch (error) {
          this.toast(I18n.t('config_stop_vpn_failed', (error as Error).message));
          return;
        }
        result.warnings.forEach((warning: string) => this.toast(warning));
        if (!result.confirmed) {
          this.toast(I18n.t('config_vpn_not_confirmed'));
          return;
        }
      }
      await this.getRepository().delete(profile);
      await this.refresh();
      this.toast(I18n.t('config_deleted'));
    } catch (error) {
      this.toast(I18n.t('config_delete_failed', (error as Error).message));
    }
  }

  openProfile(profile: Profile): void {
    // 列表项的 p 是渲染时捕获的旧对象，改名后可能仍是旧值；
    // 一律以 this.profiles 里的最新数据为准，避免详情页回填旧名称。
    const latest = this.profiles.find((item: Profile) => item.uid === profile.uid) ?? profile;
    this.editingUid = latest.uid;
    this.editingName = latest.name;
    this.editingUrl = latest.url ?? '';
    this.editingDesc = latest.desc ?? '';
    this.pathStack.pushPathByName('profile-detail', null);
  }

  editingProfile(): Profile | undefined {
    return this.profiles.find((profile: Profile) => profile.uid === this.editingUid);
  }

  async saveProfileMetadata(): Promise<void> {
    if (this.savingMetadata) return;
    let allowInsecureHttp = false;
    const editing = this.editingProfile();
    if (editing !== undefined && editing.type === ProfileType.Remote) {
      const urlInfo = inspectSubscriptionUrl(this.editingUrl);
      if (!urlInfo.valid) {
        if (!urlInfo.secure && urlInfo.host.length > 0) {
          const riskConfirmed = await this.confirm(I18n.t('config_http_risk_import'));
          if (!riskConfirmed) {
            this.toast(I18n.t('config_edit_cancelled'));
            return;
          }
          allowInsecureHttp = true;
        } else {
          this.toast(urlInfo.reason);
          return;
        }
      }
    }
    this.savingMetadata = true;
    try {
      await this.getRepository().updateMetadata(
        this.editingUid, this.editingName, this.editingUrl, this.editingDesc, allowInsecureHttp);
      await this.refresh();
      this.toast(I18n.t('config_metadata_saved'));
      this.pathStack.pop();
    } catch (error) {
      this.toast(I18n.t('config_save_failed', (error as Error).message));
    } finally {
      this.savingMetadata = false;
    }
  }

  confirm(message: string): Promise<boolean> {
    return new Promise((resolve) => {
      try {
        showClashDialog(this.getUIContext(), {
          title: message,
          buttons: [
            { text: I18n.t('common_cancel'), color: '#666666' },
            { text: I18n.t('common_confirm'), color: '#E84026' }
          ]
        }).then((res) => resolve(res.index === 1))
          .catch(() => resolve(false));
      } catch (error) {
        resolve(false);
      }
    });
  }

  private getRepository(): ProfileRepository {
    if (!this.repository) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.repository = new ProfileRepository(context);
    }
    return this.repository;
  }

  private toast(message: string): void {
    try {
      showClashToast(this.getUIContext(), message);
    } catch (error) {
      console.warn('[ConfigurationPage] 显示提示失败: ' + (error as Error).message);
    }
  }

  profileDesc(profile: Profile): string {
    const desc: string = profile.desc ?? '';
    const legacy = desc.match(/^分享链接导入 · (\d+) 个节点$/);
    if (legacy !== null && legacy.length > 1) {
      return I18n.t('share_import_desc', Number(legacy[1]));
    }
    return desc || this.profileTypeText(profile) + ' · ' + this.updatedText(profile);
  }

  profileTypeText(profile: Profile): string {
    return profile.type === ProfileType.Remote ? I18n.t('config_type_remote') : I18n.t('config_type_local');
  }

  updatedText(profile: Profile): string {
    if (!profile.updated) return I18n.t('common_unknown');
    const date = new Date(profile.updated);
    const month = String(date.getMonth() + 1).padStart(2, '0');
    const day = String(date.getDate()).padStart(2, '0');
    const hour = String(date.getHours()).padStart(2, '0');
    const minute = String(date.getMinutes()).padStart(2, '0');
    return `${date.getFullYear()}-${month}-${day} ${hour}:${minute}`;
  }

  build() {
    Navigation(this.pathStack) {
      this.ProfileRoot()
    }
    .mode(NavigationMode.Stack)
    .title($r('app.string.tab_config'), this.configurationTitle)
    .titleMode(NavigationTitleMode.Mini)
    .hideBackButton(true)
    .hideToolBar(true)
    .menus([
      { value: I18n.t('config_import_file'), symbolIcon: this.fileImportIcon, action: () => { this.importFromFile(); } },
      { value: I18n.t('config_scan_qr'), symbolIcon: this.qrImportIcon, action: () => { this.scanQR(); } }
    ])
    .navDestination(this.ProfileDestination)
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.background'))
  }

  @Builder
  private ProfileRoot() {
    Stack({ alignContent: Alignment.Top }) {
      List({ space: 10 }) {
        ListItem() {
          Column({ space: 0 }) {
            Row({ space: 8 }) {
              TextInput({ placeholder: $r('app.string.config_link_placeholder'), text: this.urlInput })
                .layoutWeight(1).height(44).fontSize(14)
                .type(InputType.Normal)
                .accessibilityText($r('app.string.config_link_placeholder'))
                .onChange((v: string) => { this.urlInput = v; })
              Button($r('app.string.config_import'))
                .height(44).fontSize(14).type(ButtonType.Capsule)
                .enabled(!this.loading)
                .onClick(() => this.importFromUrl())
            }
            .padding({ top: 8, bottom: 4 })
            .width('100%').constraintSize({ maxWidth: 720 })
          }
          .width('100%').alignItems(HorizontalAlign.Center)
          .padding({ top: this.scrollInsets.top + ROOT_TITLE_HEIGHT })
        }
        if (this.loadError.length > 0 && this.profiles.length === 0) {
          ListItem() {
          Column({ space: 12 }) {
            Text($r('app.string.config_load_failed_title')).fontSize(14).fontColor($r('app.color.error'))
            Text(this.loadError).fontSize(12).fontColor($r('app.color.text_tertiary'))
            Button($r('app.string.config_retry'))
              .height(36).fontSize(13).type(ButtonType.Capsule)
              .onClick(() => this.refresh())
          }.width('100%').constraintSize({ minHeight: 160 }).justifyContent(FlexAlign.Center)
          }
        } else if (this.profiles.length === 0) {
          ListItem() {
          Column() {
            Text($r('app.string.config_empty')).fontSize(13).fontColor($r('app.color.text_tertiary'))
          }.width('100%').constraintSize({ minHeight: 160 }).justifyContent(FlexAlign.Center)
          }
        } else {
          ForEach(this.sortedProfiles(), (p: Profile) => {
            ListItem() {
              this.ProfileCard(p)
            }.width('100%').constraintSize({ maxWidth: 720 })
          // key 必须带上会被修改的字段：只写 uid 时，改名后 key 不变，
          // ForEach 会复用旧节点，列表和详情页都会停留在旧名称。
          }, (p: Profile) => `${p.uid}:${p.name}:${p.desc ?? ''}:${p.url ?? ''}:${p.updated}`)
        }
      }
      .width(LayoutPolicy.matchParent).height(LayoutPolicy.matchParent)
      .padding({ left: isWidePhoneBreakpoint(this.widthBp) ? 16 : 12,
        right: isWidePhoneBreakpoint(this.widthBp) ? 16 : 12 })
      .alignListItem(ListItemAlign.Center)
      // 原生列表底部偏移不会像假尾项那样再带入一份 List space: 10。
      .contentEndOffset(this.dockClearance + this.scrollInsets.bottom)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .clipContent(ContentClipMode.BOUNDARY)
      .scrollBar(BarState.Off)
      .onAreaChange((_: Area, area: Area) => { this.edgeToEdge.measureScroll(area); })
    }
    .width('100%').height('100%').backgroundColor($r('app.color.background'))
    .onAreaChange((_: Area, area: Area) => { this.edgeToEdge.measureSafe(area); })
  }

  @Builder
  private ProfileDestination(name: string) {
    if (name === 'profile-detail') {
      NavDestination() {
        Scroll() {
          Column({ space: 12 }) {
            Column({ space: 8 }) {
              Text($r('app.string.config_detail_name'))
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              TextInput({ placeholder: $r('app.string.config_name_placeholder'), text: this.editingName })
                .height(42)
                .fontSize(14)
                .onChange((value: string) => { this.editingName = value; })
            }
            .padding(14)
            .width('100%')
            .backgroundColor($r('app.color.container_background'))
            .borderRadius(14)

            if (this.editingProfile()?.type === ProfileType.Remote) {
              Column({ space: 8 }) {
                Text($r('app.string.config_subscription_url'))
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .width('100%')
                TextInput({ placeholder: 'https://…', text: this.editingUrl })
                  .height(42)
                  .fontSize(13)
                  .type(InputType.Normal)
                  .onChange((value: string) => { this.editingUrl = value; })
                Text($r('app.string.config_url_hint'))
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
                  .width('100%')
              }
              .padding(14)
              .width('100%')
              .backgroundColor($r('app.color.container_background'))
              .borderRadius(14)
            }

            Column({ space: 8 }) {
              Text($r('app.string.config_note'))
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              TextArea({ placeholder: $r('app.string.config_optional'), text: this.editingDesc })
                .height(88)
                .fontSize(13)
                .onChange((value: string) => { this.editingDesc = value; })
            }
            .padding(14)
            .width('100%')
            .backgroundColor($r('app.color.container_background'))
            .borderRadius(14)

            Column() {
              this.DetailRow($r('app.string.config_detail_type'), this.editingProfile() ? this.profileTypeText(this.editingProfile() as Profile) : '--')
              this.DetailRow($r('app.string.config_detail_file'), this.editingProfile()?.file ?? '--')
              this.DetailRow($r('app.string.config_detail_updated'), this.editingProfile() ? this.updatedText(this.editingProfile() as Profile) : '--')
            }
            .width('100%')
            .backgroundColor($r('app.color.container_background'))
            .borderRadius(14)
            .clip(true)

          }
          .padding({ left: 12, right: 12, top: 12, bottom: 24 })
          .width('100%')
          .constraintSize({ maxWidth: 720 })
        }
        .width('100%')
        .height('100%')
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
      }
      .title($r('app.string.config_detail_title'), this.destinationTitle)
      .menus([{
        value: this.savingMetadata ? I18n.t('config_saving') : I18n.t('common_save'),
        symbolIcon: this.saveIcon,
        isEnabled: !this.savingMetadata,
        action: () => { this.saveProfileMetadata(); }
      }])
      .hideBackButton(false)
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.background'))
    }
  }

  @Builder
  private DetailRow(label: ResourceStr, value: string) {
    Row({ space: 12 }) {
      Text(label).fontSize(14).fontColor($r('app.color.text_primary')).layoutWeight(1)
      Text(value)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .height(48)
    .padding({ left: 14, right: 14 })
    .width('100%')
  }

  @Builder
  ProfileCard(p: Profile) {
    Row({ space: 10 }) {
      Row({ space: 10 }) {
        SymbolGlyph(p.type === ProfileType.Remote ? $r('sys.symbol.link') : $r('sys.symbol.doc_text'))
          .fontSize(21)
          .fontColor([$r('app.color.brand')])
        Column({ space: 3 }) {
          Row({ space: 6 }) {
            Text(p.name).fontSize(14).fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (p.uid === this.currentUid) {
              Text($r('app.string.config_current')).fontSize(10).fontColor(Color.White).padding({ left: 6, right: 6, top: 2, bottom: 2 }).backgroundColor($r('app.color.brand')).borderRadius(8)
            }
          }
          Text(this.profileDesc(p))
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }
      .layoutWeight(1)
      .onClick(() => this.openProfile(p))
      Button($r('app.string.config_update')).height(26).fontSize(11).type(ButtonType.Capsule)
        .backgroundColor($r('app.color.button_container_background'))
        .fontColor($r('app.color.text_primary'))
        .enabled(p.type === ProfileType.Remote)
        .onClick(() => this.updateProfile(p))
      if (p.uid !== this.currentUid) {
        Button($r('app.string.config_enable')).height(26).fontSize(11).type(ButtonType.Capsule).onClick(() => this.useProfile(p.uid))
      }
      Button($r('app.string.config_delete')).height(26).fontSize(11).type(ButtonType.Capsule)
        .backgroundColor($r('app.color.button_container_background'))
        .fontColor($r('app.color.error'))
        .onClick(() => this.deleteProfile(p))
    }.padding(12).width('100%').backgroundColor($r('app.color.container_background')).borderRadius(14)
  }
}
