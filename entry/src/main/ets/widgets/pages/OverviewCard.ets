let overviewStorage = new LocalStorage();

@Entry(overviewStorage)
@Component
struct OverviewCard {
  @LocalStorageProp('value') value: string = '打开翱翔助手同步';
  @LocalStorageProp('todayTitle') todayTitle: string = '今日暂无课程';
  @LocalStorageProp('gpa') gpa: string = '--';
  @LocalStorageProp('electricity') electricity: string = '--';
  @LocalStorageProp('weightedScore') weightedScore: string = '--';
  @LocalStorageProp('courseCount') courseCount: string = '0';
  @LocalStorageProp('updatedText') updatedText: string = '等待首次同步';
  @LocalStorageProp('formDimension') formDimension: number = 0;
  build() {
    FormLink({ action: 'router', abilityName: 'EntryAbility', params: { destination: 'home' } }) {
      Column({ space: $r('sys.float.padding_level4') }) {
        Text('翱翔助手').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold)
        Text(this.todayTitle).fontSize($r('sys.float.Body_M')).fontColor($r('app.color.app_primary')).maxLines(1)
        Text(`GPA ${this.gpa} · 加权 ${this.weightedScore} · ${this.courseCount} 门课`)
          .fontSize($r('sys.float.Body_S'))
          .fontColor($r('sys.color.font_secondary'))
        if (this.formDimension >= 2) {
          Text(`电费 ${this.electricity} · ${this.updatedText}`).fontSize($r('sys.float.Caption_M'))
            .fontColor($r('sys.color.font_secondary'))
        }
      }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
        .padding($r('sys.float.padding_level8'))
        .width('100%').height('100%').backgroundColor($r('sys.color.comp_background_tertiary'))
        .borderRadius($r('sys.float.corner_radius_level8'))
    }
  }
}
