import { AppTheme } from '../common/AppTheme';
import { BusinessRules } from '../domain/BusinessRules';
import { Course, GradeRecord, Semester, SyncTarget } from '../domain/Models';

enum HomeMetricKind {
  GPA,
  WEIGHTED_SCORE,
  TOTAL_COURSES,
  TODAY_COURSES,
  ELECTRICITY
}

// A stateful, independently scrollable page must remain a component for HdsTabs scroller binding.
@Component
// code-linter-disable-next-line @performance/avoid-overusing-custom-component-check
export struct HomePage {
  @Prop widthVp: number = 360;
  onScrollDirection: (offset: number) => void = () => {};
  @Prop bottomInsetVp: number = 0;
  @Prop reducedMotion: boolean = false;
  @Link grades: GradeRecord[];
  @Link courses: Course[];
  @Link semesters: Semester[];
  @Link gpa: number | null;
  @Link electricityBalance: number | null;
  scroller: Scroller = new Scroller();
  sync: (target: SyncTarget) => void = () => {};
  navigate: (destination: string) => void = () => {};

  // Only the stable identity is passed into this builder. HdsTabs retains its
  // TabContent subtree, so mutable values must be read in the builder body to
  // stay in ArkUI's reactive dependency graph.
  @Builder private Metric(kind: HomeMetricKind) {
    Column({ space: $r('sys.float.padding_level4') }) {
      Text(this.metricLabel(kind)).fontSize($r('sys.float.Body_M')).fontColor($r('sys.color.font_secondary'))
      Text(this.metricValue(kind)).fontSize($r('sys.float.Title_L')).fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_primary')).maxLines(1)
      Text(this.metricHint(kind)).fontSize($r('sys.float.Body_S'))
        .fontColor($r('sys.color.font_secondary')).maxLines(2)
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8'))
      .constraintSize({ minHeight: 116 })
      .width(this.metricWidth())
      .margin({ bottom: $r('sys.float.padding_level6') })
      .backgroundColor($r('sys.color.comp_background_primary')).borderRadius($r('sys.float.corner_radius_level8'))
      .onClick(() => this.navigate(this.metricDestination(kind))).hoverEffect(HoverEffect.Highlight).focusable(true)
      .accessibilityText('查看' + this.metricLabel(kind) + '详情')
  }

  build() {
    Scroll(this.scroller) {
      Column({ space: $r('sys.float.padding_level8') }) {
        Column({ space: $r('sys.float.padding_level3') }) {
          Text('今天，一切尽在掌握')
            .fontSize(this.widthVp >= 840 ? $r('sys.float.Title_L') : $r('sys.float.Title_M'))
            .fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary'))
          Text(this.todaySummary()).fontSize($r('sys.float.Body_L')).fontColor($r('sys.color.font_secondary'))
        }.alignItems(HorizontalAlign.Start).width('100%')

        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween, alignContent: FlexAlign.SpaceBetween }) {
          this.Metric(HomeMetricKind.GPA)
          this.Metric(HomeMetricKind.WEIGHTED_SCORE)
          this.Metric(HomeMetricKind.TOTAL_COURSES)
          this.Metric(HomeMetricKind.TODAY_COURSES)
          this.Metric(HomeMetricKind.ELECTRICITY)
        }.width('100%')

        Column({ space: $r('sys.float.padding_level6') }) {
          Text('今明课程').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold).width('100%')
          this.DayCourses('今天', 0)
          Divider().color($r('sys.color.comp_divider'))
          this.DayCourses('明天', 1)
        }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
          .backgroundColor($r('sys.color.comp_background_primary'))
          .borderRadius($r('sys.float.corner_radius_level8'))

        Column({ space: $r('sys.float.padding_level6') }) {
          Text('快速同步').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold)
            .fontColor($r('sys.color.font_primary')).width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            Button('同步成绩').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
              .height(AppTheme.TOUCH_TARGET)
              .margin({ right: $r('sys.float.padding_level4'), bottom: $r('sys.float.padding_level4') })
              .onClick(() => this.sync(SyncTarget.GRADES)).accessibilityText('同步成绩和 GPA')
            Button('同步课表').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
              .height(AppTheme.TOUCH_TARGET)
              .margin({ right: $r('sys.float.padding_level4'), bottom: $r('sys.float.padding_level4') })
              .onClick(() => this.sync(SyncTarget.SCHEDULE)).accessibilityText('同步当前学期课表')
            Button('同步电费').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
              .height(AppTheme.TOUCH_TARGET)
              .margin({ bottom: $r('sys.float.padding_level4') })
              .onClick(() => this.sync(SyncTarget.ELECTRICITY)).accessibilityText('同步宿舍电费余额')
          }.width('100%')
        }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .borderRadius($r('sys.float.corner_radius_level8'))
      }.padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
        bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) })
        .width('100%')
    }.width('100%').layoutWeight(1)
      .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
      .onScrollFrameBegin((offset: number, state: ScrollState) => {
        if (state === ScrollState.Scroll) this.onScrollDirection(offset);
        return { offsetRemain: offset };
      })
  }

  private todayCourses(): Course[] {
    return this.coursesForOffset(0);
  }

  @Builder private DayCourses(label: string, offset: number) {
    Column({ space: $r('sys.float.padding_level3') }) {
      Text(label).fontSize($r('sys.float.Subtitle_M')).fontWeight(FontWeight.Medium).width('100%')
      if (this.coursesForOffset(offset).length === 0) {
        Text('暂无课程').fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).width('100%')
      }
      ForEach(this.coursesForOffset(offset), (course: Course) => {
        Column({ space: $r('sys.float.padding_level2') }) {
          Text(course.name).fontSize($r('sys.float.Body_M')).fontWeight(FontWeight.Medium).width('100%').maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(course.location || '地点待定').fontSize($r('sys.float.Body_S'))
            .fontColor($r('sys.color.font_secondary')).width('100%').maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }.alignItems(HorizontalAlign.Start)
          .padding({ top: $r('sys.float.padding_level3'), bottom: $r('sys.float.padding_level3') })
          .constraintSize({ minHeight: AppTheme.TOUCH_TARGET }).width('100%')
          .onClick(() => this.navigate('schedule')).hoverEffect(HoverEffect.Highlight).focusable(true)
          .accessibilityText('查看' + course.name + '课程安排')
      }, (course: Course) => course.id + ':' + offset)
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  private coursesForOffset(offset: number): Course[] {
    if (this.semesters.length === 0) return [];
    const date = new Date(); date.setDate(date.getDate() + offset);
    const key = BusinessRules.localDateKey(date);
    const semester = this.semesters.find((value: Semester) => value.startDate <= key && value.endDate >= key) ??
      this.semesters[0];
    return BusinessRules.coursesForDate(this.courses, semester, date);
  }

  private todaySummary(): string {
    const count = this.todayCourses().length;
    if (count === 0) return '今天没有课程，适合整理计划';
    return '今天有 ' + count + ' 门课程，点击卡片查看安排';
  }

  private nextCourseText(): string {
    const values = this.todayCourses();
    return values.length === 0 ? '今天暂无课程' : values[0].name;
  }

  private weightedText(): string {
    const value = BusinessRules.weightedScore(this.grades);
    return value === null ? '--' : value.toFixed(2);
  }

  private metricLabel(kind: HomeMetricKind): string {
    if (kind === HomeMetricKind.GPA) return 'GPA';
    if (kind === HomeMetricKind.WEIGHTED_SCORE) return '加权成绩';
    if (kind === HomeMetricKind.TOTAL_COURSES) return '课程总数';
    if (kind === HomeMetricKind.TODAY_COURSES) return '今日课程';
    return '电费余额';
  }

  private metricValue(kind: HomeMetricKind): string {
    if (kind === HomeMetricKind.GPA) return this.gpa === null ? '--' : this.gpa.toFixed(3);
    if (kind === HomeMetricKind.WEIGHTED_SCORE) return this.weightedText();
    if (kind === HomeMetricKind.TOTAL_COURSES) return String(this.grades.length);
    if (kind === HomeMetricKind.TODAY_COURSES) return String(this.todayCourses().length);
    return this.electricityBalance === null ? '--' : this.electricityBalance.toFixed(2) + ' 度';
  }

  private metricHint(kind: HomeMetricKind): string {
    if (kind === HomeMetricKind.GPA) {
      return this.gpa === null ? '等待校方成绩数据' : '学生画像或成绩回退';
    }
    if (kind === HomeMetricKind.WEIGHTED_SCORE) return '按课程学分计算';
    if (kind === HomeMetricKind.TOTAL_COURSES) return '已同步成绩课程';
    if (kind === HomeMetricKind.TODAY_COURSES) return this.nextCourseText();
    return BusinessRules.isElectricitySettlementTime() ? '结算时段，稍后自动恢复' : '低于阈值时提醒';
  }

  private metricDestination(kind: HomeMetricKind): string {
    if (kind === HomeMetricKind.TODAY_COURSES) return 'schedule';
    if (kind === HomeMetricKind.TOTAL_COURSES) return 'grades';
    if (kind === HomeMetricKind.ELECTRICITY) return 'home';
    return 'grades';
  }

  private metricWidth(): string {
    if (this.widthVp >= 840) return '19%';
    const available = this.widthVp - AppTheme.gutter(this.widthVp) * 2;
    return available >= 308 ? '48.5%' : '100%';
  }
}
