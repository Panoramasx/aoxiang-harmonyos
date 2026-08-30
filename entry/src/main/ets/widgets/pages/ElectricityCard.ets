@Entry
@Component
struct ElectricityCard {
  @LocalStorageProp('value') value: string = '打开翱翔助手同步';
  build() {
    FormLink({ action: 'router', abilityName: 'EntryAbility', params: { destination: 'home' } }) {
      Column({ space: 8 }) {
        Text('电费余额').fontSize(18).fontWeight(FontWeight.Bold)
        Text(this.value).fontSize(14).fontColor('#59616E').maxLines(3)
      }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center).padding(18)
        .width('100%').height('100%').backgroundColor('#FFF8ED').borderRadius(20)
    }
  }
}
