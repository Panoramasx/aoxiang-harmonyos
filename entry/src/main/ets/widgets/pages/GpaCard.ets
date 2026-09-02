let gpaStorage = new LocalStorage();

@Entry(gpaStorage)
@Component
struct GpaCard {
  @LocalStorageProp('value') value: string = '打开翱翔助手同步';
  @LocalStorageProp('updatedText') updatedText: string = '等待首次同步';
  build() {
    FormLink({ action: 'router', abilityName: 'EntryAbility', params: { destination: 'grades' } }) {
      Column({ space: $r('sys.float.padding_level4') }) {
        Text('GPA').fontSize($r('sys.float.Subtitle_L')).fontWeight(FontWeight.Bold)
        Text(this.value).fontSize($r('sys.float.Body_M')).fontColor($r('sys.color.font_secondary')).maxLines(3)
        Text(this.updatedText).fontSize($r('sys.float.Caption_M'))
          .fontColor($r('sys.color.font_secondary')).maxLines(1)
      }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
        .padding($r('sys.float.padding_level8'))
        .width('100%').height('100%').backgroundColor($r('sys.color.comp_background_tertiary'))
        .borderRadius($r('sys.float.corner_radius_level8'))
    }
  }
}
