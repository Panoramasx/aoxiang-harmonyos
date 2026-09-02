import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { SymbolGlyphModifier, window } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';
import { webview } from '@kit.ArkWeb';
import { DividerMode, HdsAnimationMode, HdsNavDestination, HdsNavigation, HdsTabs, HdsTabsController,
  hdsMaterial } from '@kit.UIDesignKit';
import { AppConstants } from '../common/AppConstants';
import { AppRuntime } from '../common/AppRuntime';
import { AppTheme } from '../common/AppTheme';
import { UpdateService } from '../common/UpdateService';
import { BusinessRules } from '../domain/BusinessRules';
import { AppSettings, AuthState, CampusCredentials, CollectorEnvelope, CollectorMode, CollectorPhase, Course,
  ElectricitySnapshot, GradeRecord, ScheduleTable, ScheduleTableSource, Semester, SyncState, SyncTarget,
  SyncTargetResult, ThemeMode, TimeScheme } from
  '../domain/Models';
import { CollectorProtocol } from '../sync/CollectorProtocol';
import { SyncScheduler } from '../sync/SyncScheduler';
import { AuthenticationPolicy } from '../security/AuthenticationPolicy';
import { GradesPage } from './GradesPage';
import { HomePage } from './HomePage';
import { ScheduleManagerPage } from './ManagePage';
import { SchedulePage } from './SchedulePage';
import { SettingsPage } from './SettingsPage';
import { CardUpdateService } from '../widgets/CardUpdateService';
import { AppTopNavigation } from '../components/AppTopNavigation';
import { IcsExportService } from '../data/IcsExportService';

class NavItem {
  index: number;
  destination: string;
  label: string;
  icon: Resource;
  constructor(index: number, destination: string, label: string, icon: Resource) {
    this.index = index; this.destination = destination; this.label = label; this.icon = icon;
  }
}

@Entry
@Component
struct Index {
  @StorageLink('destination') destination: string = 'home';
  @StorageLink('semesterId') deepSemesterId: string = '';
  @StorageLink('courseId') deepCourseId: string = '';
  @StorageProp('windowWidthVp') widthVp: number = 360;
  @StorageProp('statusBarHeightVp') statusBarHeightVp: number = 0;
  @StorageProp('navigationIndicatorHeightVp') navigationIndicatorHeightVp: number = 0;
  @StorageLink('foregroundRevision') @Watch('onForegroundRevision') foregroundRevision: number = 0;
  @State loading: boolean = true;
  @State syncing: boolean = false;
  @State syncMessage: string = '尚未同步';
  @State loginVisible: boolean = false;
  @State syncTarget: SyncTarget = SyncTarget.SCHEDULE;
  @State grades: GradeRecord[] = [];
  @State courses: Course[] = [];
  @State allCourses: Course[] = [];
  @State semesters: Semester[] = [];
  @State scheduleTables: ScheduleTable[] = [];
  @State timeSchemes: TimeScheme[] = [];
  @State activeScheduleTableId: string = '';
  @State gpa: number | null = null;
  @State electricity: ElectricitySnapshot | null = null;
  // Keep the card-facing value primitive so ArkUI observes refreshes after a sync.
  @State electricityBalance: number | null = null;
  @State settings: AppSettings = new AppSettings();
  @State tabBarHidden: boolean = false;
  @State currentIndex: number = 0;
  private controller: webview.WebviewController = new webview.WebviewController();
  private collectorApiSource: string = '';
  private collectorPageSource: string = '';
  private collectorSessionId: string = '';
  private pollCount: number = 0;
  private collectorGeneration: number = 0;
  private navigationCooldownUntil: number = 0;
  private collectorEvaluationInFlight: boolean = false;
  private authValidated: boolean = false;
  private credentialSubmittedAt: number = 0;
  private currentWebUrl: string = '';
  private syncQueue: SyncTarget[] = [];
  private syncTargetResults: SyncTargetResult[] = [];
  private batchSyncMode: boolean = false;
  private pendingCredentials: CampusCredentials | null = null;
  private pendingRemember: boolean = false;
  private tabsController: HdsTabsController = new HdsTabsController();
  private navPathStack: NavPathStack = new NavPathStack();
  private homeScroller: Scroller = new Scroller();
  private scheduleScroller: Scroller = new Scroller();
  private gradesScroller: Scroller = new Scroller();
  private managerScroller: Scroller = new Scroller();
  private settingsScroller: Scroller = new Scroller();
  private openLegacyManager: boolean = false;
  private readonly navItems: NavItem[] = [
    new NavItem(0, 'home', '首页', $r('sys.symbol.house_fill')),
    new NavItem(1, 'schedule', '课表', $r('sys.symbol.calendar')),
    new NavItem(2, 'grades', '成绩', $r('sys.symbol.archivebox_fill')),
    new NavItem(3, 'settings', '设置', $r('sys.symbol.gearshape'))
  ];

  aboutToAppear(): void {
    this.bindTabScrollers();
    this.start();
  }

  private async start(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const runtime = await AppRuntime.initialize(context);
    this.settings = await runtime.preferences.loadSettings();
    this.openLegacyManager = this.destination === 'manage' || this.destination === 'scheduleManager';
    if (this.openLegacyManager) this.destination = 'schedule';
    if (this.settings.startDestination === 'manage') {
      this.settings.startDestination = 'schedule';
      await runtime.preferences.saveSettings(this.settings);
    }
    if (!this.navItems.some((item: NavItem) => item.destination === this.destination)) {
      this.destination = this.settings.startDestination;
    }
    const apiRaw = await context.resourceManager.getRawFileContent('api_collect.js');
    const pageRaw = await context.resourceManager.getRawFileContent('page_collect.js');
    this.collectorApiSource = util.TextDecoder.create('utf-8').decodeToString(apiRaw);
    this.collectorPageSource = util.TextDecoder.create('utf-8').decodeToString(pageRaw);
    this.currentIndex = this.indexForDestination(this.destination);
    SyncScheduler.apply(this.settings); UpdateService.checkDaily(context, runtime.preferences);
    await this.refreshData();
    await this.restoreSyncMessage();
    this.validateDeepLink();
    if (await runtime.preferences.getBoolean('interactive_auth_required', false)) {
      const pendingTarget = await runtime.preferences.getString('interactive_auth_target', '');
      if (pendingTarget === SyncTarget.ELECTRICITY) {
        await runtime.preferences.setBoolean('interactive_auth_required', false);
        await runtime.preferences.setBoolean('foreground_electricity_pending', false);
        this.syncMessage = '一卡通会话需要重新认证';
      } else {
        this.syncMessage = '登录状态已失效，请重新认证';
      }
    }
    this.loading = false;
    if (this.openLegacyManager) {
      this.openLegacyManager = false;
      this.openScheduleManager();
    }
    if (await runtime.preferences.getBoolean('foreground_electricity_pending', false) &&
      !BusinessRules.isElectricitySettlementTime()) {
      this.beginSync(SyncTarget.ELECTRICITY);
    }
  }

  private async refreshData(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    // Read a complete database snapshot before publishing any UI state. There
    // are await boundaries between RDB calls; assigning earlier would expose
    // mixed generations (for example new courses with old semesters).
    const grades = await runtime.database.loadGrades();
    const allCourses = await runtime.database.loadCourses();
    const semesters = await runtime.database.loadSemesters();
    const scheduleTables = await runtime.database.loadScheduleTables();
    const timeSchemes = await runtime.database.loadTimeSchemes();
    let activeTableId = this.settings.activeScheduleTableId;
    if (!scheduleTables.some((value: ScheduleTable) => value.id === activeTableId)) {
      const preferred = scheduleTables.find((value: ScheduleTable) => value.source === ScheduleTableSource.CAMPUS) ??
        scheduleTables[0];
      activeTableId = preferred?.id ?? '';
      if (this.settings.activeScheduleTableId !== activeTableId) {
        this.settings.activeScheduleTableId = activeTableId;
        await runtime.preferences.saveSettings(this.settings);
      }
    }
    const courses = activeTableId.length === 0 ? allCourses :
      allCourses.filter((course: Course) => course.tableId === activeTableId);
    const storedGpa = await runtime.database.loadGpa();
    // Older installs may contain valid point values but no portrait metric.
    // Reconstruct the display value locally without overwriting the database.
    const gpa = storedGpa ?? BusinessRules.gpaFromGrades(grades);
    const electricity = await runtime.database.loadElectricity();
    this.grades = grades;
    this.allCourses = allCourses;
    this.courses = courses;
    this.semesters = semesters;
    this.scheduleTables = scheduleTables;
    this.timeSchemes = timeSchemes;
    this.activeScheduleTableId = activeTableId;
    this.gpa = gpa;
    this.electricity = electricity;
    this.electricityBalance = electricity === null ? null : electricity.balance;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    CardUpdateService.updateAll(context).catch(() => {});
  }

  private async selectScheduleTable(tableId: string): Promise<void> {
    if (!this.scheduleTables.some((value: ScheduleTable) => value.id === tableId)) return;
    this.settings.activeScheduleTableId = tableId;
    this.activeScheduleTableId = tableId;
    const table = this.scheduleTables.find((value: ScheduleTable) => value.id === tableId);
    if (table !== undefined) this.deepSemesterId = table.semesterId;
    const runtime = AppRuntime.current(); if (runtime === null) return;
    await runtime.preferences.saveSettings(this.settings);
    await this.refreshData();
    this.deepCourseId = '';
    this.syncMessage = '已切换课表';
  }

  private async cloneActiveSchedule(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null || this.activeScheduleTableId.length === 0) return;
    const source = this.scheduleTables.find((value: ScheduleTable) => value.id === this.activeScheduleTableId);
    if (source === undefined) return;
    const tableId = await runtime.database.cloneAsCustom(source.id, source.name + '（自定义）');
    await this.refreshData();
    await this.selectScheduleTable(tableId);
    this.syncMessage = '已复制为可编辑的自定义课表';
  }

  private async deleteActiveSchedule(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null || this.activeScheduleTableId.length === 0) return;
    await runtime.database.deleteCustomTable(this.activeScheduleTableId);
    this.settings.activeScheduleTableId = '';
    await runtime.preferences.saveSettings(this.settings);
    await this.refreshData();
    this.syncMessage = '自定义课表已删除';
  }

  private async renameActiveSchedule(name: string): Promise<void> {
    const table = this.activeScheduleTable();
    if (table === null || table.source === ScheduleTableSource.CAMPUS || name.trim().length === 0) {
      this.syncMessage = '校方课表不可重命名'; return;
    }
    table.name = name.trim();
    table.updatedAt = Date.now();
    await this.saveActiveCustomSchedule(this.courses);
    await this.refreshData();
    this.syncMessage = '课表已重命名';
  }

  private async exportActiveIcs(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null || this.activeScheduleTableId.length === 0) return;
    const snapshot = await runtime.database.loadScheduleSnapshot(this.activeScheduleTableId);
    if (snapshot === null) { this.syncMessage = '当前课表数据不完整，无法导出'; return; }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await IcsExportService.exportSnapshot(context, snapshot);
    this.syncMessage = 'ICS 日历已导出';
  }

  private onForegroundRevision(): void {
    if (this.loading) return;
    this.refreshData().then(() => this.restoreSyncMessage()).catch(() => {});
  }

  private async restoreSyncMessage(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const targets: SyncTarget[] = [SyncTarget.GRADES, SyncTarget.SCHEDULE, SyncTarget.ELECTRICITY];
    const values: string[] = [];
    let hasSavedState = false;
    for (let i = 0; i < targets.length; i++) {
      const raw = await runtime.preferences.getString('last_sync_state_' + targets[i], '');
      if (raw.length > 0) {
        hasSavedState = true;
        const savedState = raw as SyncState;
        if ((savedState === SyncState.SUCCESS || savedState === SyncState.PARTIAL) &&
          !this.hasLocalData(targets[i])) {
          values.push(`${this.targetLabel(targets[i])}无有效数据`);
        } else {
          values.push(`${this.targetLabel(targets[i])}${this.syncStateLabel(savedState)}`);
        }
      } else if (this.hasLocalData(targets[i])) {
        values.push(`${this.targetLabel(targets[i])}已有数据`);
      } else {
        values.push(`${this.targetLabel(targets[i])}未同步`);
      }
    }
    if (hasSavedState || this.grades.length > 0 || this.courses.length > 0 || this.electricity !== null) {
      this.syncMessage = values.join(' · ');
    }
  }

  private hasLocalData(target: SyncTarget): boolean {
    if (target === SyncTarget.GRADES) return this.grades.length > 0 || this.gpa !== null;
    if (target === SyncTarget.SCHEDULE) return this.courses.length > 0 || this.semesters.length > 0;
    if (target === SyncTarget.ELECTRICITY) return this.electricityBalance !== null;
    return false;
  }

  private validateDeepLink(): void {
    const semesterValid = this.deepSemesterId.length === 0 ||
      this.semesters.some((value: Semester) => value.id === this.deepSemesterId);
    const courseValid = this.deepCourseId.length === 0 ||
      this.courses.some((value: Course) => value.id === this.deepCourseId);
    if (!semesterValid || !courseValid) {
      this.destination = 'home'; this.deepSemesterId = ''; this.deepCourseId = '';
      this.syncMessage = '跳转目标已失效，已安全返回首页';
    }
  }

  private async beginSync(target: SyncTarget): Promise<void> {
    const runtime = AppRuntime.current();
    const firstAuthentication = runtime === null ? true : await runtime.auth.state() !== AuthState.AUTHENTICATED;
    this.syncQueue = target === SyncTarget.ALL || firstAuthentication && target !== SyncTarget.ELECTRICITY ?
      [SyncTarget.GRADES, SyncTarget.SCHEDULE, SyncTarget.ELECTRICITY] : [target];
    this.batchSyncMode = this.syncQueue.length > 1;
    this.syncTargetResults = [];
    this.authValidated = !firstAuthentication;
    this.credentialSubmittedAt = 0;
    this.collectorGeneration++;
    this.startNextTarget();
  }

  private closeLogin(): void {
    this.collectorGeneration++;
    this.loginVisible = false; this.syncing = false; this.collectorEvaluationInFlight = false;
    this.syncQueue = []; this.batchSyncMode = false; this.pendingCredentials = null; this.pendingRemember = false;
    this.setPrivacy(false);
  }

  private startNextTarget(): void {
    this.collectorGeneration++;
    this.collectorEvaluationInFlight = false;
    if (this.syncQueue.length === 0) {
      this.finishSyncQueue(); return;
    }
    this.syncTarget = this.syncQueue.shift() as SyncTarget;
    this.syncMessage = this.authValidated ? `正在同步${this.targetLabel(this.syncTarget)}` :
      '请完成校方统一身份认证';
    this.pollCount = 0; this.navigationCooldownUntil = 0;
    this.collectorSessionId = String(Date.now()) + '-' + String(this.collectorGeneration);
    this.loginVisible = true; this.syncing = true; this.setPrivacy(true);
    if (this.currentWebUrl.length > 0) {
      try { this.controller.loadUrl(this.loginUrl()); } catch (error) { this.currentWebUrl = ''; }
    }
  }

  private async finishSyncQueue(): Promise<void> {
    await this.commitPendingCredentials();
    await this.refreshData();
    // Report the persisted result, not only the collector's HTTP status. This
    // prevents a successful-but-empty response from looking like usable data.
    const resultText = this.syncTargetResults.map((value: SyncTargetResult) => {
      const persisted = value.state === SyncState.SUCCESS || value.state === SyncState.PARTIAL;
      return `${this.targetLabel(value.target)}${persisted && !this.hasLocalData(value.target) ? '无有效数据' :
        this.syncStateLabel(value.state)}`;
    });
    this.syncMessage = this.batchSyncMode ? resultText.join(' · ') :
      (resultText.length > 0 ? resultText[0] : '同步完成');
    this.closeLogin();
  }

  private setPrivacy(enabled: boolean): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    window.getLastWindow(context, (error, mainWindow: window.Window) => {
      if (error.code === 0) mainWindow.setWindowPrivacyMode(enabled);
    });
  }

  private loginUrl(): string {
    return this.syncTarget === SyncTarget.ELECTRICITY ? AppConstants.CARD_LOGIN : AppConstants.EDUCATION_LOGIN;
  }

  private async pageEnded(url: string): Promise<void> {
    if (!AppConstants.isAllowedCampusUrl(url)) return;
    if (this.currentWebUrl.startsWith('https://' + AppConstants.AUTH_HOST + '/') &&
      url.startsWith('https://' + AppConstants.EDUCATION_HOST + '/student/sso-login')) {
      this.credentialSubmittedAt = Date.now();
    }
    this.currentWebUrl = url;
    await this.tryAutofill(url);
    await this.runCollector(url, this.collectorGeneration);
  }

  private async tryAutofill(url: string): Promise<void> {
    if (!url.startsWith('https://' + AppConstants.AUTH_HOST + '/')) return;
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const settings = await runtime.preferences.loadSettings();
    let credentials = this.pendingCredentials;
    if (credentials === null && settings.rememberAccount) credentials = await runtime.credentials.load();
    if (credentials === null) return;
    const username = JSON.stringify(credentials.username); const password = JSON.stringify(credentials.password);
    const script = '(function(){const u=document.querySelector("#username,input[name=username],input[name=account]");' +
      'const p=document.querySelector("#password,input[name=password],input[type=password]");' +
      'if(u){u.value=' + username + ';u.dispatchEvent(new Event("input",{bubbles:true}));}' +
      'if(p){p.value=' + password + ';p.dispatchEvent(new Event("input",{bubbles:true}));}' +
      'return Boolean(u&&p);})()';
    try {
      const filled = await this.controller.runJavaScript(script);
      if (filled === 'true') this.syncMessage = '已安全填充账号，请检查并完成验证码或登录';
    } catch (error) { this.syncMessage = '请在校方页面手动输入账号并完成验证'; }
  }

  private async runCollector(url: string, generation: number): Promise<void> {
    if (generation !== this.collectorGeneration || this.collectorEvaluationInFlight ||
      !AppConstants.isAllowedCampusUrl(url) || this.collectorApiSource.length === 0 ||
      this.collectorPageSource.length === 0) return;
    const host = this.syncTarget === SyncTarget.ELECTRICITY ? AppConstants.CARD_HOST : AppConstants.EDUCATION_HOST;
    if (!url.startsWith('https://' + host + '/') && !url.startsWith('https://' + AppConstants.AUTH_HOST + '/')) return;
    this.syncing = true; this.collectorEvaluationInFlight = true;
    try {
      if (!this.authValidated && url.startsWith('https://' + AppConstants.EDUCATION_HOST + '/')) {
        const validationRaw = await this.controller.runJavaScript(this.collectorSource(
          this.collectorPageSource, CollectorMode.VALIDATE));
        const validation = CollectorProtocol.decode(validationRaw, CollectorMode.VALIDATE, this.collectorSessionId);
        if (validation.phase === CollectorPhase.CREDENTIALS_VALID) {
          const runtime = AppRuntime.current();
          if (runtime !== null) await runtime.auth.markAuthenticated(url);
          this.authValidated = true;
          await this.commitPendingCredentials();
        }
      }
      let raw = await this.controller.runJavaScript(this.collectorSource(this.collectorApiSource,
        this.syncTarget as string));
      let envelope = CollectorProtocol.decode(raw, this.syncTarget, this.collectorSessionId);
      if (envelope.phase === CollectorPhase.API_UNAVAILABLE ||
        envelope.phase === CollectorPhase.TARGET_ERROR && envelope.recoverable) {
        raw = await this.controller.runJavaScript(this.collectorSource(this.collectorPageSource,
          this.syncTarget as string));
        envelope = CollectorProtocol.decode(raw, this.syncTarget, this.collectorSessionId);
      }
      const runtime = AppRuntime.current(); if (runtime === null) return;
      if (AuthenticationPolicy.isExplicitCredentialError(envelope.phase)) {
        const failures = await runtime.auth.recordCredentialFailure();
        if (failures >= 2) {
          this.pendingCredentials = null; this.pendingRemember = false;
          envelope.message = '账号验证连续失败，请检查账号、密码或验证码后手动重试';
        }
      }
      if (AuthenticationPolicy.shouldWaitForCredentialRedirect(envelope.phase, this.credentialSubmittedAt)) {
        envelope.authState = AuthState.VERIFYING; envelope.recoverable = true;
      }
      raw = JSON.stringify(envelope);
      const result = await runtime.syncService.acceptCollectorResult(this.syncTarget, raw, this.collectorSessionId);
      this.syncMessage = result.message;
      if (envelope.phase === CollectorPhase.CLICKED) {
        this.navigationCooldownUntil = Date.now() + AppConstants.NAVIGATION_CLICK_COOLDOWN_MS;
      } else if (envelope.phase === CollectorPhase.PAGE) {
        this.navigationCooldownUntil = Date.now() + AppConstants.NAVIGATION_PAGE_COOLDOWN_MS;
      }
      if (result.state === SyncState.RUNNING) {
        if (this.pollCount < AppConstants.COLLECTOR_MAX_ATTEMPTS) {
          this.pollCount++;
          setTimeout(() => this.runCollector(this.currentWebUrl, generation), AppConstants.COLLECTOR_POLL_INTERVAL_MS);
        } else {
          await this.continueAfterFailure(SyncState.NETWORK_ERROR, '自动采集超时，请稍后重试');
        }
      } else if (result.state === SyncState.SUCCESS || result.state === SyncState.PARTIAL) {
        this.syncTargetResults.push(new SyncTargetResult(this.syncTarget, result.state, result.message));
        await this.refreshData(); this.startNextTarget();
      } else if (result.state === SyncState.AUTH_REQUIRED || result.state === SyncState.RISK_CONTROLLED) {
        this.syncing = false;
      } else {
        await this.continueAfterFailure(result.state, result.message);
      }
    } catch (error) {
      const message = this.pollCount >= AppConstants.COLLECTOR_MAX_ATTEMPTS ?
        '自动采集超时，请稍后重试' : '安全网页采集失败，请检查网络后重试';
      await this.continueAfterFailure(SyncState.NETWORK_ERROR, message);
    } finally {
      this.collectorEvaluationInFlight = false;
    }
  }

  private async continueAfterFailure(state: SyncState, message: string): Promise<void> {
    this.syncMessage = message;
    this.syncTargetResults.push(new SyncTargetResult(this.syncTarget, state, message));
    if (this.syncQueue.length > 0) {
      this.startNextTarget();
    } else {
      await this.finishSyncQueue();
    }
  }

  private collectorSource(source: string, mode: string): string {
    return source.replace('__MODE__', mode)
      .replace('__PROTOCOL_VERSION__', String(AppConstants.COLLECTOR_PROTOCOL_VERSION))
      .replace('__SESSION__', this.collectorSessionId)
      .replace('__ALLOW_NAV__', String(Date.now() >= this.navigationCooldownUntil));
  }

  private async saveCourse(course: Course): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const table = this.activeScheduleTable();
    if (table === null || table.source === ScheduleTableSource.CAMPUS) {
      this.syncMessage = '校方课表为只读，请先复制为自定义课表'; return;
    }
    course.tableId = table.id;
    const values = this.courses.filter((item: Course) => item.id !== course.id); values.push(course);
    await this.saveActiveCustomSchedule(values); await this.refreshData();
    this.syncMessage = '课程已保存';
  }

  private async deleteCourse(courseId: string): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    if (this.activeScheduleTable()?.source === ScheduleTableSource.CAMPUS) {
      this.syncMessage = '校方课表为只读，请先复制为自定义课表'; return;
    }
    await this.saveActiveCustomSchedule(this.courses.filter((course: Course) => course.id !== courseId));
    await this.refreshData(); this.syncMessage = '课程已删除';
  }

  private async saveSemester(semester: Semester): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    if (this.activeScheduleTable()?.source === ScheduleTableSource.CAMPUS) {
      this.syncMessage = '校方课表为只读，请先复制为自定义课表'; return;
    }
    await this.saveActiveCustomSchedule(this.courses, semester); await this.refreshData();
    this.syncMessage = '学期已保存';
  }

  private async deleteSemester(semesterId: string): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const table = this.activeScheduleTable();
    if (table === null || table.source === ScheduleTableSource.CAMPUS || table.semesterId !== semesterId) {
      this.syncMessage = '只能删除当前自定义课表'; return;
    }
    await this.deleteActiveSchedule();
  }

  private activeScheduleTable(): ScheduleTable | null {
    return this.scheduleTables.find((value: ScheduleTable) => value.id === this.activeScheduleTableId) ?? null;
  }

  private activeTimeScheme(): TimeScheme | null {
    const table = this.activeScheduleTable();
    if (table === null) return null;
    return this.timeSchemes.find((value: TimeScheme) => value.id === table.timeSchemeId) ?? null;
  }

  private activeSemester(): Semester | null {
    const table = this.activeScheduleTable();
    if (table === null) return null;
    return this.semesters.find((value: Semester) => value.id === table.semesterId) ?? null;
  }

  private async saveActiveCustomSchedule(courses: Course[], semesterOverride?: Semester): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const table = this.activeScheduleTable();
    const semester = semesterOverride ?? this.activeSemester();
    const scheme = this.activeTimeScheme();
    if (table === null || semester === null || scheme === null || table.source === ScheduleTableSource.CAMPUS) {
      throw new Error('Current schedule is not editable');
    }
    if (semesterOverride !== undefined && semesterOverride.sectionTimes.length > 0) {
      scheme.items = semesterOverride.sectionTimes;
      scheme.updatedAt = Date.now();
    }
    courses.forEach((course: Course) => {
      course.tableId = table.id;
      course.semesterId = semester.id;
    });
    await runtime.database.saveCustomTable(table, semester, scheme, courses);
  }

  private async saveCredentials(credentials: CampusCredentials, remember: boolean): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    if (!remember) {
      await runtime.auth.remember(credentials, false); this.settings.rememberAccount = false;
      await runtime.preferences.saveSettings(this.settings); this.syncMessage = '已关闭账号保存并清除本机密文';
      return;
    }
    this.pendingCredentials = credentials; this.pendingRemember = true;
    this.syncMessage = '请先完成校方验证，验证成功后再安全保存';
    await this.beginSync(SyncTarget.ALL);
  }

  private async commitPendingCredentials(): Promise<void> {
    if (this.pendingCredentials === null) return;
    const runtime = AppRuntime.current(); if (runtime === null) return;
    await runtime.auth.remember(this.pendingCredentials, this.pendingRemember);
    this.settings.rememberAccount = this.pendingRemember;
    await runtime.preferences.saveSettings(this.settings);
    this.pendingCredentials = null; this.pendingRemember = false;
  }

  private async saveSettings(settings: AppSettings): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    this.settings = settings; await runtime.preferences.saveSettings(settings); SyncScheduler.apply(settings);
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    let notificationsEnabled = true;
    if (settings.gradeNotifications || settings.scheduleNotifications || settings.electricityNotifications) {
      notificationsEnabled = await runtime.notifications.requestEnable(context);
    }
    if (settings.themeMode === ThemeMode.LIGHT) {
      context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } else if (settings.themeMode === ThemeMode.DARK) {
      context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    } else {
      context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    }
    this.syncMessage = notificationsEnabled ? '设置已保存' : '通知权限未开启，可在系统设置中授权';
  }

  private async logout(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    await runtime.auth.clear(); await runtime.database.clearPrivateData(); await runtime.notifications.cancelAll();
    SyncScheduler.cancelAll(); await this.refreshData(); this.settings.rememberAccount = false;
    this.syncMessage = '已安全退出并清除本地业务数据'; this.destination = 'home';
  }

  private async exportData(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try { await runtime.backupService.exportToPicker(context); this.syncMessage = '导出完成'; }
    catch (error) { this.syncMessage = '导出已取消或失败'; }
  }

  private async importData(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await runtime.backupService.importFromPicker(context); this.settings = await runtime.preferences.loadSettings();
      await this.refreshData(); this.syncMessage = '导入完成';
    } catch (error) { this.syncMessage = '导入文件无效，现有数据未修改'; }
  }

  private async checkUpdate(): Promise<void> {
    const runtime = AppRuntime.current(); if (runtime === null) return;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try { this.syncMessage = await UpdateService.checkManual(context, runtime.preferences); }
    catch (error) { this.syncMessage = '当前无法连接 AppGallery，稍后可重试'; }
  }

  @Builder private Header(title: string, target: SyncTarget, managerAction: boolean = false) {
    AppTopNavigation({ title: title, status: this.syncMessage, widthVp: this.widthVp,
      statusBarHeightVp: this.statusBarHeightVp, busy: this.loading || this.syncing,
      secondaryActionLabel: managerAction ? '管理课表' : '',
      secondaryActionAccessibilityText: '打开课表管理',
      secondaryAction: () => this.openScheduleManager(),
      actionLabel: '同步', actionAccessibilityText: '同步当前页面数据',
      action: () => this.beginSync(target) })
  }

  private tabBarStyle(item: NavItem): BottomTabBarStyle {
    const normal = new SymbolGlyphModifier(item.icon).fontColor([$r('sys.color.icon_secondary')]);
    const selected = new SymbolGlyphModifier(item.icon).fontColor([this.settings.themeColor]);
    return BottomTabBarStyle.of({ normal, selected }, item.label)
      .labelStyle({ selectedColor: this.settings.themeColor, unselectedColor: $r('sys.color.font_secondary') })
      .padding({ bottom: 0 });
  }

  @Builder private TabContentsBuilder() {
    TabContent() {
      Column() {
        this.Header('首页', SyncTarget.ALL)
        HomePage({ widthVp: this.widthVp, grades: $grades, courses: $courses,
          semesters: $semesters, gpa: $gpa,
          electricityBalance: $electricityBalance,
          bottomInsetVp: this.navigationIndicatorHeightVp,
          reducedMotion: this.settings.reducedMotion,
          scroller: this.homeScroller, sync: (target: SyncTarget) => this.beginSync(target),
          onScrollDirection: (offset: number) => this.handleTabBarScroll(offset),
          navigate: (destination: string) => this.selectDestination(destination) })
      }.width('100%').height('100%')
    }.tabBar(this.tabBarStyle(this.navItems[0]))

    TabContent() {
      Column() {
        this.Header('课表', SyncTarget.SCHEDULE, true)
      SchedulePage({ widthVp: this.widthVp, courses: $courses, semesters: $semesters,
          scheduleTables: $scheduleTables, activeTableId: $activeScheduleTableId,
          activeSchemeName: this.activeTimeScheme()?.name ?? '',
          selectTable: (tableId: string) => this.selectScheduleTable(tableId),
          bottomInsetVp: this.navigationIndicatorHeightVp,
          scroller: this.scheduleScroller, selectedSemesterId: $deepSemesterId,
          selectedCourseId: $deepCourseId, reducedMotion: this.settings.reducedMotion,
          brandColor: this.settings.themeColor,
          openManager: () => this.openScheduleManager(),
          onScrollDirection: (offset: number) => this.handleTabBarScroll(offset),
        })
      }.width('100%').height('100%')
    }.tabBar(this.tabBarStyle(this.navItems[1]))

    TabContent() {
      Column() {
        this.Header('成绩', SyncTarget.GRADES)
        GradesPage({ widthVp: this.widthVp, grades: $grades, gpa: $gpa,
          bottomInsetVp: this.navigationIndicatorHeightVp, reducedMotion: this.settings.reducedMotion,
          scroller: this.gradesScroller,
          onScrollDirection: (offset: number) => this.handleTabBarScroll(offset) })
      }.width('100%').height('100%')
    }.tabBar(this.tabBarStyle(this.navItems[2]))

    TabContent() {
      Column() {
        this.Header('设置', SyncTarget.ALL)
      SettingsPage({ widthVp: this.widthVp, settings: this.settings,
          bottomInsetVp: this.navigationIndicatorHeightVp, reducedMotion: this.settings.reducedMotion,
          scroller: this.settingsScroller,
        onScrollDirection: (offset: number) => this.handleTabBarScroll(offset),
        saveSettings: (settings: AppSettings) => this.saveSettings(settings),
        saveCredentials: (credentials: CampusCredentials, remember: boolean) =>
          this.saveCredentials(credentials, remember),
          authenticate: () => this.beginSync(SyncTarget.ALL), checkUpdate: () => this.checkUpdate(),
        logout: () => this.logout() })
      }.width('100%').height('100%')
    }.tabBar(this.tabBarStyle(this.navItems[3]))
  }

  @Builder private DestinationBuilder(name: string) {
    if (name === 'scheduleManager') {
      HdsNavDestination() {
        Column() {
          AppTopNavigation({ title: '课表管理', status: '管理课程、时段、学期和导入导出',
            widthVp: this.widthVp, statusBarHeightVp: this.statusBarHeightVp, showBack: true,
            backAction: () => this.navPathStack.pop() })
          ScheduleManagerPage({ widthVp: this.widthVp, courses: $courses, semesters: $semesters,
            scheduleTables: $scheduleTables, activeTableId: $activeScheduleTableId,
            activeSchemeName: this.activeTimeScheme()?.name ?? '',
            bottomInsetVp: this.navigationIndicatorHeightVp, reducedMotion: this.settings.reducedMotion,
            scroller: this.managerScroller,
            selectTable: (tableId: string) => this.selectScheduleTable(tableId),
            cloneTable: () => this.cloneActiveSchedule(), renameTable: (name: string) => this.renameActiveSchedule(name),
            deleteTable: () => this.deleteActiveSchedule(),
            saveCourse: (course: Course) => this.saveCourse(course),
            deleteCourse: (courseId: string) => this.deleteCourse(courseId),
            saveSemester: (semester: Semester) => this.saveSemester(semester),
            deleteSemester: (semesterId: string) => this.deleteSemester(semesterId),
            importData: () => this.importData(), exportData: () => this.exportData(),
            exportIcs: () => this.exportActiveIcs() })
        }.width('100%').height('100%').backgroundColor($r('sys.color.background_secondary'))
      }
      .hideTitleBar(true)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .width('100%').height('100%')
    }
  }

  @Builder private LoginLayer() {
    HdsNavDestination() {
      Column() {
      AppTopNavigation({ title: '校方安全认证', status: '仅允许西工大认证、教务和一卡通域名；验证码不会保存。',
        widthVp: this.widthVp, statusBarHeightVp: this.statusBarHeightVp, actionLabel: '关闭',
        actionAccessibilityText: '关闭校方安全认证', action: () => this.closeLogin() })
      Web({ src: this.loginUrl(), controller: this.controller })
        .javaScriptAccess(true).domStorageAccess(true).fileAccess(false).onlineImageAccess(true)
        .zoomAccess(true)
        .onLoadIntercept((event) => !AppConstants.isAllowedCampusUrl(event.data.getRequestUrl()))
        .onSslErrorEventReceive((event) => event.handler.handleCancel(true))
        .onPageEnd((event) => this.pageEnded(event.url)).layoutWeight(1).width('100%')
      Text(this.syncMessage).fontSize($r('sys.float.Body_S')).padding($r('sys.float.padding_level4'))
        .width('100%').textAlign(TextAlign.Center)
        .fontColor($r('sys.color.font_secondary'))
      }.width('100%').height('100%').backgroundColor($r('sys.color.background_primary'))
    }
    .hideTitleBar(true)
    .transition(TransitionEffect.OPACITY)
    .width('100%').height('100%')
  }

  build() {
    HdsNavigation(this.navPathStack) {
      HdsNavDestination() {
        Stack({ alignContent: Alignment.Center }) {
          HdsTabs({ controller: this.tabsController, index: this.currentIndex }) {
            this.TabContentsBuilder()
          }
          .vertical(this.widthVp >= 840)
          .barPosition(this.widthVp >= 840 ? BarPosition.Start : BarPosition.End)
          .barHeight(this.widthVp >= 840 ? '100%' :
            AppTheme.BOTTOM_TAB_BAR_HEIGHT)
          .barOverlap(AppTheme.navigationOverlapsContent(this.widthVp))
          .divider({ mode: DividerMode.FOLLOW_SCROLL })
          .scrollable(false)
          .animationDuration(0)
          .barFloatingStyle(this.widthVp < 840 ? {
            adaptToHandedness: true,
            barBottomMargin: this.navigationIndicatorHeightVp,
            systemMaterialEffect: {
              materialType: hdsMaterial.MaterialType.IMMERSIVE,
              materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
            }
          } : undefined)
          .onChange((index: number) => {
            this.showTabBarIfNeeded();
            this.currentIndex = index; this.destination = this.destinationForIndex(index);
          })
          .id('main_hds_tabs')
          .width('100%').height('100%').backgroundColor($r('sys.color.background_secondary'))
          if (this.loginVisible) {
            this.LoginLayer()
          }
        }.width('100%').height('100%')
      }
      .hideTitleBar(true)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .width('100%').height('100%')
    }
    .navDestination(this.DestinationBuilder)
    .mode(NavigationMode.Stack)
    .hideBackButton(true)
    .hideTitleBar(true)
    .width('100%').height('100%')
  }

  private bindTabScrollers(): void {
    this.tabsController.bindScroller(0, this.homeScroller);
    this.tabsController.bindScroller(1, this.scheduleScroller);
    this.tabsController.bindScroller(2, this.gradesScroller);
    this.tabsController.bindScroller(3, this.settingsScroller);
  }

  private handleTabBarScroll(offset: number): void {
    if (this.widthVp >= 840 || this.settings.reducedMotion) {
      this.showTabBarIfNeeded();
      return;
    }
    if (offset > 1 && !this.tabBarHidden) {
      this.tabBarHidden = true;
      this.tabsController.applyHideAnimation(HdsAnimationMode.SCROLL_ANIMATION);
    } else if (offset < -1 && this.tabBarHidden) {
      this.tabBarHidden = false;
      this.tabsController.applyShowAnimation(HdsAnimationMode.SCROLL_ANIMATION);
    }
  }

  private showTabBarIfNeeded(): void {
    if (!this.tabBarHidden) return;
    this.tabBarHidden = false;
    this.tabsController.applyShowAnimation(HdsAnimationMode.SCROLL_ANIMATION);
  }

  private selectDestination(destination: string): void {
    if (destination === 'manage' || destination === 'scheduleManager') {
      this.currentIndex = 1; this.destination = 'schedule'; this.openScheduleManager(); return;
    }
    const index = this.indexForDestination(destination);
    this.currentIndex = index; this.destination = this.destinationForIndex(index);
  }

  private openScheduleManager(): void {
    this.showTabBarIfNeeded();
    this.navPathStack.pushPath({ name: 'scheduleManager' });
  }

  private indexForDestination(destination: string): number {
    const item = this.navItems.find((value: NavItem) => value.destination === destination);
    return item?.index ?? 0;
  }

  private destinationForIndex(index: number): string {
    return this.navItems.find((value: NavItem) => value.index === index)?.destination ?? 'home';
  }

  private targetLabel(target: SyncTarget): string {
    if (target === SyncTarget.GRADES) return '成绩';
    if (target === SyncTarget.SCHEDULE) return '课表';
    if (target === SyncTarget.ELECTRICITY) return '电费';
    return '全部数据';
  }

  private syncStateLabel(state: SyncState): string {
    if (state === SyncState.SUCCESS) return '已完成';
    if (state === SyncState.PARTIAL) return '部分完成';
    if (state === SyncState.AUTH_REQUIRED) return '待认证';
    if (state === SyncState.RISK_CONTROLLED) return '待验证';
    if (state === SyncState.PARSE_ERROR) return '解析失败';
    if (state === SyncState.NETWORK_ERROR) return '网络失败';
    return '未完成';
  }
}
