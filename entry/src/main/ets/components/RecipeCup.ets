@Component
export struct RecipeCup {
  @Prop milk: number = 120;
  @Prop water: number = 120;
  @Prop strength: number = 3;
  @Prop foam: number = 0;
  @Prop cupSize: number = 350;
  @Prop cupScale: number = 1;
  @Prop selected: boolean = false;

  private glassWidth(): number { return this.cupSize <= 200 ? 33 : this.cupSize >= 500 ? 43 : 38; }
  private glassHeight(): number { return this.cupSize <= 200 ? 32 : this.cupSize >= 500 ? 43 : 38; }
  private foamVolume(): number { return this.foam === 2 ? 30 : this.foam === 1 ? 15 : 0; }
  private layerHeight(volume: number): number {
    return Math.max(0, volume) / Math.max(1, this.cupSize) * (this.glassHeight() - 5);
  }
  private coffeeColor(): string {
    if (this.strength >= 4) return '#71472E';
    if (this.strength <= 2) return '#B68B60';
    return '#956340';
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Circle().width(66).height(66).fill(this.selected ? '#DCC7AC' : '#EEE6D9')
      Circle().width(21).height(21).fill('#B3FFF9ED').translate({ x: this.glassWidth() / 2, y: 5 })
      Circle().width(13).height(13).fill(this.selected ? '#DCC7AC' : '#EEE6D9')
        .translate({ x: this.glassWidth() / 2, y: 5 })
      Stack({ alignContent: Alignment.Bottom }) {
        Column({ space: 0 }) {
          if (this.foamVolume() > 0) {
            Rect().width('100%').height(this.layerHeight(this.foamVolume())).fill('#FFF9E9')
          }
          Rect().width('100%').height(this.layerHeight(this.milk)).fill('#EFD8B3')
          Rect().width('100%').height(this.layerHeight(this.water)).fill(this.coffeeColor())
        }.width('100%').padding({ left: 3, right: 3, bottom: 3 })
        Rect().width(2).height(this.glassHeight() - 12).fill('#6EFFFFFF')
          .translate({ x: -this.glassWidth() / 2 + 7, y: -5 })
      }.width(this.glassWidth()).height(this.glassHeight()).backgroundColor('#55FFFDF7')
        .border({ width: 1.5, color: '#F9F1DF' })
        .borderRadius({ topLeft: 3, topRight: 3, bottomLeft: 10, bottomRight: 10 }).clip(true)
        .translate({ y: 5 })
      Ellipse().width(this.glassWidth()).height(5).fill('#88FFF9E9')
        .translate({ y: 5 - this.glassHeight() / 2 })
      Text('∿').fontSize(21).fontColor('#AD967C').translate({ y: -26 })
    }.width(80).height(80).scale({ x: this.cupScale, y: this.cupScale })
      .accessibilityText(`${this.cupSize}毫升杯，咖啡${this.water}毫升，奶${this.milk}毫升，${this.foam === 2 ? '厚奶沫' : this.foam === 1 ? '薄奶沫' : '无奶沫'}`)
  }
}

