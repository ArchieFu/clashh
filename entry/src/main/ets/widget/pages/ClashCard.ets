// ClashCard：ArkTS 动态桌面卡片
//
// 已接入「背板透明卡片」开放能力：系统不再画实色背板，壁纸透过卡片显示。
//
// 能力边界（2026-11 查证，别再把力气花在错的方向）：
//   1) transparencyEnabled 只负责「背板让位」+ 下发反色字色，**不提供任何玻璃材质**；
//      官方《ArkTS背板透明卡片》里示例卡片根就是 Color.Transparent。
//   2) 首方卡片（如「小艺服务」）的折射/边缘高光/光扫来自系统应用专属材质：
//      form_config 的 visualEffectType: lightAnimationEffect + HdsVisualComponent，
//      或 immersiveMaterial + hdsMaterial.systemMaterial —— 两者都是
//      (for System Applications Only)，必须系统应用证书，三方卡片用不了。
//   3) BlurStyle 只封装「模糊半径 + 蒙版色 + 蒙版透明度 + 饱和度 + 亮度」，不含高光/折射；
//      而且 backgroundBlurStyle 的 options 在 ArkTS 卡片里「暂不支持使用」。
//      上一版在卡面挂 BACKGROUND_ULTRA_THICK 实测只出一层灰蒙版（把壁纸色相洗掉），
//      壁纸并没有被磨砂 —— 所以这一版把它删了。
//   4) enableBlurBackground 是「模糊背板」，API 23 起仅旗舰机型生效，其余机型静默忽略。
//      配置保留：支持机型上能白拿一层真模糊，不支持也没有副作用。
//
// 现在的做法：根容器透明 + 中性半透明底（保可读）+ 自绘光感层（见 GlassSheen）。
// 文字/图标色一律跟主题资源走：系统反色是按壁纸算的、不随主题变，
// 会和按主题走的蒙层打架（浅色主题下变成浅底浅字），见字段区的注释。
//
// 两个坑：
//   · form_config / 材质相关改动必须「移除卡片再重新添加」才生效，重装 HAP 不刷新旧实例；
//   · 卡片里拿不到任何「背景采样」能力（没有 backdrop 可模糊），也没有折射类公开 API，
//     「翻页材质跟着变」更不可能 —— 这是平台天花板，不是写法问题。
//
// 只提供 2×1 宽条：大字当前配置，小字当前真实节点，右侧火箭连接/断开。
// 内容与火箭为 Stack 兄弟，内容 router 进应用，火箭 call 切 VPN。
//
// 卡片运行在 FRS 渲染进程，不能 import 应用模块；数据全部来自 FormBindingData，
// 动作全部走 postCardAction。

let cardStorage: LocalStorage = new LocalStorage();

@Entry(cardStorage)
@Component
struct ClashCard {
  @LocalStorageProp('formId') formId: string = '';
  @LocalStorageProp('connected') connected: boolean = false;
  /** 状态证据未知（系统查询失败）：显示「状态核对中」，不冒充已连接/已断开。 */
  @LocalStorageProp('checking') checking: boolean = true;
  /** 用户想连但系统 VPN 已被停止：卡片给「已断开 · 点此恢复」而不是静默翻灯。 */
  @LocalStorageProp('dropped') dropped: boolean = false;
  /** 正在自动恢复：短暂显示「恢复中…」。 */
  @LocalStorageProp('reconnecting') reconnecting: boolean = false;
  @LocalStorageProp('busy') busy: boolean = false;
  /** 是否存在当前配置；没有配置时卡片给出「未选择配置」与进入应用的提示。 */
  @LocalStorageProp('hasProfile') hasProfile: boolean = true;
  @LocalStorageProp('profileName') profileName: string = '--';
  @LocalStorageProp('nodeName') nodeName: string = '--';

  /*
   * 关于系统下发的反色字色（HOST_BG_INVERSE_COLOR_KEY → mTextColor）：真机验证过——
   * 它是按**壁纸**算的，不随系统深/浅色主题变；而本卡片的蒙层是按主题走的。
   * 两者一旦不一致（浅色主题 + 系统仍给浅色字）就是浅底浅字，直接不可读。
   * 现在卡片是一块有厚度的半透明板（浅色主题浅底 / 深色主题深底），
   * 所以字色、图标色一律跟着主题资源走，界面与文字永远成对出现。
   */

  /** call 事件：不弹界面，后台拉起 EntryAbility 执行 VPN 切换。 */
  private toggleVpn(): void {
    if (this.busy || !this.hasProfile) {
      return;
    }
    postCardAction(this, {
      action: 'call',
      abilityName: 'EntryAbility',
      params: {
        method: 'toggleVpnFromCard',
        formId: this.formId
      }
    });
  }

  /** router 事件：拉起 EntryAbility 到前台并回到首页。 */
  private openApp(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: { targetPage: 'home' }
    });
  }

  /** 只有拿到「已连接」证据且不在核对中时，才画成连接态。 */
  private connectedVisual(): boolean {
    return this.connected && !this.checking;
  }

  /**
   * 卡片表面：透明底 + 中性半透明蒙层 + 投影。
   *
   * 不挂 backgroundBlurStyle 的原因见文件头第 3 条：
   * 卡片里没有 backdrop 可采样，它只会给一层「降饱和度 + 灰蒙版」，反而把壁纸色相洗掉。
   * 蒙层用中性近黑/近白（不带蓝灰），保留壁纸的暖色；投影负责把卡片从壁纸上「托起来」，
   * 这是首方卡片边缘有体积感的一半原因（另一半是它们的专属材质高光）。
   */
  @Styles
  glassSurface() {
    .backgroundColor($r('app.color.card_glass_bg'))
    .borderRadius(20)
    .border({ width: 1, color: $r('app.color.card_glass_rim') })
    .shadow({ radius: 24, color: $r('app.color.card_glass_shadow'), offsetX: 0, offsetY: 10 })
  }

  /**
   * 自绘光感层：三方卡片拿不到系统材质的折射/边缘高光，只能用纯视觉手段近似。
   *
   * 只用一道 135° 斜向光（左上最亮 → 右下透明，四段插值收得平滑）：
   * 上一版在顶边又叠了一条 1vp 高光线，真机上是「边框一道 + 高光一道」= 两条平行亮线，
   * 观感像双层卡片，已删除。玻璃上沿的亮边现在只由边框 + 这道渐变共同形成。
   *
   * 这层是纯装饰，压在内容下面（先于内容声明），并显式 hitTestBehavior(None)，
   * 不参与命中测试，不会和「整卡进应用 / 火箭 / 测速」抢点击。
   * 代价：它是静态的，翻页/拖动不会跟着壁纸变 —— 系统材质那层刷新感是平台专属。
   */
  @Builder
  GlassSheen() {
    Row()
      .width('100%')
      .height('100%')
      .borderRadius(20)
      .clip(true)
      .linearGradient({
        angle: 135,
        colors: [
          [$r('app.color.card_sheen_start'), 0.0],
          [$r('app.color.card_sheen_mid'), 0.34],
          [$r('app.color.card_sheen_end'), 0.62],
          [$r('app.color.card_sheen_end'), 1.0]
        ]
      })
      .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack() {
      this.WideCardLayout()
      this.StateHeartbeat()
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 隐形状态对账时钟。
   *
   * 进程被系统硬杀时，onDestroy / netLost / 长时任务取消都收不到，卡片会一直停在
   * 上次推送的「已连接」。ArkTS 卡片不支持 setInterval，但 TextClock.onDateChange
   * 从 API 11 起在卡片里可用、分钟级回调、由系统（FRS）驱动、不占定时刷新配额，
   * 是 App 进程全死之后唯一还能主动触发 onFormEvent 的通道。
   *
   * 只在卡片自认为「已连接」时对账：断开/恢复中状态本身已经是正确或可操作状态，
   * 不需要轮询。每 3 分钟发一次 message，由 onFormEvent 重查系统 VPN 网卡。
   * 尺寸必须 >0 且 opacity=0，否则被判定为不可见、onDateChange 不会回调；
   * hitTestBehavior(None) 保证不抢点击。
   */
  @Builder
  StateHeartbeat() {
    TextClock()
      .width(2)
      .height(2)
      .fontSize(1)
      .opacity(0)
      .hitTestBehavior(HitTestMode.None)
      .onDateChange((value: number): void => {
        // 核对中不需要对账：下一次真实刷新会给出确定态。
        if (!this.connected || this.checking) {
          return;
        }
        const minutes: number = Math.floor(value / 60);
        if (minutes % 3 !== 0) {
          return;
        }
        postCardAction(this, {
          action: 'message',
          params: { method: 'verifyVpn' }
        });
      })
  }

  /** 1*2：光感层 / 整卡内容 / 右侧火箭互为兄弟，互不包裹，点击各自命中。 */
  @Builder
  WideCardLayout() {
    Stack({ alignContent: Alignment.End }) {
      this.GlassSheen()
      this.WideContent()
      this.RocketMark(34, 14, 0)
    }
    .width('100%')
    .height('100%')
    .glassSurface()
  }

  /** 唯一的状态载体，也是唯一能切换 VPN 的热区；只占自身尺寸，不铺满卡片。 */
  @Builder
  RocketMark(size: number, rightMargin: number, topMargin: number) {
    Stack() {
      Row()
        .width(size).height(size).borderRadius(size / 2)
        .backgroundColor(this.connectedVisual() ? $r('app.color.brand') : $r('app.color.card_rocket_off_bg'))
      Image($r('app.media.ic_rocket'))
        .width(size * 0.6)
        .height(size * 0.6)
        .fillColor(this.connectedVisual() ? $r('sys.color.comp_background_primary') : $r('sys.color.font_secondary'))
    }
    .width(size)
    .height(size)
    .margin({ right: rightMargin, top: topMargin })
    .onClick(() => {
      // 没有配置时点火箭改为进入应用选配置，避免后台切换 VPN 静默失败。
      if (this.hasProfile) {
        this.toggleVpn();
      } else {
        this.openApp();
      }
    })
  }

  /**
   * 小字状态行，优先级：恢复中 > 手动切换中 > 状态核对中 > 已断开待恢复 > 节点名。
   * busy 必须压过 dropped：从「已断开」点火箭重连时应该显示「切换中…」。
   * checking 表示证据未知：显示「状态核对中」，不能装成已连接或已断开。
   * 「恢复中」与「已断开」都给出可操作的文案，避免出现「状态莫名变了」却没有解释。
   */
  @Builder
  NodeLine(size: number) {
    if (this.reconnecting) {
      Text($r('app.string.card_reconnecting'))
        .fontSize(size)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    } else if (this.busy) {
      Text($r('app.string.card_busy'))
        .fontSize(size)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    } else if (this.checking) {
      Text($r('app.string.home_checking'))
        .fontSize(size)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    } else if (!this.hasProfile) {
      Text($r('app.string.card_no_profile_hint'))
        .fontSize(size - 1)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    } else if (this.dropped) {
      // 1*2 卡片横向空间紧，比节点名小 1fp，避免「已断开 · 点此…」被截断。
      Text($r('app.string.card_dropped_hint'))
        .fontSize(size - 1)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    } else if (this.nodeName.length === 0 || this.nodeName === '--') {
      Text($r('app.string.card_no_nodes'))
        .fontSize(size - 1)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    } else {
      Text(this.nodeName)
        .fontSize(size)
        .fontColor($r('sys.color.font_secondary'))
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
  }

  /** 1*2 内容：整块可点进应用；右侧留白给火箭。 */
  @Builder
  WideContent() {
    Row() {
      Column({ space: 3 }) {
        Text(this.hasProfile ? this.profileName : $r('app.string.card_no_profile'))
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('sys.color.font_primary'))
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        this.NodeLine(11)
      }
      .layoutWeight(1)
      .height('100%')
      .padding({ right: 42 })
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.openApp()
    })
  }

}
