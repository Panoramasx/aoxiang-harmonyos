let gpaElectricityStorage = new LocalStorage();

@Entry(gpaElectricityStorage)
@Component
struct GpaElectricityCard {
  @LocalStorageProp('value') value: string = '打开翱翔助手同步';
  @LocalStorageProp('gpa') gpa: string = '--';
  @LocalStorageProp('electricity') electricity: string = '--';
  @LocalStorageProp('updatedText') updatedText: string = '等待首次同步';
  build() {
    FormLink({ action: 'router', abilityName: 'EntryAbility', params: { destination: 'home' } }) {
      Column({ space: $r('sys.float.padding_level4') }) {
        Row({ space: $r('sys.float.padding_level8') }) {
        Column({ space: $r('sys.float.padding_level3') }) {
          Text('GPA').fontSize($r('sys.float.Subtitle_L')).fontWeight(FontWeight.Bold)
          Text(this.gpa).fontSize($r('sys.float.Title_M'))
        }
        Divider().vertical(true).height('60%')
        Column({ space: $r('sys.float.padding_level3') }) {
          Text('电费').fontSize($r('sys.float.Subtitle_L')).fontWeight(FontWeight.Bold)
          Text(this.electricity).fontSize($r('sys.float.Body_L'))
        }
        }.justifyContent(FlexAlign.Center).width('100%')
        Text(this.updatedText).fontSize($r('sys.float.Caption_M'))
          .fontColor($r('sys.color.font_secondary'))
      }.justifyContent(FlexAlign.Center).padding($r('sys.float.padding_level8')).width('100%').height('100%')
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .borderRadius($r('sys.float.corner_radius_level8'))
    }
  }
}
