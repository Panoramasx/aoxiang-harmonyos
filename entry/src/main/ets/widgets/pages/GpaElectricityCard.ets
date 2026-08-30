@Entry
@Component
struct GpaElectricityCard {
  @LocalStorageProp('value') value: string = '打开翱翔助手同步';
  build() {
    FormLink({ action: 'router', abilityName: 'EntryAbility', params: { destination: 'home' } }) {
      Row({ space: 16 }) {
        Column({ space: 6 }) { Text('GPA').fontSize(18).fontWeight(FontWeight.Bold); Text(this.value).fontSize(12) }
        Divider().vertical(true).height('60%')
        Column({ space: 6 }) { Text('电费').fontSize(18).fontWeight(FontWeight.Bold); Text(this.value).fontSize(12) }
      }.justifyContent(FlexAlign.Center).padding(18).width('100%').height('100%')
        .backgroundColor('#F5F7FF').borderRadius(20)
    }
  }
}
