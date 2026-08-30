import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { promptAction, window } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';
import { webview } from '@kit.ArkWeb';
import { AppConstants } from '../common/AppConstants';
import { AppRuntime } from '../common/AppRuntime';
import { UpdateService } from '../common/UpdateService';
import { BusinessRules } from '../domain/BusinessRules';
import { AppSettings, Course, ElectricitySnapshot, GradeRecord, Semester, SyncState, SyncTarget,
  ThemeMode } from '../domain/Models';
import { SyncScheduler } from '../sync/SyncScheduler';

class NavItem {
  destination: string;
  label: string;
  icon: string;
  constructor(destination: string, label: string, icon: string) {
    this.destination = destination;
    this.label = label;
    this.icon = icon;
  }
}

@Entry
@Component
struct Index {
  @StorageLink('destination') destination: string = 'home';
  @State widthVp: number = 360;
  @State loading: boolean = true;
  @State syncMessage: string = '尚未同步';
  @State loginVisible: boolean = false;
  @State syncTarget: SyncTarget = SyncTarget.SCHEDULE;
  @State grades: GradeRecord[] = [];
  @State courses: Course[] = [];
  @State semesters: Semester[] = [];
  @State gpa: number | null = null;
  @State electricity: ElectricitySnapshot | null = null;
  @State settings: AppSettings = new AppSettings();
  @State draftCourseName: string = '';
  @State draftTeacher: string = '';
  @State draftLocation: string = '';
  private controller: webview.WebviewController = new webview.WebviewController();
  private collectorSource: string = '';
  private pollCount: number = 0;
  private readonly navItems: NavItem[] = [
    new NavItem('home', '首页', '⌂'), new NavItem('schedule', '课表', '▦'),
    new NavItem('grades', '成绩', 'A'), new NavItem('manage', '管理', '✎'),
    new NavItem('settings', '设置', '⚙')
  ];

  aboutToAppear(): void { this.start(); }

  private async start(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const runtime = await AppRuntime.initialize(context);
    this.settings = await runtime.preferences.loadSettings();
    if (!this.navItems.some((item: NavItem) => item.destination === this.destination)) {
      this.destination = this.settings.startDestination;
    }
    const raw = await context.resourceManager.getRawFileContent('campus_collect.js');
    this.collectorSource = util.TextDecoder.create('utf-8').decodeToString(raw);
    SyncScheduler.apply(this.settings);
    UpdateService.checkDaily(context, runtime.preferences);
    await this.refreshData();
    if (await runtime.preferences.getBoolean('interactive_auth_required', false)) {
      this.syncMessage = '登录状态已失效，请重新认证';
    }
    this.loading = false;
  }

  private async refreshData(): Promise<void> {
    const runtime = AppRuntime.current();
    if (runtime === null) return;
    this.grades = await runtime.database.loadGrades();
    this.courses = await runtime.database.loadCourses();
    this.semesters = await runtime.database.loadSemesters();
    this.gpa = await runtime.database.loadGpa();
    this.electricity = await runtime.database.loadElectricity();
  }

  private beginSync(target: SyncTarget): void {
    this.syncTarget = target;
    this.syncMessage = '请完成校方统一身份认证';
    this.pollCount = 0;
    this.loginVisible = true;
    this.setPrivacy(true);
  }

  private closeLogin(): void {
    this.loginVisible = false;
    this.setPrivacy(false);
  }

  private setPrivacy(enabled: boolean): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    window.getLastWindow(context, (error, mainWindow: window.Window) => {
      if (error.code === 0) {
        mainWindow.setWindowPrivacyMode(enabled);
      }
    });
  }

  private loginUrl(): string {
    return this.syncTarget === SyncTarget.ELECTRICITY ? AppConstants.CARD_LOGIN : AppConstants.EDUCATION_LOGIN;
  }

  private async runCollector(url: string): Promise<void> {
    if (!AppConstants.isAllowedCampusUrl(url) || this.collectorSource.length === 0) return;
    const host = this.syncTarget === SyncTarget.ELECTRICITY ? AppConstants.CARD_HOST : AppConstants.EDUCATION_HOST;
    if (!url.startsWith('https://' + host + '/')) return;
    try {
      const raw = await this.controller.runJavaScript(this.collectorSource.replace('__MODE__', this.syncTarget));
      const runtime = AppRuntime.current();
      if (runtime === null) return;
      const result = await runtime.syncService.acceptCollectorResult(this.syncTarget, raw);
      this.syncMessage = result.message;
      if (result.state === SyncState.RUNNING && this.pollCount < 16) {
        this.pollCount++;
        setTimeout(() => this.runCollector(url), 800);
      } else if (result.state === SyncState.SUCCESS || result.state === SyncState.PARTIAL) {
        await runtime.preferences.setBoolean('interactive_auth_required', false);
        await this.refreshData();
        this.closeLogin();
      }
    } catch (error) {
      this.syncMessage = '安全网页采集失败，请稍后重试';
    }
  }

  private async addManualCourse(): Promise<void> {
    if (this.draftCourseName.trim().length === 0 || this.semesters.length === 0) {
      promptAction.showToast({ message: '请先同步学期并填写课程名称' }); return;
    }
    const course = new Course('manual-' + Date.now(), this.semesters[0].id, this.draftCourseName.trim(), []);
    course.teacher = this.draftTeacher.trim(); course.location = this.draftLocation.trim();
    course.notes = 'HarmonyOS 手动创建';
    const values = this.courses.slice(); values.push(course);
    const runtime = AppRuntime.current();
    if (runtime !== null) {
      await runtime.database.replaceSchedule(this.semesters, values);
      this.draftCourseName = ''; this.draftTeacher = ''; this.draftLocation = '';
      await this.refreshData(); promptAction.showToast({ message: '课程已保存' });
    }
  }

  private async saveSettings(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    await runtime.preferences.saveSettings(this.settings); SyncScheduler.apply(this.settings);
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (this.settings.themeMode === ThemeMode.LIGHT) {
      context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } else if (this.settings.themeMode === ThemeMode.DARK) {
      context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    } else {
      context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    }
    promptAction.showToast({ message: '设置已保存' });
  }

  private async logout(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    await runtime.credentials.clear(); await runtime.database.clearPrivateData();
    await webview.WebCookieManager.clearAllCookies(); await runtime.notifications.cancelAll();
    SyncScheduler.cancelAll(); await this.refreshData();
    this.syncMessage = '已安全退出并清除本地业务数据'; this.destination = 'home';
  }

  private async exportData(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await runtime.backupService.exportToPicker(context);
      promptAction.showToast({ message: '导出完成' });
    } catch (error) {
      promptAction.showToast({ message: '导出已取消或失败' });
    }
  }

  private async importData(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await runtime.backupService.importFromPicker(context);
      this.settings = await runtime.preferences.loadSettings();
      await this.refreshData();
      promptAction.showToast({ message: '导入完成' });
    } catch (error) {
      promptAction.showToast({ message: '导入文件无效，现有数据未修改' });
    }
  }

  private async checkUpdate(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      const message = await UpdateService.checkManual(context, runtime.preferences);
      promptAction.showToast({ message: message });
    } catch (error) {
      promptAction.showToast({ message: '暂时无法连接 AppGallery' });
    }
  }

  @Builder private Header() {
    Row() {
      Column() {
        Text(this.pageTitle()).fontSize(26).fontWeight(FontWeight.Bold)
        Text(this.syncMessage).fontSize(12).fontColor('#77808F').maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (this.loading) { LoadingProgress().width(28).height(28) }
      else { Button('同步').type(ButtonType.Capsule).onClick(() => this.beginSync(this.targetForPage()))
        .accessibilityText('同步当前页面数据') }
    }.width('100%').padding({ left: 20, right: 20, top: 16, bottom: 12 })
  }

  @Builder private NavigationRail() {
    Column() {
      Text('翱翔').fontSize(22).fontWeight(FontWeight.Bold).margin({ top: 24, bottom: 24 })
      ForEach(this.navItems, (item: NavItem) => {
        Column({ space: 4 }) { Text(item.icon).fontSize(24); Text(item.label).fontSize(13) }
          .width(80).height(64).justifyContent(FlexAlign.Center)
          .backgroundColor(this.destination === item.destination ? '#1A0A59F7' : Color.Transparent)
          .borderRadius(16).margin({ bottom: 8 }).onClick(() => this.destination = item.destination)
          .accessibilityText('进入' + item.label)
      })
    }.width(104).height('100%').backgroundColor('#080A59F7')
  }

  @Builder private BottomBar() {
    Row() {
      ForEach(this.navItems, (item: NavItem) => {
        Column({ space: 2 }) {
          Text(item.icon).fontSize(20)
            .fontColor(this.destination === item.destination ? this.settings.themeColor : '#77808F')
          Text(item.label).fontSize(11)
            .fontColor(this.destination === item.destination ? this.settings.themeColor : '#77808F')
        }
          .layoutWeight(1).height(58).justifyContent(FlexAlign.Center)
          .onClick(() => this.destination = item.destination).accessibilityText('进入' + item.label)
      })
    }.width('100%').backgroundColor('#FAFAFC')
  }

  @Builder private PageContent() {
    if (this.destination === 'schedule') { this.SchedulePage() }
    else if (this.destination === 'grades') { this.GradesPage() }
    else if (this.destination === 'manage') { this.ManagePage() }
    else if (this.destination === 'settings') { this.SettingsPage() }
    else { this.HomePage() }
  }

  @Builder private MetricCard(label: string, value: string, hint: string) {
    Column({ space: 8 }) {
      Text(label).fontSize(14).fontColor('#77808F')
      Text(value).fontSize(28).fontWeight(FontWeight.Bold).fontColor(this.settings.themeColor)
      Text(hint).fontSize(12).fontColor('#77808F').maxLines(1)
    }.alignItems(HorizontalAlign.Start).padding(18).height(126)
      .width(this.widthVp >= 840 ? '23%' : this.widthVp >= 600 ? '48%' : '100%')
      .backgroundColor('#FAFAFC').borderRadius(18)
  }

  @Builder private HomePage() {
    Scroll() {
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        this.MetricCard('GPA', this.gpa === null ? '--' : this.gpa.toFixed(3), '以学生画像为准')
        this.MetricCard('课程', String(this.courses.length), '加密本地数据库')
        this.MetricCard('电费余额', this.electricity === null ? '--' : this.electricity.balance.toFixed(2),
          BusinessRules.isElectricitySettlementTime() ? '结算时段暂停查询' : '低于阈值时提醒')
        this.MetricCard('今日课程', String(this.todayCourseCount()), '按当前周次计算')
        Column({ space: 14 }) {
          Text('快速同步').fontSize(20).fontWeight(FontWeight.Bold)
          Row({ space: 12 }) {
            Button('成绩').onClick(() => this.beginSync(SyncTarget.GRADES))
            Button('课表').onClick(() => this.beginSync(SyncTarget.SCHEDULE))
            Button('电费').onClick(() => this.beginSync(SyncTarget.ELECTRICITY))
          }
        }.width('100%').padding(18).backgroundColor('#FAFAFC').borderRadius(18).margin({ top: 14 })
      }.width('100%').padding({ left: 20, right: 20, bottom: 24 })
    }.layoutWeight(1).width('100%')
  }

  @Builder private SchedulePage() {
    Scroll() {
      Column({ space: 10 }) {
        if (this.courses.length === 0) { this.EmptyState('暂无课表', '认证后同步；空课表也是有效结果') }
        ForEach(this.courses, (course: Course) => {
          Row() {
            Column({ space: 5 }) {
              Text(course.name).fontSize(18).fontWeight(FontWeight.Medium)
              Text((course.teacher || '教师待定') + ' · ' + (course.location || '地点待定'))
                .fontSize(13).fontColor('#77808F')
              Text(this.slotSummary(course)).fontSize(12).fontColor(this.settings.themeColor)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text('›').fontSize(28).fontColor('#9AA1AC')
          }.padding(16).width('100%').backgroundColor('#FAFAFC').borderRadius(16)
        }, (course: Course) => course.id)
      }.width('100%').padding({ left: 20, right: 20, bottom: 24 })
    }.layoutWeight(1).width('100%')
  }

  @Builder private GradesPage() {
    Row() {
      Scroll() {
        Column({ space: 10 }) {
          if (this.grades.length === 0) { this.EmptyState('暂无成绩', '失败时保留上一次可用数据') }
          ForEach(this.grades, (grade: GradeRecord) => {
            Row() {
              Column({ space: 4 }) {
                Text(grade.course).fontSize(17).fontWeight(FontWeight.Medium)
                Text(grade.credits.toFixed(1) + ' 学分 · ' + grade.category).fontSize(12).fontColor('#77808F')
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Text(grade.score === null ? '--' : grade.score.toFixed(1)).fontSize(22)
                .fontWeight(FontWeight.Bold).fontColor(this.settings.themeColor)
            }.padding(16).width('100%').backgroundColor('#FAFAFC').borderRadius(16)
          }, (grade: GradeRecord) => grade.id)
        }.width('100%').padding({ left: 20, right: this.widthVp >= 600 ? 10 : 20, bottom: 24 })
      }.layoutWeight(1)
      if (this.widthVp >= 600) {
        Column({ space: 12 }) {
          Text('成绩概览').fontSize(20).fontWeight(FontWeight.Bold)
          Text('GPA ' + (this.gpa === null ? '--' : this.gpa.toFixed(3))).fontSize(30).fontColor(this.settings.themeColor)
          Text('加权成绩 ' + this.weightedText()).fontSize(18)
          Text('共 ' + this.grades.length + ' 门课程').fontSize(14).fontColor('#77808F')
        }.alignItems(HorizontalAlign.Start).width(this.widthVp >= 840 ? 320 : 240).padding(20)
          .margin({ right: 20 }).backgroundColor('#FAFAFC').borderRadius(18)
      }
    }.layoutWeight(1).width('100%').alignItems(VerticalAlign.Top)
  }

  @Builder private ManagePage() {
    Scroll() {
      Column({ space: 14 }) {
        Text('手动添加课程').fontSize(20).fontWeight(FontWeight.Bold).width('100%')
        TextInput({ text: this.draftCourseName, placeholder: '课程名称' })
          .onChange((value: string) => this.draftCourseName = value).accessibilityText('课程名称')
        TextInput({ text: this.draftTeacher, placeholder: '教师' })
          .onChange((value: string) => this.draftTeacher = value).accessibilityText('教师')
        TextInput({ text: this.draftLocation, placeholder: '地点' })
          .onChange((value: string) => this.draftLocation = value).accessibilityText('上课地点')
        Button('保存课程').width(this.widthVp >= 600 ? 220 : '100%').onClick(() => this.addManualCourse())
        Divider().margin({ top: 8, bottom: 8 })
        Text('学期与数据').fontSize(20).fontWeight(FontWeight.Bold).width('100%')
        ForEach(this.semesters, (semester: Semester) => {
          Row() {
            Column({ space: 4 }) {
              Text(semester.name).fontSize(17)
              Text(semester.startDate + ' — ' + semester.endDate).fontSize(12).fontColor('#77808F')
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text(String(semester.weekCount) + ' 周').fontColor(this.settings.themeColor)
          }.width('100%').padding(16).backgroundColor('#FAFAFC').borderRadius(14)
        }, (semester: Semester) => semester.id)
        Row({ space: 12 }) {
          Button('导入 JSON').type(ButtonType.Normal).layoutWeight(1).onClick(() => this.importData())
          Button('导出 JSON').type(ButtonType.Normal).layoutWeight(1).onClick(() => this.exportData())
        }.width('100%')
        Text('导出仅包含课表、学期和外观；成绩、电费、账号与 Cookie 永不导出。')
          .fontSize(13).fontColor('#77808F').width('100%')
      }.alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20, bottom: 28 }).width('100%')
    }.layoutWeight(1).width('100%')
  }

  @Builder private SettingsPage() {
    Scroll() {
      Column({ space: 16 }) {
        this.SettingToggle('成绩变化通知', this.settings.gradeNotifications,
          (value: boolean) => this.settings.gradeNotifications = value)
        this.SettingToggle('课表变化通知', this.settings.scheduleNotifications,
          (value: boolean) => this.settings.scheduleNotifications = value)
        this.SettingToggle('电费不足通知', this.settings.electricityNotifications,
          (value: boolean) => this.settings.electricityNotifications = value)
        Row() {
          Text('后台刷新周期').layoutWeight(1)
          Button(String(this.settings.gradeIntervalHours) + ' 小时').type(ButtonType.Normal)
            .onClick(() => this.settings.gradeIntervalHours = this.nextInterval(this.settings.gradeIntervalHours))
        }.width('100%').padding(16).backgroundColor('#FAFAFC').borderRadius(14)
        Row({ space: 8 }) {
          Text('主题').layoutWeight(1)
          Button('跟随').type(ButtonType.Normal).onClick(() => this.settings.themeMode = ThemeMode.SYSTEM)
          Button('浅色').type(ButtonType.Normal).onClick(() => this.settings.themeMode = ThemeMode.LIGHT)
          Button('深色').type(ButtonType.Normal).onClick(() => this.settings.themeMode = ThemeMode.DARK)
        }.width('100%').padding(16).backgroundColor('#FAFAFC').borderRadius(14)
        Button('保存设置').width('100%').onClick(() => this.saveSettings())
        Button('重新认证').width('100%').type(ButtonType.Normal).onClick(() => this.beginSync(SyncTarget.SCHEDULE))
        Button('检查更新').width('100%').type(ButtonType.Normal).onClick(() => this.checkUpdate())
        Button('安全退出并清除数据').width('100%').type(ButtonType.Normal).fontColor('#C62828')
          .onClick(() => this.logout())
        Text('后台任务由系统择机执行，最短周期 2 小时，不承诺精确时刻。')
          .fontSize(12).fontColor('#77808F').width('100%')
      }.padding({ left: 20, right: 20, bottom: 28 }).width('100%')
    }.layoutWeight(1).width('100%')
  }

  @Builder private SettingToggle(label: string, value: boolean, change: (value: boolean) => void) {
    Row() { Text(label).layoutWeight(1); Toggle({ type: ToggleType.Switch, isOn: value }).onChange(change) }
      .width('100%').padding(16).backgroundColor('#FAFAFC').borderRadius(14)
  }

  @Builder private EmptyState(title: string, text: string) {
    Column({ space: 8 }) {
      Text(title).fontSize(20).fontWeight(FontWeight.Bold)
      Text(text).fontSize(13).fontColor('#77808F').textAlign(TextAlign.Center)
    }.width('100%').padding(28).backgroundColor('#FAFAFC').borderRadius(18)
  }

  @Builder private LoginLayer() {
    Column() {
      Row() {
        Column() {
          Text('校方安全认证').fontSize(20).fontWeight(FontWeight.Bold)
          Text('仅允许西工大认证、教务和一卡通域名').fontSize(12).fontColor('#77808F')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Button('关闭').type(ButtonType.Normal).onClick(() => this.closeLogin())
      }.padding(14).width('100%')
      Web({ src: this.loginUrl(), controller: this.controller })
        .javaScriptAccess(true).domStorageAccess(true).onlineImageAccess(false)
        .onLoadIntercept((event) => !AppConstants.isAllowedCampusUrl(event.data.getRequestUrl()))
        .onSslErrorEventReceive((event) => event.handler.handleCancel(true))
        .onPageEnd((event) => this.runCollector(event.url)).layoutWeight(1).width('100%')
      Text(this.syncMessage).fontSize(12).padding(10).width('100%').textAlign(TextAlign.Center)
    }.width(this.widthVp >= 840 ? 760 : '100%').height(this.widthVp >= 600 ? '88%' : '100%')
      .backgroundColor(Color.White).borderRadius(this.widthVp >= 600 ? 22 : 0)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.widthVp >= 840) {
        Row() { this.NavigationRail(); Column() { this.Header(); this.PageContent() }.layoutWeight(1).height('100%') }
          .width('100%').height('100%')
      } else {
        Column() { this.Header(); this.PageContent(); this.BottomBar() }.width('100%').height('100%')
      }
      if (this.loginVisible) {
        Column() { this.LoginLayer() }.justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
          .width('100%').height('100%').backgroundColor('#66000000')
      }
    }.width('100%').height('100%').backgroundColor('#F4F5F7')
      .onAreaChange((oldValue, newValue) => this.widthVp = Number(newValue.width))
  }

  private pageTitle(): string {
    const item = this.navItems.find((value: NavItem) => value.destination === this.destination);
    return item === undefined ? '首页' : item.label;
  }
  private targetForPage(): SyncTarget {
    if (this.destination === 'grades') return SyncTarget.GRADES;
    if (this.destination === 'schedule' || this.destination === 'manage') return SyncTarget.SCHEDULE;
    return SyncTarget.ELECTRICITY;
  }
  private todayCourseCount(): number {
    if (this.semesters.length === 0) return 0;
    return BusinessRules.coursesForDate(this.courses, this.semesters[0], new Date()).length;
  }
  private slotSummary(course: Course): string {
    if (course.slots.length === 0) return '尚未设置上课时间';
    const slot = course.slots[0];
    return '周' + slot.dayOfWeek + ' · 第 ' + slot.startSection + '–' + slot.endSection + ' 节 · ' +
      BusinessRules.compactWeeks(slot.weekIndexes);
  }
  private nextInterval(value: number): number {
    const values: number[] = [2, 4, 8, 12, 24];
    const index = values.indexOf(value); return values[(index + 1) % values.length];
  }
  private weightedText(): string {
    const value = BusinessRules.weightedScore(this.grades);
    return value === null ? '--' : value.toFixed(2);
  }
}
