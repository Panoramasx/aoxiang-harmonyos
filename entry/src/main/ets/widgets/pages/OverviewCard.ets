@Entry
@Component
struct OverviewCard {
  @LocalStorageProp('value') value: string = '打开翱翔助手同步';
  build() {
    FormLink({ action: 'router', abilityName: 'EntryAbility', params: { destination: 'home' } }) {
      Column({ space: 10 }) {
        Text('翱翔助手').fontSize(20).fontWeight(FontWeight.Bold)
        Text('课程 · GPA · 电费').fontSize(15).fontColor('#0A59F7')
        Text(this.value).fontSize(13).fontColor('#59616E')
      }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center).padding(20)
        .width('100%').height('100%').backgroundColor('#F5F7FF').borderRadius(20)
    }
  }
}
