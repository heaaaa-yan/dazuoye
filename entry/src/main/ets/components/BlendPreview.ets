/** Live recipe composition, using ml / cup capacity for every visible layer. */
@Component
export struct BlendPreview {
  @Prop water: number = 120;
  @Prop milk: number = 140;
  @Prop strength: number = 3;
  @Prop cupSize: number = 350;
  @Prop foam: number = 0;
  @Prop temperature: number = 92;

  private foamVolume(): number { return this.foam === 2 ? 30 : this.foam === 1 ? 15 : 0; }
  private total(): number { return this.water + this.milk + this.foamVolume(); }
  private overflowing(): boolean { return this.total() > this.cupSize; }
  private glassWidth(): number { return this.cupSize <= 200 ? 75 : this.cupSize >= 500 ? 95 : 85; }
  private glassHeight(): number { return this.cupSize <= 200 ? 96 : this.cupSize >= 500 ? 130 : 114; }
  private layerHeight(volume: number): number {
    return Math.max(0, volume) / Math.max(1, this.cupSize) * (this.glassHeight() - 8);
  }
  private cupLabel(): string { return this.cupSize <= 200 ? '小杯' : this.cupSize >= 500 ? '大杯' : '中杯'; }
  private foamLabel(): string { return this.foam === 2 ? '厚奶沫' : this.foam === 1 ? '薄奶沫' : '不加奶沫'; }
  private coffeeColor(): string {
    const milkRatio = this.milk / Math.max(1, this.water + this.milk);
    if (this.strength >= 4) return milkRatio > 0.5 ? '#98704D' : '#67402B';
    if (this.strength <= 2) return milkRatio > 0.5 ? '#C6A47D' : '#AB7A4F';
    return milkRatio > 0.5 ? '#B38A61' : '#8C5E3B';
  }
  private tasteTitle(): string {
    const ratio = this.milk / Math.max(1, this.water + this.milk);
    if (ratio >= 0.5) return '柔和奶香';
    if (this.strength >= 4) return '浓醇馥郁';
    if (this.strength <= 2 && ratio < 0.25) return '清爽轻盈';
    return '均衡顺口';
  }
  private tasteDetail(): string {
    const coffeeRatio = Math.round(this.water / Math.max(1, this.water + this.milk) * 100);
    if (this.milk === 0) return `纯咖啡 · 浓度 ${this.strength}/5`;
    return `咖啡 ${coffeeRatio}% · 牛奶 ${100 - coffeeRatio}%`;
  }
  private warning(): string {
    if (this.overflowing()) return `超出杯量 ${this.total() - this.cupSize}ml，换大杯或减少原料`;
    if (this.foam > 0 && this.milk < 30) return '打奶沫至少需要 30ml 牛奶';
    return `还留有 ${this.cupSize - this.total()}ml 空间，${this.foam > 0 ? '奶沫也已计入杯量' : '每一口比例都看得见'}`;
  }

  @Builder
  legend(layer: number) {
    Row({ space: 5 }) {
      Circle().width(6).height(6).fill(layer === 0 ? this.coffeeColor() : layer === 1 ? '#DFC59D' : '#F5E9D0')
      Text(layer === 0 ? `咖啡 ${this.water}ml` : layer === 1 ? `牛奶 ${this.milk}ml` : `奶沫 ${this.foamVolume()}ml`)
        .fontSize(10).fontColor('#987F64')
    }
  }

  @Builder
  glass() {
    Stack({ alignContent: Alignment.Bottom }) {
      Ellipse().width(112).height(13).fill('#1A9D7B53').position({ x: 6, y: 142 })
      Circle().width(40).height(40).fill('#99FFFDF5').border({ width: 2, color: '#D8C8AF' })
        .position({ x: 79, y: 82 })
      Circle().width(27).height(27).fill('#F1E8D8').position({ x: 86, y: 89 })
      Stack({ alignContent: Alignment.Bottom }) {
        Column({ space: 0 }) {
          if (this.foam > 0) {
            Stack({ alignContent: Alignment.Center }) {
              Rect().width('100%').height('100%').fill('#FFF9E9')
              Row({ space: 8 }) {
                Circle().width(4).height(4).fill('#E7D3B0')
                Circle().width(3).height(3).fill('#E7D3B0')
                Circle().width(5).height(5).fill('#E7D3B0')
              }
            }.width('100%').height(this.layerHeight(this.foamVolume()))
          }
          Rect().width('100%').height(this.layerHeight(this.milk)).fill('#EED8B4')
          Rect().width('100%').height(this.layerHeight(this.water)).fill(this.coffeeColor())
        }.width('100%').padding({ left: 4, right: 4, bottom: 4 })
          .animation({ duration: 300, curve: Curve.EaseInOut })
        Rect().width(3).height(this.glassHeight() - 23).radius(2).fill('#6EFFFFFF')
          .translate({ x: -this.glassWidth() / 2 + 12, y: -11 })
        Column({ space: 14 }) {
          Rect().width(10).height(1).fill('#809A8060')
          Rect().width(7).height(1).fill('#809A8060')
          Rect().width(10).height(1).fill('#809A8060')
        }.translate({ x: this.glassWidth() / 2 - 9, y: -17 })
      }.width(this.glassWidth()).height(this.glassHeight()).backgroundColor('#5CFFFDF7')
        .border({ width: 2, color: this.overflowing() ? '#C77F59' : '#D8C8AF' })
        .borderRadius({ topLeft: 5, topRight: 5, bottomLeft: 17, bottomRight: 17 }).clip(true)
        .position({ x: 13, y: 145 - this.glassHeight() })
      Ellipse().width(this.glassWidth()).height(9).fill('#44FFFDF7')
        .stroke(this.overflowing() ? '#C77F59' : '#D3BFA3').strokeWidth(1.4)
        .position({ x: 13, y: 140 - this.glassHeight() })
      Row({ space: 4 }) {
        Text('∿').fontSize(26).fontColor('#BCA17E')
        Text('∿').fontSize(22).fontColor('#CBB597')
      }.position({ x: 34, y: 115 - this.glassHeight() })
      Text(this.cupLabel()).fontSize(9).fontColor('#9A8060').position({ x: 44, y: 151 })
    }.width(128).height(166)
      .accessibilityText(`${this.cupSize}毫升杯，预计${this.total()}毫升，咖啡${this.water}毫升，牛奶${this.milk}毫升，奶沫${this.foamVolume()}毫升`)
  }

  build() {
    Column({ space: 0 }) {
      Row() {
        Text('这一杯的样子').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#63492F')
        Blank()
        Text('LIVE BLEND').fontSize(9).letterSpacing(1.5).fontColor('#B09675')
      }.width('100%')
      Row({ space: 5 }) {
        this.glass()
        Column({ space: 9 }) {
          Text(this.tasteTitle()).fontSize(19).fontWeight(FontWeight.Bold).fontColor('#7B5738')
          Text(this.tasteDetail()).fontSize(10).fontColor('#A58A69')
          Row({ space: 3 }) {
            Text(`${this.total()}`).fontSize(27).fontWeight(FontWeight.Bold)
              .fontColor(this.overflowing() ? '#BD744C' : '#765235')
            Text(`/ ${this.cupSize}ml`).fontSize(12).fontColor('#A48B6B').margin({ top: 9 })
          }
          Text(`${this.temperature}°C · ${this.foamLabel()}`).fontSize(10).fontColor('#A48B6B')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.width('100%').margin({ top: 4 })
      Row({ space: 13 }) {
        this.legend(0)
        this.legend(1)
        this.legend(2)
      }.width('100%')
      Text(this.warning()).fontSize(10).fontColor(this.overflowing() || (this.foam > 0 && this.milk < 30) ? '#BE7750' : '#AB9273')
        .lineHeight(16).width('100%').margin({ top: 11 })
    }.width('100%').padding({ left: 17, right: 17, top: 16, bottom: 14 })
      .backgroundColor('#F1E8D8').borderRadius(21)
  }
}
