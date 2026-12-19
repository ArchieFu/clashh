
/** A plain selected value and disclosure arrow; the material belongs to the native menu. */
@Component
export struct AppearanceChoice {
  @Prop label: string = '';
  @Prop choices: string[] = [];
  @Prop selectedIndex: number = 0;
  menuMaterial: SystemUiMaterial | undefined = undefined;
  onSelect: (index: number) => void = (_index: number) => {};

  @Builder
  private ChoicesMenu() {
    Menu() {
      ForEach(this.choices, (choice: string, index: number) => {
        MenuItem({ content: choice })
          .selected(index === this.selectedIndex)
          .selectIcon(true)
          .onClick(() => this.onSelect(index))
      }, (choice: string) => choice)
    }
  }

  build() {
    Row({ space: 12 }) {
      Text(this.label).fontSize(16).fontColor($r('sys.color.font_primary')).layoutWeight(1)
      Row({ space: 6 }) {
        Text(this.choices[this.selectedIndex] ?? this.choices[0] ?? '')
          .fontSize(14).maxLines(1).fontColor($r('app.color.brand_text'))
        SymbolGlyph($r('sys.symbol.arrowtriangle_down_fill'))
          .fontSize(9).fontColor([$r('app.color.brand_text')])
      }
      .height(44)
      .padding({ left: 8, right: 8 })
      .bindMenu(this.ChoicesMenu, { placement: Placement.Bottom, systemMaterial: this.menuMaterial })
      .focusable(true)
      .accessibilityGroup(true)
      .accessibilityText(this.label + ': ' + (this.choices[this.selectedIndex] ?? this.choices[0] ?? ''))
    }
    .width('100%').constraintSize({ minHeight: 54 }).padding({ left: 16, right: 8 })
  }
}
