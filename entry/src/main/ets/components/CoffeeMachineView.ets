@Component
export struct CoffeeMachineView {
  @Prop phase: string = 'idle';
  @Prop temperature: number = 25;
  @Prop target: number = 92;
  @Prop water: number = 850;
  @Prop extracted: number = 0;
  @Prop targetWater: number = 120;
  @Prop milkAdded: number = 0;
  @Prop foamLevel: number = 0;
  @Prop foamProgress: number = 0;
  @Prop cupSize: number = 350;
  @Prop pulse: boolean = false;

  private cupWidth(): number { return this.cupSize <= 200 ? 55 : this.cupSize >= 500 ? 69 : 63; }
  private cupHeight(): number { return this.cupSize <= 200 ? 38 : this.cupSize >= 500 ? 49 : 43; }
  private foamVolume(): number {
    const capacity = this.foamLevel === 2 ? 30 : this.foamLevel === 1 ? 15 : 0;
    return capacity * Math.max(0, Math.min(100, this.foamProgress)) / 100;
  }
  private layerHeight(volume: number): number {
    return Math.max(0, volume) / Math.max(1, this.cupSize) * (this.cupHeight() - 7);
  }
  private surfaceY(): number {
    return 196 - this.layerHeight(this.extracted + this.milkAdded + this.foamVolume());
  }

  private pouring(): boolean {
    return this.phase === 'extracting' || this.phase === 'milk';
  }

  @Builder
  steam(x: number, delay: number) {
    Text('∿').fontSize(31).fontColor('#E7CBA9')
      .opacity(this.phase === 'heating' || this.phase === 'frothing' || this.phase === 'done' ? (this.pulse ? 0.7 : 0.25) : 0)
      .translate({ x: x, y: this.pulse ? -delay : 0 })
      .animation({ duration: 700, curve: Curve.EaseInOut })
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Ellipse().width(255).height(22).fill('#211C19').position({ x: 20, y: 214 })
      // Water reservoir is driven by the real simulated resource level.
      Stack({ alignContent: Alignment.Bottom }) {
        Rect().width(34).height(133).fill('#12FFFFFF').radius(9)
        Rect().width(26).height(Math.max(3, Math.min(110, this.water / 1200 * 110)))
          .fill(this.water < 80 ? '#D98C63' : '#90B8AF').radius(5)
          .animation({ duration: 450 })
        Column({ space: 18 }) {
          ForEach([0, 1, 2, 3], () => {
            Rect().width(13).height(1).fill('#50FFFFFF')
          })
        }.margin({ bottom: 20 })
      }.width(34).height(133).position({ x: 23, y: 57 })
      // The hopper, body, display, portafilter and cup are native ArkUI shapes.
      Stack() {
        Rect().width(66).height(29).radius(12)
          .fill('#AB8D70')
        Row({ space: 5 }) {
          ForEach([0, 1, 2, 3, 4], (item: number) => {
            Ellipse().width(8).height(12).fill(item % 2 === 0 ? '#4A3428' : '#76513B').rotate({ angle: 28 })
          })
        }
      }.width(66).height(29).position({ x: 106, y: 4 })
      Rect().width(77).height(7).fill('#D9C7AE').radius(4).position({ x: 101, y: 2 })
      Rect().width(170).height(165).radius(18)
        .fill('#DECFB9').position({ x: 57, y: 32 })
      Rect().width(153).height(67).radius(12)
        .fill('#F1E5D3').position({ x: 65, y: 40 })
      Column({ space: 2 }) {
        Text('JUST RIGHT').fontSize(8).fontWeight(FontWeight.Bold).letterSpacing(2).fontColor('#A9C3B7')
        Text(`${Math.round(this.temperature)}°`).fontSize(25).fontWeight(FontWeight.Medium).fontColor('#DFE9DC')
      }.width(74).height(47).backgroundColor('#34403B').borderRadius(9).position({ x: 82, y: 50 })
      Circle().width(30).height(30).fill('#C5B59C').position({ x: 174, y: 58 })
      Circle().width(22).height(22).fill('#F9F1E4').position({ x: 178, y: 62 })
      Rect().width(2).height(9).fill('#786450').position({ x: 188, y: 65 })
      Circle().width(5).height(5).fill(this.phase === 'paused' ? '#D9784E' : '#91AB8A')
        .position({ x: 188, y: 94 })
      Rect().width(112).height(86).radius(6)
        .fill('#39332D').position({ x: 86, y: 111 })
      Rect().width(41).height(12).fill('#9F9D8F').radius(3).position({ x: 122, y: 112 })
      Rect().width(49).height(7).fill('#E3D9C7').radius(4).position({ x: 151, y: 114 })
      Rect().width(12).height(8).fill('#BCB9A8').position({ x: 136, y: 123 })
      // Steam wand and agitation respond to the real frothing phase.
      Rect().width(4).height(38).radius(2).fill('#B8B5A6').position({ x: 176, y: 122 })
      Rect().width(15).height(4).radius(2).fill('#D6D0BE').rotate({ angle: -30 }).position({ x: 164, y: 157 })
      Rect().width(this.phase === 'milk' ? 4 : 3).height(this.pouring() ? 32 : 0)
        .fill(this.phase === 'milk' ? '#F2E2C7' : '#AE7448')
        .opacity(this.pulse ? 0.9 : 0.65).position({ x: 140, y: 131 })
      Circle().width(29).height(29).fill('#F7EDDA').position({ x: 143 + this.cupWidth() / 2 - 11, y: 164 })
      Circle().width(18).height(18).fill('#39332D').position({ x: 149 + this.cupWidth() / 2 - 11, y: 169 })
      Stack({ alignContent: Alignment.Bottom }) {
        Column({ space: 0 }) {
          Rect().width('100%').height(this.layerHeight(this.foamVolume())).fill('#FFF7E3')
          Rect().width('100%').height(this.layerHeight(this.milkAdded)).fill('#EED6AF')
          Rect().width('100%').height(this.layerHeight(this.extracted)).fill('#B97C4A')
        }.width('100%').padding({ left: 4, right: 4, bottom: 4 }).animation({ duration: 450 })
        Rect().width(2).height(this.cupHeight() - 14).fill('#70FFFFFF')
          .translate({ x: -this.cupWidth() / 2 + 9, y: -7 })
        Text('刚好').fontSize(9).fontColor('#846B50').margin({ bottom: 10 })
      }.width(this.cupWidth()).height(this.cupHeight()).backgroundColor('#80E9DECA')
        .border({ width: 1.5, color: '#F7E9CF' })
        .borderRadius({ topLeft: 3, topRight: 3, bottomLeft: 15, bottomRight: 15 })
        .clip(true).position({ x: 143 - this.cupWidth() / 2, y: 200 - this.cupHeight() })
      Ellipse().width(this.cupWidth()).height(7).fill('#40FFF4E0').stroke('#EDDCC1').strokeWidth(1)
        .position({ x: 143 - this.cupWidth() / 2, y: 196 - this.cupHeight() })
      if (this.foamVolume() > 0) {
        Ellipse().width(this.cupWidth() - 10).height(4).fill('#FFF4DC')
          .position({ x: 148 - this.cupWidth() / 2, y: this.surfaceY() - 2 })
      }
      if (this.phase === 'frothing') {
        Ellipse().width(this.pulse ? 41 : 29).height(this.pulse ? 7 : 4).fill('#00FFFFFF')
          .stroke('#D9B98A').strokeWidth(1.3).opacity(this.pulse ? 0.45 : 0.9)
          .position({ x: this.pulse ? 122 : 128, y: this.surfaceY() - 3 })
          .animation({ duration: 480, curve: Curve.EaseInOut })
        Row({ space: 6 }) {
          Circle().width(4).height(4).fill('#FFF7E6')
          Circle().width(6).height(6).fill('#FFF7E6')
          Circle().width(3).height(3).fill('#FFF7E6')
        }.opacity(this.pulse ? 0.95 : 0.35).translate({ y: this.pulse ? -8 : 0 })
          .position({ x: 128, y: this.surfaceY() - 7 }).animation({ duration: 480, curve: Curve.EaseInOut })
        Text('奶沫搅打中').fontSize(9).fontColor('#DCC39E').position({ x: 118, y: 224 })
      }
      Row({ space: 5 }) {
        this.steam(0, 7)
        this.steam(0, 13)
      }.position({ x: 119, y: 124 })
      Rect().width(188).height(13).radius(5).fill('#B8A58A').position({ x: 48, y: 200 })
      Row({ space: 4 }) {
        ForEach([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], () => {
          Rect().width(8).height(2).fill('#766754').radius(1)
        })
      }.position({ x: 72, y: 204 })
      Text('01').fontSize(49).fontWeight(FontWeight.Lighter).fontColor('#08FFFFFF').position({ x: 239, y: 168 })
    }.width(290).height(238)
  }
}

