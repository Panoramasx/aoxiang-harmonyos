import { AppTheme } from '../common/AppTheme';
import { BusinessRules } from '../domain/BusinessRules';
import { Course, CourseSlot, ScheduleTable, Semester, SlotTimeMode } from '../domain/Models';

class CalendarDay {
  key: string;
  day: number;
  inMonth: boolean;
  count: number;
  constructor(key: string, day: number, inMonth: boolean, count: number) {
    this.key = key;
    this.day = day;
    this.inMonth = inMonth;
    this.count = count;
  }
}

class ScheduleEvent {
  course: Course;
  slot: CourseSlot;
  lane: number = 0;
  laneCount: number = 1;
  startUnit: number = 0;
  endUnit: number = 1;

  constructor(course: Course, slot: CourseSlot) {
    this.course = course;
    this.slot = slot;
  }
}

@Component
export struct SchedulePage {
  @Prop widthVp: number = 360;
  @Prop bottomInsetVp: number = 0;
  @Link courses: Course[];
  @Link semesters: Semester[];
  @Link scheduleTables: ScheduleTable[];
  @Link activeTableId: string;
  @Prop activeSchemeName: string = '';
  selectTable: (tableId: string) => void = () => {};
  @Prop reducedMotion: boolean = false;
  @Prop brandColor: string = '#0A59F7';
  scroller: Scroller = new Scroller();
  onScrollDirection: (offset: number) => void = () => {};
  openManager: () => void = () => {};
  @Link selectedSemesterId: string;
  @State selectedWeek: number = 1;
  @State viewMode: string = 'week';
  @Link selectedCourseId: string;
  @State monthCursor: number = Date.now();
  @State selectedDate: string = '';
  @State showAllCourses: boolean = false;
  @State selectedSlotId: string = '';
  @State swipeOffset: number = 0;
  @State weekPickerVisible: boolean = false;

  aboutToAppear(): void {
    const semester = this.currentSemester();
    if (semester !== null) {
      this.selectedWeek = BusinessRules.currentWeek(semester);
      const today = BusinessRules.localDateKey(new Date());
      this.monthCursor = new Date((today >= semester.startDate && today <= semester.endDate ? today :
        semester.startDate) + 'T00:00:00').getTime();
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column({ space: $r('sys.float.padding_level6') }) {
      if (this.scheduleTables.length > 0) {
        Row({ space: $r('sys.float.padding_level4') }) {
          Column({ space: $r('sys.float.padding_level1') }) {
            Text('当前课表').fontSize($r('sys.float.Caption_M')).fontColor($r('sys.color.font_secondary'))
            Text(this.activeSchemeName.length > 0 ? this.activeSchemeName : '默认作息')
              .fontSize($r('sys.float.Caption_M')).fontColor($r('sys.color.font_secondary'))
          }.alignItems(HorizontalAlign.Start)
          Select(this.tableOptions()).selected(this.activeTableIndex()).value(this.activeTableName())
            .layoutWeight(1).height(AppTheme.TOUCH_TARGET)
            .backgroundColor(Color.Transparent)
            .onSelect((index: number) => this.selectTable(this.scheduleTables[index].id))
            .accessibilityText('选择当前课表')
        }.width('100%').padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp) })
      }
      Row({ space: $r('sys.float.padding_level4') }) {
        Button('周课表').type(ButtonType.Capsule)
          .buttonStyle(this.viewMode === 'week' ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL)
          .height(AppTheme.TOUCH_TARGET).onClick(() => this.viewMode = 'week')
        Button('月历').type(ButtonType.Capsule)
          .buttonStyle(this.viewMode === 'month' ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL)
          .height(AppTheme.TOUCH_TARGET).onClick(() => this.viewMode = 'month')
        Blank()
        if (this.currentSemester() !== null) {
          Text(this.currentSemester()?.name ?? '')
            .fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).maxLines(1)
        }
      }.width('100%').padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp) })

      if (this.viewMode === 'week') {
        Row({ space: $r('sys.float.padding_level4') }) {
          Button('本周课程').type(ButtonType.Capsule)
            .buttonStyle(!this.showAllCourses ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL)
            .height(AppTheme.TOUCH_TARGET).onClick(() => this.showAllCourses = false)
          Button('全部课程').type(ButtonType.Capsule)
            .buttonStyle(this.showAllCourses ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL)
            .height(AppTheme.TOUCH_TARGET).onClick(() => this.showAllCourses = true)
        }.width('100%').padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp) })
      }

      if (this.semesters.length === 0) {
        this.EmptyState()
      } else if (this.viewMode === 'month') {
        this.MonthView()
      } else {
        this.WeekView()
      }
      }.width('100%').height('100%')
      .bindSheet(this.weekPickerVisible, this.WeekPicker(), {
        title: { title: '快速定位周次' },
        height: SheetSize.MEDIUM,
        onDisappear: () => this.weekPickerVisible = false
      })
      .bindSheet(this.widthVp >= 600 && this.widthVp < 840 && this.selectedCourseId.length > 0,
        this.CourseDetail(), {
          title: { title: '课程详情' },
          preferType: SheetType.CENTER,
          height: SheetSize.MEDIUM,
          onDisappear: () => this.selectedCourseId = ''
        })
      if (this.widthVp < 600 && this.selectedCourseId.length > 0) {
        this.PhoneCourseDetail()
      }
    }.width('100%').layoutWeight(1)
  }

  @Builder private EmptyState() {
    Column({ space: $r('sys.float.padding_level4') }) {
      Text('暂无课表').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold)
      Text('认证后同步课表，空课表也会作为有效结果保存。').fontSize($r('sys.float.Body_M'))
        .fontColor($r('sys.color.font_secondary')).textAlign(TextAlign.Center)
    }.padding($r('sys.float.padding_level12'))
      .margin({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp) })
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private WeekView() {
    Column({ space: $r('sys.float.padding_level6') }) {
      Row() {
        Button('上一周').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL).height(AppTheme.TOUCH_TARGET)
          .enabled(!this.showAllCourses && this.selectedWeek > 1).onClick(() => this.changeWeek(-1))
        Blank()
        Column({ space: $r('sys.float.padding_level1') }) {
          Button(this.showAllCourses ? '全部课程' : '第 ' + this.selectedWeek + ' 周')
            .type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.TEXTUAL)
            .height(AppTheme.TOUCH_TARGET)
            .enabled(!this.showAllCourses)
            .onClick(() => this.weekPickerVisible = true)
            .accessibilityText('快速选择周次')
          Text(this.showAllCourses ? '显示学期内全部周次与完整时段' : this.weekRange())
            .fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
        }
        Blank()
        Button('下一周').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL).height(AppTheme.TOUCH_TARGET)
          .enabled(!this.showAllCourses && this.selectedWeek < (this.currentSemester()?.weekCount ?? 1))
          .onClick(() => this.changeWeek(1))
      }.width('100%').padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp) })
      Row({ space: $r('sys.float.padding_level6') }) {
        Scroll(this.scroller) {
          this.ScheduleGrid()
        }.scrollable(ScrollDirection.Vertical).layoutWeight(1)
          .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
          .onScrollFrameBegin((offset: number, state: ScrollState) => {
            if (state === ScrollState.Scroll) this.onScrollDirection(offset);
            return { offsetRemain: offset };
          })
        if (this.widthVp >= 840) {
          this.CourseDetail()
        }
      }.padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
        bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) })
        .width('100%').layoutWeight(1).alignItems(VerticalAlign.Top)
    }.width('100%').layoutWeight(1)
  }

  @Builder private WeekPicker() {
    Scroll() {
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(this.weekIndexes(), (week: number) => {
          Button('第 ' + week + ' 周').type(ButtonType.Capsule)
            .buttonStyle(week === this.selectedWeek ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL)
            .height(AppTheme.TOUCH_TARGET).width(this.widthVp >= 600 ? '23%' : '31%')
            .margin({ bottom: $r('sys.float.padding_level4') })
            .onClick(() => { this.selectedWeek = week; this.weekPickerVisible = false; })
        }, (week: number) => String(week))
      }.padding($r('sys.float.padding_level8')).width('100%')
    }.width('100%')
      .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder private ScheduleGrid() {
    Row() {
      this.TimeAxis()
      ForEach([1, 2, 3, 4, 5, 6, 7], (day: number) => {
        this.DayTimeline(day)
      }, (day: number) => String(day))
    }
    .height(this.gridHeight())
    .width(this.scheduleViewportWidth())
    .backgroundColor($r('sys.color.comp_background_primary'))
    .borderRadius($r('sys.float.corner_radius_level8'))
    .clip(true)
    .translate({ x: this.swipeOffset })
    .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 24 })
      .onActionUpdate((event: GestureEvent) => this.trackWeekPan(event.offsetX))
      .onActionEnd((event: GestureEvent) => this.finishWeekPan(event.offsetX)))
  }

  @Builder private TimeAxis() {
    Column() {
      Column() {
        Text('节次').fontSize($r('sys.float.Caption_M')).fontColor($r('sys.color.font_secondary'))
      }.height(this.dayHeaderHeight()).justifyContent(FlexAlign.Center)
      ForEach(this.sectionIndexes(), (section: number) => {
        Column({ space: $r('sys.float.padding_level1') }) {
          Text(String(section)).fontSize($r('sys.float.Body_S')).fontWeight(FontWeight.Medium)
          Text(this.sectionStart(section)).fontSize($r('sys.float.Caption_M'))
            .fontColor($r('sys.color.font_secondary'))
        }.height(this.sectionRowHeight()).width('100%').justifyContent(FlexAlign.Center)
      }, (section: number) => String(section))
    }.width(this.timeAxisWidth()).backgroundColor($r('sys.color.comp_background_primary'))
  }

  @Builder private DayTimeline(day: number) {
    Column() {
      Column({ space: $r('sys.float.padding_level1') }) {
        Text(this.dayName(day)).fontSize($r('sys.float.Body_M')).fontWeight(FontWeight.Bold)
        Text(this.dayDate(day)).fontSize($r('sys.float.Caption_M')).fontColor($r('sys.color.font_secondary'))
      }.height(this.dayHeaderHeight()).width('100%').justifyContent(FlexAlign.Center)
      Stack({ alignContent: Alignment.TopStart }) {
        ForEach(this.sectionIndexes(), (section: number) => {
          Divider().color($r('sys.color.comp_divider')).width('100%')
            .position({ x: 0, y: (section - 1) * this.sectionRowHeight() })
        }, (section: number) => 'divider-' + day + '-' + section)
        ForEach(this.eventsForDay(day), (event: ScheduleEvent) => {
          this.EventBlock(event, day)
        }, (event: ScheduleEvent) => event.slot.id)
      }.height(this.sectionCount() * this.sectionRowHeight()).width(this.dayColumnWidth())
    }.width(this.dayColumnWidth())
      .backgroundColor(this.isTodayColumn(day) ? $r('sys.color.comp_background_tertiary') :
        $r('sys.color.comp_background_primary'))
      .border({ width: { left: 1 }, color: $r('sys.color.comp_divider') })
  }

  @Builder private EventBlock(event: ScheduleEvent, day: number) {
    Column({ space: $r('sys.float.padding_level1') }) {
      Text(event.course.name).fontSize($r('sys.float.Caption_M')).fontWeight(FontWeight.Medium)
        .maxLines(this.eventTitleLines(event)).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.dayColumnWidth() >= 64 && event.laneCount <= 2) {
        Text(this.eventSubtitle(event, day)).fontSize($r('sys.float.Caption_M')).maxLines(2)
          .fontColor($r('sys.color.font_secondary')).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level1'))
      .width(this.eventWidth(event)).height(this.eventHeight(event))
      .position({ x: this.eventX(event), y: event.startUnit * this.sectionRowHeight() + 2 })
      .backgroundColor($r('sys.color.comp_background_tertiary'))
      .borderRadius($r('sys.float.corner_radius_level4'))
      .border({ width: { left: this.dayColumnWidth() < 56 ? 2 : 3 },
        color: event.course.color || this.brandColor })
      .onClick(() => this.selectEvent(event)).hoverEffect(HoverEffect.Highlight).focusable(true)
      .accessibilityText('查看' + event.course.name + '完整时段')
  }

  @Builder private DayColumn(day: number) {
    Column({ space: $r('sys.float.padding_level4') }) {
      Text(this.dayName(day)).fontSize($r('sys.float.Subtitle_M')).fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_primary'))
      Text(this.dayDate(day)).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
      if (this.coursesForDay(day).length === 0) {
        Text('无课').fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
          .padding({ top: $r('sys.float.padding_level8') })
      }
      ForEach(this.coursesForDay(day), (course: Course) => {
        Column({ space: $r('sys.float.padding_level2') }) {
          Text(course.name).fontSize($r('sys.float.Body_M')).fontWeight(FontWeight.Medium).maxLines(3)
          Text(this.courseTime(course, day)).fontSize($r('sys.float.Body_S'))
            .fontColor($r('sys.color.font_secondary'))
          Text(course.location || '地点待定').fontSize($r('sys.float.Body_S'))
            .fontColor($r('sys.color.font_secondary')).maxLines(2)
        }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level4')).width('100%')
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .borderRadius($r('sys.float.corner_radius_level4'))
          .border({ width: { left: 4 }, color: course.color.length > 0 ? course.color :
            $r('app.color.app_primary') })
          .onClick(() => this.selectedCourseId = course.id).hoverEffect(HoverEffect.Highlight).focusable(true)
          .accessibilityText('查看' + course.name)
      }, (course: Course) => course.id + ':' + day)
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level6')).width(132)
      .constraintSize({ minHeight: 320 })
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private DaySection(day: number) {
    Column({ space: $r('sys.float.padding_level4') }) {
      Row() {
        Text(this.dayName(day)).fontSize($r('sys.float.Subtitle_L')).fontWeight(FontWeight.Bold).layoutWeight(1)
        Text(this.dayDate(day)).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
      }.width('100%')
      if (this.coursesForDay(day).length === 0) {
        Text('无课').fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).width('100%')
      }
      ForEach(this.coursesForDay(day), (course: Course) => {
        Row() {
          Column({ space: $r('sys.float.padding_level2') }) {
            Text(course.name).fontSize($r('sys.float.Body_L')).fontWeight(FontWeight.Medium)
            Text(this.courseTime(course, day) + ' · ' + (course.location || '地点待定'))
              .fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).maxLines(2)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text('详情').fontSize($r('sys.float.Body_S')).fontColor($r('app.color.app_primary'))
        }.padding({ top: $r('sys.float.padding_level4'), bottom: $r('sys.float.padding_level4') })
          .width('100%').constraintSize({ minHeight: AppTheme.TOUCH_TARGET })
          .border({ width: { left: 4 }, color: course.color.length > 0 ? course.color :
            $r('app.color.app_primary') })
          .onClick(() => this.selectedCourseId = course.id).hoverEffect(HoverEffect.Highlight).focusable(true)
          .accessibilityText('查看' + course.name + '详情')
      }, (course: Course) => course.id + ':' + day)
    }.padding($r('sys.float.padding_level8')).width('100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private CourseDetail() {
    Column({ space: $r('sys.float.padding_level6') }) {
      Text('课程详情').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold).width('100%')
      if (this.selectedCourse() === null) {
        Text('选择课程查看教师、地点、周次和备注。').fontSize($r('sys.float.Body_M'))
          .fontColor($r('sys.color.font_secondary')).width('100%')
      } else {
        Text(this.selectedCourse()?.name ?? '').fontSize($r('sys.float.Title_L'))
          .fontWeight(FontWeight.Bold).width('100%')
        this.DetailLine('教师', this.selectedSlot()?.teacher || this.selectedCourse()?.teacher || '待定')
        this.DetailLine('地点', this.selectedSlot()?.location || this.selectedCourse()?.location || '待定')
        this.DetailLine('完整时段', this.selectedSlotDescription())
        this.DetailLine('全部安排', this.allSlotDescriptions())
        this.DetailLine('课程代码', this.selectedCourse()?.code || '未填写')
        this.DetailLine('考核方式', this.selectedCourse()?.assessmentMethod || '未填写')
        this.DetailLine('备注', this.selectedCourse()?.notes || '无')
      }
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8'))
      .width(this.widthVp >= 840 ? 280 : '100%')
      .backgroundColor($r('sys.color.comp_background_tertiary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private DetailLine(label: string, value: string) {
    Column({ space: $r('sys.float.padding_level1') }) {
      Text(label).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
      Text(value).fontSize($r('sys.float.Body_M')).fontColor($r('sys.color.font_primary')).maxLines(3)
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder private PhoneCourseDetail() {
    Column() {
      Row() {
        Text('课程详情').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold).layoutWeight(1)
        Button('关闭').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL).height(AppTheme.TOUCH_TARGET)
          .onClick(() => this.selectedCourseId = '').accessibilityText('关闭课程详情')
      }
      .width('100%')
      .height(AppTheme.TOP_NAVIGATION_HEIGHT)
      this.CourseDetail()
      Blank()
    }
    .padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
      bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) })
    .width('100%')
    .height('100%')
    .backgroundColor($r('sys.color.background_secondary'))
    .borderRadius($r('sys.float.corner_radius_level12'))
    .transition(TransitionEffect.OPACITY)
  }

  @Builder private MonthView() {
    Scroll(this.scroller) {
      Column({ space: $r('sys.float.padding_level6') }) {
        Row() {
          Button('上个月').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL)
            .height(AppTheme.TOUCH_TARGET)
            .enabled(this.canChangeMonth(-1))
            .onClick(() => this.changeMonth(-1))
          Blank()
          Text(this.monthTitle()).fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold)
          Blank()
          Button('下个月').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL)
            .height(AppTheme.TOUCH_TARGET)
            .enabled(this.canChangeMonth(1))
            .onClick(() => this.changeMonth(1))
        }.width('100%')
        Row() {
          ForEach(['一', '二', '三', '四', '五', '六', '日'], (label: string) => {
            Text(label).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
              .textAlign(TextAlign.Center).width('14.285%')
          }, (label: string) => label)
        }.width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.calendarDays(), (item: CalendarDay) => {
            Column({ space: $r('sys.float.padding_level2') }) {
              Text(String(item.day)).fontSize($r('sys.float.Body_M')).fontWeight(item.key === this.selectedDate ?
                FontWeight.Bold : FontWeight.Regular)
                .fontColor(item.inMonth ? $r('sys.color.font_primary') : $r('sys.color.font_secondary'))
              if (item.count > 0) {
                Text(String(item.count) + '课').fontSize($r('sys.float.Caption_M'))
                  .fontColor($r('app.color.app_primary'))
              }
            }.justifyContent(FlexAlign.Center).width('14.285%').height(this.widthVp >= 600 ? 74 : 56)
              .backgroundColor(item.key === this.selectedDate ? $r('sys.color.comp_background_tertiary') :
                Color.Transparent).borderRadius($r('sys.float.corner_radius_level4'))
              .onClick(() => this.selectedDate = item.key)
              .accessibilityText(item.key + '，' + item.count + '门课程')
          }, (item: CalendarDay) => item.key)
        }.width('100%')
        if (this.selectedDate.length > 0) {
          Column({ space: $r('sys.float.padding_level4') }) {
            Text(this.selectedDate + ' 课程').fontSize($r('sys.float.Subtitle_L'))
              .fontWeight(FontWeight.Bold).width('100%')
            if (this.coursesForSelectedDate().length === 0) {
              Text('当天没有课程').fontSize($r('sys.float.Body_M'))
                .fontColor($r('sys.color.font_secondary')).width('100%')
            }
            ForEach(this.coursesForSelectedDate(), (course: Course) => {
              Text(course.name + ' · ' + (course.location || '地点待定'))
                .fontSize($r('sys.float.Body_M')).padding($r('sys.float.padding_level6'))
                .width('100%').backgroundColor($r('sys.color.comp_background_tertiary'))
                .borderRadius($r('sys.float.corner_radius_level4'))
                .onClick(() => this.selectedCourseId = course.id)
            }, (course: Course) => course.id)
          }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
            .backgroundColor($r('sys.color.comp_background_primary'))
            .borderRadius($r('sys.float.corner_radius_level8'))
        }
      }.padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
        bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) })
        .width('100%')
    }.width('100%').layoutWeight(1)
      .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
      .onScrollFrameBegin((offset: number, state: ScrollState) => {
        if (state === ScrollState.Scroll) this.onScrollDirection(offset);
        return { offsetRemain: offset };
      })
      .translate({ x: this.swipeOffset })
      .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 24 })
        .onActionUpdate((event: GestureEvent) => this.trackMonthPan(event.offsetX))
        .onActionEnd((event: GestureEvent) => this.finishMonthPan(event.offsetX)))
  }

  private currentSemester(): Semester | null {
    if (this.semesters.length === 0) return null;
    const table = this.scheduleTables.find((value: ScheduleTable) => value.id === this.activeTableId);
    if (table !== undefined) {
      const tableSemester = this.semesters.find((value: Semester) => value.id === table.semesterId);
      if (tableSemester !== undefined) return tableSemester;
    }
    const selected = this.semesters.find((value: Semester) => value.id === this.selectedSemesterId);
    return selected ?? this.semesters[0];
  }

  private selectedCourse(): Course | null {
    const value = this.courses.find((course: Course) => course.id === this.selectedCourseId);
    return value === undefined ? null : value;
  }

  private selectedSlot(): CourseSlot | null {
    const course = this.selectedCourse();
    if (course === null) return null;
    const slot = course.slots.find((value: CourseSlot) => value.id === this.selectedSlotId);
    return slot ?? course.slots[0] ?? null;
  }

  private selectEvent(event: ScheduleEvent): void {
    this.selectedCourseId = event.course.id;
    this.selectedSlotId = event.slot.id;
  }

  private sectionCount(): number {
    return Math.max(1, this.currentSemester()?.sectionCount ?? 13);
  }

  private sectionIndexes(): number[] {
    const values: number[] = [];
    for (let index = 1; index <= this.sectionCount(); index++) values.push(index);
    return values;
  }

  private gridHeight(): number {
    return this.sectionCount() * this.sectionRowHeight() + this.dayHeaderHeight();
  }

  private dayHeaderHeight(): number {
    return this.widthVp < 600 ? 48 : 52;
  }

  private sectionRowHeight(): number {
    if (this.widthVp < 600) return 56;
    if (this.widthVp < 840) return 64;
    return 68;
  }

  private timeAxisWidth(): number {
    return AppTheme.scheduleTimeAxis(this.widthVp);
  }

  private scheduleViewportWidth(): number {
    return AppTheme.scheduleViewport(this.widthVp);
  }

  private dayColumnWidth(): number {
    return AppTheme.scheduleDayColumn(this.widthVp);
  }

  private isTodayColumn(day: number): boolean {
    const semester = this.currentSemester();
    if (semester === null || this.showAllCourses) return false;
    return BusinessRules.localDateKey(BusinessRules.dateForWeekDay(semester, this.selectedWeek, day)) ===
      BusinessRules.localDateKey(new Date());
  }

  private sectionStart(section: number): string {
    const semester = this.currentSemester();
    if (semester === null) return '';
    const date = BusinessRules.dateForWeekDay(semester, this.selectedWeek, 1);
    return BusinessRules.sectionTime(semester, section, '', date)?.start ?? '';
  }

  private eventsForDay(day: number): ScheduleEvent[] {
    const semester = this.currentSemester();
    if (semester === null) return [];
    const result: ScheduleEvent[] = [];
    this.courses.filter((course: Course) => course.semesterId === semester.id).forEach((course: Course) => {
      const visibleSlots = course.slots.filter((slot: CourseSlot) => slot.dayOfWeek === day &&
        (this.showAllCourses || slot.weekIndexes.includes(this.selectedWeek)));
      BusinessRules.mergeEquivalentSlots(visibleSlots).forEach((slot: CourseSlot) => {
        const event = new ScheduleEvent(course, slot);
        const date = BusinessRules.dateForWeekDay(semester, this.selectedWeek, day);
        event.startUnit = BusinessRules.slotStartUnit(semester, course, slot, date);
        event.endUnit = Math.max(event.startUnit + 0.5,
          BusinessRules.slotEndUnit(semester, course, slot, date));
        result.push(event);
      });
    });
    result.sort((left: ScheduleEvent, right: ScheduleEvent) =>
      left.startUnit - right.startUnit || right.endUnit - left.endUnit || left.slot.id.localeCompare(right.slot.id));
    let groupStart = 0;
    while (groupStart < result.length) {
      let groupEnd = groupStart + 1;
      let maximumEnd = result[groupStart].endUnit;
      while (groupEnd < result.length && result[groupEnd].startUnit < maximumEnd) {
        maximumEnd = Math.max(maximumEnd, result[groupEnd].endUnit);
        groupEnd++;
      }
      const laneEnds: number[] = [];
      for (let index = groupStart; index < groupEnd; index++) {
        let lane = laneEnds.findIndex((end: number) => end <= result[index].startUnit);
        if (lane < 0) { lane = laneEnds.length; laneEnds.push(result[index].endUnit); }
        else laneEnds[lane] = result[index].endUnit;
        result[index].lane = lane;
      }
      for (let index = groupStart; index < groupEnd; index++) result[index].laneCount = laneEnds.length;
      groupStart = groupEnd;
    }
    return result;
  }

  private eventWidth(event: ScheduleEvent): number {
    const gap = event.laneCount <= 3 ? 1 : 0;
    const available = Math.max(1, this.dayColumnWidth() - 4);
    return Math.max(1, (available - gap * Math.max(0, event.laneCount - 1)) / event.laneCount);
  }

  private eventX(event: ScheduleEvent): number {
    const gap = event.laneCount <= 3 ? 1 : 0;
    return 2 + event.lane * (this.eventWidth(event) + gap);
  }

  private eventHeight(event: ScheduleEvent): number {
    return Math.max(20, (event.endUnit - event.startUnit) * this.sectionRowHeight() - 4);
  }

  private eventTitleLines(event: ScheduleEvent): number {
    return Math.max(1, Math.floor((this.eventHeight(event) - 8) / 16));
  }

  private eventSubtitle(event: ScheduleEvent, day: number): string {
    const semester = this.currentSemester();
    if (semester === null) return '';
    const date = BusinessRules.dateForWeekDay(semester, this.selectedWeek, day);
    const range = BusinessRules.slotTimeRange(semester, event.slot, event.course.location, date);
    const weeks = this.showAllCourses ? BusinessRules.compactWeeks(event.slot.weekIndexes) : '';
    return [range, event.slot.location || event.course.location, weeks].filter((value: string) => value.length > 0)
      .join(' · ');
  }

  private selectedSlotDescription(): string {
    const semester = this.currentSemester(); const course = this.selectedCourse(); const slot = this.selectedSlot();
    if (semester === null || course === null || slot === null) return '待定';
    const date = BusinessRules.dateForWeekDay(semester, this.selectedWeek, slot.dayOfWeek);
    const range = BusinessRules.slotTimeRange(semester, slot, course.location, date);
    const label = slot.timeMode === SlotTimeMode.CLOCK ? slot.customStartTime + '–' + slot.customEndTime :
      '第 ' + slot.startSection + '–' + slot.endSection + ' 节';
    return this.dayName(slot.dayOfWeek) + ' · ' + label +
      (range.length > 0 ? ' · ' + range : '') + ' · ' + BusinessRules.compactWeeks(slot.weekIndexes);
  }

  private allSlotDescriptions(): string {
    const course = this.selectedCourse();
    if (course === null || course.slots.length === 0) return '待定';
    return course.slots.map((slot: CourseSlot) => this.dayName(slot.dayOfWeek) + ' ' +
      (slot.timeMode === SlotTimeMode.CLOCK ? slot.customStartTime + '–' + slot.customEndTime :
        '第 ' + slot.startSection + '–' + slot.endSection + ' 节') + ' · ' +
      BusinessRules.compactWeeks(slot.weekIndexes)).join('\n');
  }

  private coursesForDay(day: number): Course[] {
    const semester = this.currentSemester(); if (semester === null) return [];
    return this.courses.filter((course: Course) => course.semesterId === semester.id &&
      BusinessRules.courseSlotsForWeekDay(course, this.selectedWeek, day).length > 0);
  }

  private courseTime(course: Course, day: number): string {
    const slots = BusinessRules.courseSlotsForWeekDay(course, this.selectedWeek, day);
    if (slots.length === 0) return '时间待定';
    const slot = slots[0];
    return slot.timeMode === SlotTimeMode.CLOCK ? slot.customStartTime + '–' + slot.customEndTime :
      '第 ' + slot.startSection + '–' + slot.endSection + ' 节';
  }

  private tableOptions(): SelectOption[] {
    const result: SelectOption[] = [];
    this.scheduleTables.forEach((value: ScheduleTable) => result.push({ value: value.name }));
    return result;
  }

  private activeTableIndex(): number {
    return Math.max(0, this.scheduleTables.findIndex((value: ScheduleTable) => value.id === this.activeTableId));
  }

  private activeTableName(): string {
    return this.scheduleTables.find((value: ScheduleTable) => value.id === this.activeTableId)?.name ?? '选择课表';
  }

  private weekIndexes(): number[] {
    const result: number[] = [];
    const count = this.currentSemester()?.weekCount ?? 1;
    for (let week = 1; week <= count; week++) result.push(week);
    return result;
  }

  private dayName(day: number): string {
    return ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][day - 1];
  }

  private dayDate(day: number): string {
    const semester = this.currentSemester();
    if (semester === null) return '';
    const date = BusinessRules.dateForWeekDay(semester, this.selectedWeek, day);
    return String(date.getMonth() + 1) + '/' + String(date.getDate());
  }

  private weekRange(): string {
    return this.dayDate(1) + ' — ' + this.dayDate(7);
  }

  private changeMonth(delta: number): void {
    if (!this.canChangeMonth(delta)) {
      this.resetSwipeOffset(); return;
    }
    const date = new Date(this.monthCursor);
    date.setMonth(date.getMonth() + delta, 1);
    this.monthCursor = date.getTime();
    this.selectedDate = '';
  }

  private canChangeMonth(delta: number): boolean {
    const semester = this.currentSemester();
    if (semester === null) return false;
    const next = new Date(this.monthCursor);
    next.setMonth(next.getMonth() + delta, 1);
    const start = new Date(semester.startDate + 'T00:00:00');
    const end = new Date(semester.endDate + 'T00:00:00');
    const nextKey = next.getFullYear() * 12 + next.getMonth();
    const startKey = start.getFullYear() * 12 + start.getMonth();
    const endKey = end.getFullYear() * 12 + end.getMonth();
    return nextKey >= startKey && nextKey <= endKey;
  }

  private monthTitle(): string {
    const date = new Date(this.monthCursor);
    return String(date.getFullYear()) + ' 年 ' + String(date.getMonth() + 1) + ' 月';
  }

  private calendarDays(): CalendarDay[] {
    const cursor = new Date(this.monthCursor);
    const first = new Date(cursor.getFullYear(), cursor.getMonth(), 1);
    const offset = first.getDay() === 0 ? 6 : first.getDay() - 1;
    const start = new Date(first.getTime());
    start.setDate(first.getDate() - offset);
    const semester = this.currentSemester();
    const result: CalendarDay[] = [];
    const date = new Date(start.getTime());
    for (let i = 0; i < 42; i++) {
      const key = this.dateKey(date);
      const count = semester === null ? 0 : BusinessRules.coursesForDate(this.courses, semester, date).length;
      result.push(new CalendarDay(key, date.getDate(), date.getMonth() === cursor.getMonth(), count));
      date.setDate(date.getDate() + 1);
    }
    return result;
  }

  private dateKey(date: Date): string {
    return String(date.getFullYear()) + '-' + String(date.getMonth() + 1).padStart(2, '0') + '-' +
      String(date.getDate()).padStart(2, '0');
  }

  private coursesForSelectedDate(): Course[] {
    const semester = this.currentSemester();
    if (semester === null || this.selectedDate.length === 0) return [];
    return BusinessRules.coursesForDate(this.courses, semester, new Date(this.selectedDate + 'T00:00:00'));
  }

  private switchWeekByPan(offsetX: number): void {
    const semester = this.currentSemester(); if (semester === null || Math.abs(offsetX) < 48) return;
    if (offsetX < 0 && this.selectedWeek < semester.weekCount) this.changeWeek(1);
    if (offsetX > 0 && this.selectedWeek > 1) this.changeWeek(-1);
  }

  private trackWeekPan(offsetX: number): void {
    if (this.showAllCourses || this.reducedMotion) return;
    this.swipeOffset = Math.max(-96, Math.min(96, offsetX));
  }

  private finishWeekPan(offsetX: number): void {
    if (!this.showAllCourses && Math.abs(offsetX) >= 48) this.switchWeekByPan(offsetX);
    this.resetSwipeOffset();
  }

  private trackMonthPan(offsetX: number): void {
    if (this.reducedMotion) return;
    this.swipeOffset = Math.max(-96, Math.min(96, offsetX));
  }

  private finishMonthPan(offsetX: number): void {
    if (Math.abs(offsetX) >= 48) this.changeMonth(offsetX < 0 ? 1 : -1);
    this.resetSwipeOffset();
  }

  private resetSwipeOffset(): void {
    if (this.reducedMotion) {
      this.swipeOffset = 0; return;
    }
    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => this.swipeOffset = 0);
  }

  private changeWeek(delta: number): void {
    const semester = this.currentSemester(); if (semester === null) return;
    const next = Math.max(1, Math.min(semester.weekCount, this.selectedWeek + delta));
    if (next === this.selectedWeek) return;
    if (this.reducedMotion) {
      this.selectedWeek = next; return;
    }
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, () => this.selectedWeek = next);
  }

  private nextSemester(): void {
    if (this.semesters.length === 0) return;
    const current = this.currentSemester();
    const index = current === null ? -1 : this.semesters.findIndex((value: Semester) => value.id === current.id);
    const selected = this.semesters[(index + 1) % this.semesters.length];
    this.selectedSemesterId = selected.id; this.selectedWeek = BusinessRules.currentWeek(selected);
    const today = BusinessRules.localDateKey(new Date());
    this.monthCursor = new Date((today >= selected.startDate && today <= selected.endDate ? today :
      selected.startDate) + 'T00:00:00').getTime();
    this.selectedCourseId = '';
  }
}
