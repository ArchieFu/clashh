import { I18n } from 'proxy_core';
import { showClashDialog } from '../common/ClashPopup';
import { ExitCheckState } from '../service/ExitIp';

@Component
export struct IpCheck {
  @Prop mode: string = 'rule';
  @Prop result: ExitCheckState = new ExitCheckState();
  check: (backup: boolean) => void = () => {};

  private showDetails(): void {
    const info = this.result.info;
    if (!info) return;
    const mode = this.mode === 'global' ? 'proxy_mode_global' :
      this.mode === 'direct' ? 'proxy_mode_direct' : 'proxy_mode_rule';
    const lines = [
      I18n.t('ip_location', info.location || I18n.t('ip_unknown_place')),
      'IPv4  ' + info.ip,
      I18n.t('ip_operator', info.isp || '—'),
      'ASN  ' + (info.asn || '—'),
      I18n.t('ip_mode', I18n.t(mode)),
      I18n.t('ip_time', this.result.checked),
      I18n.t('ip_source', this.result.backup ? 'checkip.amazonaws.com' : 'ipwho.is'),
      '', I18n.t('ip_scope')
    ];
    showClashDialog(this.getUIContext(), {
      title: $r('app.string.ip_details'), message: lines.join('\n'),
      buttons: [{ text: $r('app.string.common_close'), color: $r('app.color.brand_text') }]
    }).catch(() => {});
  }

  build() {
    Row({ space: 8 }) {
      if (this.result.info) {
        Text(this.result.info.flag).fontSize(34).accessibilityLevel('no')
      }
      Column({ space: 3 }) {
        if (this.result.info) {
          Row({ space: 5 }) {
            Text(this.result.info.place || $r('app.string.ip_unknown_place'))
              .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1)
            SymbolGlyph($r('sys.symbol.info_circle')).fontSize(15)
              .fontColor([$r('sys.color.font_secondary')])
          }.constraintSize({ maxWidth: '100%', minHeight: 24 })
          .accessibilityGroup(true).accessibilityText(this.result.info.place + ' ' + I18n.t('ip_details'))
          .onClick(() => this.showDetails())
          Row({ space: 5 }) {
            Text(this.result.info.ip).fontSize(12).fontColor($r('sys.color.font_secondary'))
              .copyOption(CopyOptions.LocalDevice).maxLines(1)
            if (this.result.info.isp) {
              Text('·  ' + this.result.info.isp).fontSize(12).fontColor($r('sys.color.font_secondary'))
                .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }.width('100%')
        } else if (this.result.failed) {
          Text($r('app.string.ip_error')).fontSize(12).fontColor($r('app.color.error'))
          Text(this.result.backup ? $r('app.string.ip_try_main') : $r('app.string.ip_try_backup'))
            .fontSize(12).fontColor($r('app.color.brand_text')).padding({ top: 6, bottom: 6 })
            .onClick(() => { this.check(!this.result.backup); })
        } else {
          Text(this.result.backup ? $r('app.string.ip_backup_scope') : $r('app.string.ip_info'))
            .fontSize(12).fontColor($r('sys.color.font_secondary'))
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (this.result.busy) {
        LoadingProgress().width(36).height(36).color($r('app.color.brand_text'))
          .accessibilityText($r('app.string.ip_wait'))
      } else if (this.result.info || this.result.failed) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(20)
            .fontColor([$r('app.color.brand_text')])
        }.width(38).height(38).backgroundColor('#16477EFF')
        .accessibilityText($r('app.string.ip_again'))
        .onClick(() => this.check(this.result.backup))
      } else {
        Button($r('app.string.ip_check')).fontSize(13).height(34)
          .fontColor($r('app.color.brand_text')).backgroundColor($r('app.color.button_container_background'))
          .onClick(() => this.check(false))
      }
    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .borderRadius(16).backgroundColor($r('sys.color.comp_background_primary'))
  }
}
