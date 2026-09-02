let courseStorage = new LocalStorage();

@Entry(courseStorage)
@Component
struct CourseCard {
  @LocalStorageProp('value') value: string = '打开翱翔助手同步';
  @LocalStorageProp('tomorrowTitle') tomorrowTitle: string = '明日暂无课程';
  @LocalStorageProp('tomorrowDetail') tomorrowDetail: string = '轻触打开课表';
  @LocalStorageProp('updatedText') updatedText: string = '等待首次同步';
  @LocalStorageProp('formDimension') formDimension: number = 0;
  build() {
    FormLink({ action: 'router', abilityName: 'EntryAbility', params: { destination: 'schedule' } }) {
      Column({ space: $r('sys.float.padding_level4') }) {
        Text('今日课程').fontSize($r('sys.float.Subtitle_L')).fontWeight(FontWeight.Bold)
        Text(this.value).fontSize($r('sys.float.Body_M')).fontColor($r('sys.color.font_secondary')).maxLines(3)
        if (this.formDimension >= 2) {
          Text(this.tomorrowTitle).fontSize($r('sys.float.Body_S'))
            .fontColor($r('sys.color.font_primary')).maxLines(2)
          Text(this.tomorrowDetail).fontSize($r('sys.float.Caption_M'))
            .fontColor($r('sys.color.font_secondary')).maxLines(2)
        }
        Text(this.updatedText).fontSize($r('sys.float.Caption_M'))
          .fontColor($r('sys.color.font_secondary')).maxLines(1)
      }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
        .padding($r('sys.float.padding_level8'))
        .width('100%').height('100%').backgroundColor($r('sys.color.comp_background_tertiary'))
        .borderRadius($r('sys.float.corner_radius_level8'))
    }
  }
}
