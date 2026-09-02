import { AppTheme } from '../common/AppTheme';
import { BusinessRules } from '../domain/BusinessRules';
import { Course, CourseSlot, ScheduleTable, ScheduleTableSource, SectionTime, Semester, SlotTimeMode } from
  '../domain/Models';

@Component
export struct ScheduleManagerPage {
  @Prop widthVp: number = 360;
  @Prop bottomInsetVp: number = 0;
  @Prop reducedMotion: boolean = false;
  @Link courses: Course[];
  @Link semesters: Semester[];
  @Link scheduleTables: ScheduleTable[];
  @Link activeTableId: string;
  @Prop activeSchemeName: string = '';
  scroller: Scroller = new Scroller();
  onScrollDirection: (offset: number) => void = () => {};
  saveCourse: (course: Course) => void = () => {};
  deleteCourse: (courseId: string) => void = () => {};
  saveSemester: (semester: Semester) => void = () => {};
  deleteSemester: (semesterId: string) => void = () => {};
  importData: () => void = () => {};
  exportData: () => void = () => {};
  exportIcs: () => void = () => {};
  selectTable: (tableId: string) => void = () => {};
  cloneTable: () => void = () => {};
  renameTable: (name: string) => void = () => {};
  deleteTable: () => void = () => {};

  @State editingCourseId: string = '';
  @State courseName: string = '';
  @State courseCode: string = '';
  @State courseCredits: string = '';
  @State teacher: string = '';
  @State location: string = '';
  @State assessment: string = '';
  @State notes: string = '';
  @State courseSemesterId: string = '';
  @State courseColor: string = '#0A59F7';
  @State slotWeeks: string = '1-18';
  @State slotDay: string = '1';
  @State slotStart: string = '1';
  @State slotEnd: string = '2';
  @State slotTimeMode: SlotTimeMode = SlotTimeMode.SECTION;
  @State slotCustomStart: string = '08:30';
  @State slotCustomEnd: string = '09:15';
  @State draftSlots: CourseSlot[] = [];
  @State editingSemesterId: string = '';
  @State semesterName: string = '';
  @State semesterStart: string = '';
  @State semesterEnd: string = '';
  @State semesterWeeks: string = '20';
  @State semesterSections: string = '';
  @State statusText: string = '';
  @State tableNameDraft: string = '';

  aboutToAppear(): void {
    this.tableNameDraft = this.activeTableName();
  }

  build() {
    Scroll(this.scroller) {
      if (this.widthVp >= 840) {
        Column({ space: $r('sys.float.padding_level8') }) {
          this.TableControl()
          Row({ space: $r('sys.float.padding_level8') }) {
            this.CourseEditor()
            this.DataLibrary()
          }.alignItems(VerticalAlign.Top).width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
          bottom: AppTheme.secondaryContentBottom(this.bottomInsetVp) })
        .width('100%')
      } else {
        Column({ space: $r('sys.float.padding_level8') }) {
          this.TableControl()
          this.CourseEditor()
          this.DataLibrary()
        }.padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
          bottom: AppTheme.secondaryContentBottom(this.bottomInsetVp) })
          .width('100%')
      }
    }.layoutWeight(1).width('100%')
      .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
      .onScrollFrameBegin((offset: number, state: ScrollState) => {
        if (state === ScrollState.Scroll) this.onScrollDirection(offset);
        return { offsetRemain: offset };
      })
  }

  @Builder private TableControl() {
    Column({ space: $r('sys.float.padding_level6') }) {
      Row() {
        Column({ space: $r('sys.float.padding_level1') }) {
          Text('课表与作息方案').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold)
          Text(this.isCampusReadOnly() ? '校方同步课表 · 只读' : '自定义课表 · 可编辑')
            .fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text(this.activeSchemeName || '默认作息').fontSize($r('sys.float.Body_S'))
          .fontColor($r('sys.color.font_secondary'))
      }.width('100%')
      if (this.scheduleTables.length > 0) {
        Select(this.tableOptions()).selected(this.activeTableIndex()).value(this.activeTableName())
          .height(AppTheme.TOUCH_TARGET).width('100%').backgroundColor(Color.Transparent)
          .onSelect((index: number) => {
            this.tableNameDraft = this.scheduleTables[index].name;
            this.selectTable(this.scheduleTables[index].id);
          })
          .accessibilityText('选择管理的课表')
      }
      if (!this.isCampusReadOnly()) {
        Row({ space: $r('sys.float.padding_level4') }) {
          TextInput({ text: this.tableNameDraft || this.activeTableName(), placeholder: '课表名称' })
            .height(AppTheme.TOUCH_TARGET).layoutWeight(1)
            .onChange((value: string) => this.tableNameDraft = value)
            .accessibilityText('自定义课表名称')
          Button('重命名').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL)
            .height(AppTheme.TOUCH_TARGET).onClick(() => {
              const name = this.tableNameDraft.trim();
              if (name.length === 0) { this.statusText = '课表名称不能为空'; return; }
              this.renameTable(name); this.statusText = '课表名称已保存';
            })
        }.width('100%')
      }
      Row({ space: $r('sys.float.padding_level4') }) {
        Button(this.isCampusReadOnly() ? '复制为自定义课表' : '复制课表')
          .type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
          .height(AppTheme.TOUCH_TARGET).layoutWeight(1).onClick(() => this.cloneTable())
        Button('导出 ICS').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL)
          .height(AppTheme.TOUCH_TARGET).layoutWeight(1).onClick(() => this.exportIcs())
      }.width('100%')
      if (!this.isCampusReadOnly()) {
        Button('删除当前自定义课表').type(ButtonType.Capsule).role(ButtonRole.ERROR)
          .buttonStyle(ButtonStyleMode.NORMAL).height(AppTheme.TOUCH_TARGET).width('100%')
          .onClick(() => this.requestTableDelete())
      }
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private CourseEditor() {
    Column({ space: $r('sys.float.padding_level6') }) {
        Text(this.editingCourseId.length === 0 ? '新增课程' : '编辑课程')
          .fontSize($r('sys.float.Title_M'))
          .fontWeight(FontWeight.Bold).fontColor($r('sys.color.font_primary')).width('100%')
        if (this.activeSemesters().length > 0) {
          Row() {
            Text('所属学期').fontSize($r('sys.float.Body_M')).layoutWeight(1)
            Select(this.semesterOptions()).selected(this.courseSemesterIndex()).value(this.courseSemesterName())
              .height(AppTheme.TOUCH_TARGET).backgroundColor(Color.Transparent)
              .onSelect((index: number) => this.courseSemesterId = this.activeSemesters()[index].id)
              .accessibilityText('选择所属学期')
          }.width('100%')
        }
        this.LabeledInput('课程名称 *', '例如：编译原理', this.courseName,
          (value: string) => this.courseName = value)
        this.LabeledInput('课程代码', '可选', this.courseCode, (value: string) => this.courseCode = value)
        this.LabeledInput('学分', '例如：3.0', this.courseCredits,
          (value: string) => this.courseCredits = value)
        this.LabeledInput('教师', '多位教师可用顿号分隔', this.teacher, (value: string) => this.teacher = value)
        this.LabeledInput('地点', '校区、楼宇和教室', this.location, (value: string) => this.location = value)
        this.LabeledInput('考核方式', '考试、考查等', this.assessment,
          (value: string) => this.assessment = value)
        this.LabeledInput('备注', '可选', this.notes, (value: string) => this.notes = value)
        Row() {
          Text('课程颜色').fontSize($r('sys.float.Body_M')).layoutWeight(1)
          Select(this.colorOptions()).selected(this.colorIndex()).value(this.colorLabel())
            .height(AppTheme.TOUCH_TARGET).backgroundColor(Color.Transparent)
            .onSelect((index: number) => this.courseColor = this.colorValues()[index])
            .accessibilityText('选择课程颜色')
        }.width('100%')

        Divider().color($r('sys.color.comp_divider'))
          .margin({ top: $r('sys.float.padding_level2'), bottom: $r('sys.float.padding_level2') })
        Text('上课时段').fontSize($r('sys.float.Subtitle_L')).fontWeight(FontWeight.Bold).width('100%')
        Select([{ value: '按节次' }, { value: '自定义时间' }])
          .selected(this.slotTimeMode === SlotTimeMode.SECTION ? 0 : 1)
          .value(this.slotTimeMode === SlotTimeMode.SECTION ? '按节次' : '自定义时间')
          .height(AppTheme.TOUCH_TARGET).width('100%').backgroundColor(Color.Transparent)
          .onSelect((index: number) => this.slotTimeMode = index === 0 ? SlotTimeMode.SECTION : SlotTimeMode.CLOCK)
        Row({ space: $r('sys.float.padding_level4') }) {
          this.CompactInput('星期', this.slotDay, (value: string) => this.slotDay = value)
          if (this.slotTimeMode === SlotTimeMode.SECTION) {
            this.CompactInput('开始节', this.slotStart, (value: string) => this.slotStart = value)
            this.CompactInput('结束节', this.slotEnd, (value: string) => this.slotEnd = value)
          } else {
            this.CompactInput('开始 HH:mm', this.slotCustomStart, (value: string) => this.slotCustomStart = value)
            this.CompactInput('结束 HH:mm', this.slotCustomEnd, (value: string) => this.slotCustomEnd = value)
          }
        }.width('100%')
        this.LabeledInput('周次', '例如：1-8,10,12-16', this.slotWeeks,
          (value: string) => this.slotWeeks = value)
        Button('添加时段').type(ButtonType.Capsule).height(AppTheme.TOUCH_TARGET).width('100%')
          .buttonStyle(ButtonStyleMode.NORMAL)
          .onClick(() => this.addSlot())
        ForEach(this.draftSlots, (slot: CourseSlot, index: number) => {
          Row() {
            Text('周' + slot.dayOfWeek + ' · ' + (slot.timeMode === SlotTimeMode.CLOCK ?
              slot.customStartTime + '–' + slot.customEndTime :
              '第 ' + slot.startSection + '–' + slot.endSection + ' 节') + ' · ' +
              this.compactWeeks(slot.weekIndexes)).fontSize($r('sys.float.Body_S')).layoutWeight(1)
            Button('移除').type(ButtonType.Capsule).role(ButtonRole.ERROR).buttonStyle(ButtonStyleMode.NORMAL)
              .height(AppTheme.TOUCH_TARGET)
              .onClick(() => this.removeSlot(index))
          }.padding($r('sys.float.padding_level6')).width('100%')
            .backgroundColor($r('sys.color.comp_background_tertiary'))
            .borderRadius($r('sys.float.corner_radius_level4'))
        }, (slot: CourseSlot) => slot.id)

        if (this.statusText.length > 0) {
          Text(this.statusText).fontSize($r('sys.float.Body_S'))
            .fontColor($r('app.color.app_warning')).width('100%')
        }
        Button(this.editingCourseId.length === 0 ? '保存课程' : '保存修改')
          .type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED).height(AppTheme.TOUCH_TARGET)
          .width('100%').enabled(!this.isCampusReadOnly()).onClick(() => this.submitCourse())
        if (this.editingCourseId.length > 0) {
          Button('取消编辑').type(ButtonType.Capsule).height(AppTheme.TOUCH_TARGET).width('100%')
            .buttonStyle(ButtonStyleMode.NORMAL)
            .onClick(() => this.resetCourse())
        }
    }.padding($r('sys.float.padding_level8')).width(this.widthVp >= 840 ? '48%' : '100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private DataLibrary() {
    Column({ space: $r('sys.float.padding_level6') }) {
      Text('课程与学期').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold).width('100%')
      if (this.courses.length === 0) {
        Text('还没有课程，可在左侧创建或先同步课表。').fontSize($r('sys.float.Body_M'))
          .fontColor($r('sys.color.font_secondary')).width('100%')
      }
      ForEach(this.courses, (course: Course) => {
        Column({ space: $r('sys.float.padding_level4') }) {
          Row() {
            Column({ space: $r('sys.float.padding_level1') }) {
              Text(course.name).fontSize($r('sys.float.Body_L')).fontWeight(FontWeight.Medium)
              Text((course.teacher || '教师待定') + ' · ' + (course.location || '地点待定'))
                .fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).maxLines(2)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Button('编辑').type(ButtonType.Capsule).height(AppTheme.TOUCH_TARGET)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .onClick(() => this.beginEdit(course))
          }.width('100%')
          Button('删除课程').type(ButtonType.Capsule).role(ButtonRole.ERROR).buttonStyle(ButtonStyleMode.NORMAL)
            .height(AppTheme.TOUCH_TARGET).width('100%').onClick(() => this.requestCourseDelete(course))
        }.padding($r('sys.float.padding_level6')).width('100%')
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .borderRadius($r('sys.float.corner_radius_level8'))
      }, (course: Course) => course.id)

      Divider().color($r('sys.color.comp_divider'))
      Row() {
        Text('学期与节次').fontSize($r('sys.float.Subtitle_L')).fontWeight(FontWeight.Bold).layoutWeight(1)
        Button('编辑当前作息').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.NORMAL)
          .height(AppTheme.TOUCH_TARGET).enabled(!this.isCampusReadOnly())
          .onClick(() => {
            const semester = this.activeSemesters()[0]; if (semester !== undefined) this.beginSemesterEdit(semester);
          })
      }.width('100%')
      ForEach(this.activeSemesters(), (semester: Semester) => {
        Row() {
          Column({ space: $r('sys.float.padding_level1') }) {
            Text(semester.name).fontSize($r('sys.float.Body_L'))
            Text(semester.startDate + ' — ' + semester.endDate + ' · ' + semester.weekCount + ' 周')
              .fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Column({ space: $r('sys.float.padding_level2') }) {
            Button('编辑').type(ButtonType.Capsule).height(AppTheme.TOUCH_TARGET)
              .buttonStyle(ButtonStyleMode.NORMAL)
              .onClick(() => this.beginSemesterEdit(semester))
            Button('删除').type(ButtonType.Capsule).role(ButtonRole.ERROR).buttonStyle(ButtonStyleMode.NORMAL)
              .height(AppTheme.TOUCH_TARGET).onClick(() => this.requestSemesterDelete(semester))
          }
        }.padding($r('sys.float.padding_level6')).width('100%')
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .borderRadius($r('sys.float.corner_radius_level8'))
      }, (semester: Semester) => semester.id)
      if (this.editingSemesterId.length > 0) {
        this.LabeledInput('学期名称', '例如：2026 秋', this.semesterName,
          (value: string) => this.semesterName = value)
        this.LabeledInput('开始日期', 'YYYY-MM-DD', this.semesterStart,
          (value: string) => this.semesterStart = value)
        this.LabeledInput('结束日期', 'YYYY-MM-DD', this.semesterEnd,
          (value: string) => this.semesterEnd = value)
        this.LabeledInput('周数', '1–30', this.semesterWeeks,
          (value: string) => this.semesterWeeks = value)
        this.LabeledInput('节次时间', '格式：1,08:30,09:15;2,09:25,10:10', this.semesterSections,
          (value: string) => this.semesterSections = value)
        Button('保存学期').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
          .height(AppTheme.TOUCH_TARGET).width('100%').onClick(() => this.submitSemester())
      }

      Divider().color($r('sys.color.comp_divider'))
      Row({ space: $r('sys.float.padding_level4') }) {
        Button('导入 HarmonyOS JSON').type(ButtonType.Capsule).layoutWeight(1).height(AppTheme.TOUCH_TARGET)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .onClick(() => this.importData())
        Button('导出').type(ButtonType.Capsule).layoutWeight(1).height(AppTheme.TOUCH_TARGET)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .onClick(() => this.exportData())
      }.width('100%')
      Text('导出仅包含学期、课表和外观；不包含成绩、电费、账号、Cookie 或令牌。')
        .fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).width('100%')
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8'))
      .width(this.widthVp >= 840 ? '52%' : '100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private LabeledInput(label: string, placeholder: string, value: string,
    change: (value: string) => void) {
    Column({ space: $r('sys.float.padding_level3') }) {
      Text(label).fontSize($r('sys.float.Body_M')).fontWeight(FontWeight.Medium).width('100%')
      TextInput({ text: value, placeholder: placeholder }).height(AppTheme.TOUCH_TARGET).onChange(change)
        .accessibilityText(label)
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder private CompactInput(label: string, value: string, change: (value: string) => void) {
    Column({ space: $r('sys.float.padding_level2') }) {
      Text(label).fontSize($r('sys.float.Body_S')).width('100%')
      TextInput({ text: value }).height(AppTheme.TOUCH_TARGET).onChange(change).accessibilityText(label)
    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
  }

  private addSlot(): void {
    if (this.isCampusReadOnly()) { this.statusText = '校方课表为只读，请先复制为自定义课表'; return; }
    const day = Number(this.slotDay); const start = Number(this.slotStart); const end = Number(this.slotEnd);
    const weeks = this.parseWeeks(this.slotWeeks);
    const sectionInvalid = this.slotTimeMode === SlotTimeMode.SECTION && (start < 1 || end < start);
    const clockInvalid = this.slotTimeMode === SlotTimeMode.CLOCK &&
      !BusinessRules.validClockRange(this.slotCustomStart, this.slotCustomEnd);
    if (day < 1 || day > 7 || sectionInvalid || clockInvalid || weeks.length === 0) {
      this.statusText = '请检查星期、时间和周次格式'; return;
    }
    const courseId = this.editingCourseId || 'draft';
    const values = this.draftSlots.slice();
    const slot = new CourseSlot(courseId + ':slot:' + Date.now(), courseId, weeks, day,
      this.slotTimeMode === SlotTimeMode.SECTION ? start : 1,
      this.slotTimeMode === SlotTimeMode.SECTION ? end : 1, this.teacher.trim(), this.location.trim());
    if (this.slotTimeMode === SlotTimeMode.CLOCK) slot.useClockTime(this.slotCustomStart, this.slotCustomEnd);
    values.push(slot);
    this.draftSlots = values; this.statusText = '';
  }

  private removeSlot(index: number): void {
    const values = this.draftSlots.slice(); values.splice(index, 1); this.draftSlots = values;
  }

  private submitCourse(): void {
    if (this.isCampusReadOnly()) { this.statusText = '校方课表为只读，请先复制为自定义课表'; return; }
    if (this.courseName.trim().length === 0 || this.activeSemesters().length === 0 || this.draftSlots.length === 0) {
      this.statusText = '请填写课程名称、同步或创建学期，并至少添加一个上课时段'; return;
    }
    const id = this.editingCourseId || 'manual-' + Date.now();
    const slots = this.draftSlots.map((slot: CourseSlot, index: number) => {
      const value = new CourseSlot(id + ':slot:' + index, id, slot.weekIndexes, slot.dayOfWeek, slot.startSection,
        slot.endSection, slot.teacher || this.teacher.trim(), slot.location || this.location.trim());
      value.timeMode = slot.timeMode;
      value.customStartTime = slot.customStartTime;
      value.customEndTime = slot.customEndTime;
      return value;
    });
    const semesterId = this.activeSemesters().some((value: Semester) => value.id === this.courseSemesterId) ?
      this.courseSemesterId : this.activeSemesters()[0].id;
    const course = new Course(id, semesterId, this.courseName.trim(), slots);
    course.code = this.courseCode.trim(); course.credits = this.courseCredits.trim().length === 0 ? null :
      Number(this.courseCredits); course.teacher = this.teacher.trim(); course.location = this.location.trim();
    course.assessmentMethod = this.assessment.trim(); course.notes = this.notes.trim();
    course.color = this.courseColor;
    this.saveCourse(course); this.resetCourse(); this.statusText = '课程已保存';
  }

  private beginEdit(course: Course): void {
    if (this.isCampusReadOnly()) { this.statusText = '校方课表为只读，复制后即可编辑'; return; }
    this.editingCourseId = course.id; this.courseName = course.name; this.courseCode = course.code;
    this.courseCredits = course.credits === null ? '' : String(course.credits); this.teacher = course.teacher;
    this.location = course.location; this.assessment = course.assessmentMethod; this.notes = course.notes;
    this.courseSemesterId = course.semesterId; this.courseColor = course.color || '#0A59F7';
    this.draftSlots = course.slots.slice(); this.statusText = '';
  }

  private resetCourse(): void {
    this.editingCourseId = ''; this.courseName = ''; this.courseCode = ''; this.courseCredits = '';
    this.teacher = ''; this.location = ''; this.assessment = ''; this.notes = ''; this.draftSlots = [];
    this.courseSemesterId = this.activeSemesters().length === 0 ? '' : this.activeSemesters()[0].id;
    this.courseColor = '#0A59F7';
  }

  private confirmDelete(courseId: string): void {
    this.deleteCourse(courseId);
    if (this.editingCourseId === courseId) this.resetCourse();
  }

  private requestCourseDelete(course: Course): void {
    if (this.isCampusReadOnly()) { this.statusText = '校方课表为只读，复制后即可删除课程'; return; }
    this.getUIContext().showAlertDialog({
      title: '删除课程',
      message: '确定删除“' + course.name + '”及其全部上课时段吗？此操作无法撤销。',
      autoCancel: true,
      buttonDirection: DialogButtonDirection.HORIZONTAL,
      buttons: [
        { value: '取消', action: () => {} },
        { value: '删除', fontColor: $r('app.color.app_danger'), action: () => this.confirmDelete(course.id) }
      ]
    });
  }

  private beginSemesterEdit(semester: Semester): void {
    if (this.isCampusReadOnly()) { this.statusText = '校方作息为只读，复制课表后即可编辑'; return; }
    this.editingSemesterId = semester.id; this.semesterName = semester.name;
    this.semesterStart = semester.startDate; this.semesterEnd = semester.endDate;
    this.semesterWeeks = String(semester.weekCount);
    this.semesterSections = semester.sectionTimes.map((value) =>
      `${value.index},${value.start},${value.end}`).join(';');
  }

  private submitSemester(): void {
    if (this.isCampusReadOnly()) { this.statusText = '校方作息为只读，请先复制课表'; return; }
    const weeks = Number(this.semesterWeeks);
    const sections = this.parseSectionTimes(this.semesterSections);
    if (this.semesterName.trim().length === 0 || weeks < 1 || weeks > 30 ||
      this.semesterStart.trim().length === 0 || this.semesterEnd.trim().length === 0 || sections.length === 0) {
      this.statusText = '请检查学期日期、周数和节次格式'; return;
    }
    const id = this.editingSemesterId === '__new__' ? 'manual-semester-' + Date.now() : this.editingSemesterId;
    this.saveSemester(new Semester(id, this.semesterName.trim(), this.semesterStart.trim(),
      this.semesterEnd.trim(), weeks, sections.length, sections));
    this.editingSemesterId = '';
  }

  private newSemester(): void {
    if (this.isCampusReadOnly()) { this.statusText = '请先复制校方课表再创建自定义作息'; return; }
    this.editingSemesterId = '__new__'; this.semesterName = ''; this.semesterStart = '';
    this.semesterEnd = ''; this.semesterWeeks = '20';
    this.semesterSections = '1,08:30,09:15;2,09:25,10:10;3,10:30,11:15;4,11:25,12:10';
  }

  private confirmSemesterDelete(semesterId: string): void {
    this.deleteSemester(semesterId);
    if (this.editingSemesterId === semesterId) this.editingSemesterId = '';
  }

  private requestSemesterDelete(semester: Semester): void {
    if (this.isCampusReadOnly()) { this.statusText = '校方学期不可删除'; return; }
    this.getUIContext().showAlertDialog({
      title: '删除学期',
      message: '确定删除“' + semester.name + '”吗？关联课程将一并删除。',
      autoCancel: true,
      buttonDirection: DialogButtonDirection.HORIZONTAL,
      buttons: [
        { value: '取消', action: () => {} },
        { value: '删除', fontColor: $r('app.color.app_danger'),
          action: () => this.confirmSemesterDelete(semester.id) }
      ]
    });
  }

  private parseSectionTimes(raw: string): SectionTime[] {
    const result: SectionTime[] = [];
    raw.split(';').forEach((part: string) => {
      const values = part.trim().split(',');
      const index = Number(values[0]);
      if (values.length === 3 && Number.isInteger(index) && index > 0 && /^\d{2}:\d{2}$/.test(values[1]) &&
        /^\d{2}:\d{2}$/.test(values[2])) {
        result.push(new SectionTime(index, values[1], values[2]));
      }
    });
    return result.sort((a, b) => a.index - b.index);
  }

  private courseSemesterIndex(): number {
    const index = this.activeSemesters().findIndex((value: Semester) => value.id === this.courseSemesterId);
    return index < 0 ? 0 : index;
  }

  private semesterOptions(): SelectOption[] {
    const options: SelectOption[] = [];
    this.activeSemesters().forEach((semester: Semester) => options.push({ value: semester.name }));
    return options;
  }

  private courseSemesterName(): string {
    const semester = this.activeSemesters().find((value: Semester) => value.id === this.courseSemesterId);
    return semester?.name ?? this.activeSemesters()[0]?.name ?? '选择学期';
  }

  private colorValues(): string[] {
    return ['#0A59F7', '#087F5B', '#A35A00', '#7A3DB8', '#B42318'];
  }

  private colorLabels(): string[] {
    return ['西工大蓝', '松石绿', '琥珀橙', '紫罗兰', '警示红'];
  }

  private colorOptions(): SelectOption[] {
    const options: SelectOption[] = [];
    this.colorLabels().forEach((label: string) => options.push({ value: label }));
    return options;
  }

  private colorIndex(): number {
    const index = this.colorValues().indexOf(this.courseColor);
    return index < 0 ? 0 : index;
  }

  private colorLabel(): string {
    return this.colorLabels()[this.colorIndex()];
  }

  private parseWeeks(raw: string): number[] {
    return BusinessRules.parseWeekExpression(raw, 30);
  }

  private compactWeeks(weeks: number[]): string {
    return weeks.length === 0 ? '无周次' : weeks.join(',') + '周';
  }

  private activeTable(): ScheduleTable | null {
    return this.scheduleTables.find((value: ScheduleTable) => value.id === this.activeTableId) ?? null;
  }

  private activeSemesters(): Semester[] {
    const table = this.activeTable();
    return table === null ? [] : this.semesters.filter((value: Semester) => value.id === table.semesterId);
  }

  private isCampusReadOnly(): boolean {
    return this.activeTable()?.source === ScheduleTableSource.CAMPUS;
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
    return this.activeTable()?.name ?? '选择课表';
  }

  private requestTableDelete(): void {
    const table = this.activeTable(); if (table === null || this.isCampusReadOnly()) return;
    this.getUIContext().showAlertDialog({
      title: '删除自定义课表',
      message: '确定删除“' + table.name + '”及其课程和独立作息方案吗？此操作无法撤销。',
      autoCancel: true,
      buttonDirection: DialogButtonDirection.HORIZONTAL,
      buttons: [
        { value: '取消', action: () => {} },
        { value: '删除', fontColor: $r('app.color.app_danger'), action: () => this.deleteTable() }
      ]
    });
  }
}
