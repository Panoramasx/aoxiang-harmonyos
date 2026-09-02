import { AppTheme } from '../common/AppTheme';
import { AppSettings, CampusCredentials, SyncTarget, ThemeMode } from '../domain/Models';

@Component
export struct SettingsPage {
  @Prop widthVp: number = 360;
  @Prop bottomInsetVp: number = 0;
  @Prop reducedMotion: boolean = false;
  @Prop settings: AppSettings = new AppSettings();
  scroller: Scroller = new Scroller();
  onScrollDirection: (offset: number) => void = () => {};
  saveSettings: (settings: AppSettings) => void = () => {};
  saveCredentials: (credentials: CampusCredentials, remember: boolean) => void = () => {};
  authenticate: (target: SyncTarget) => void = () => {};
  checkUpdate: () => void = () => {};
  logout: () => void = () => {};
  @State username: string = '';
  @State password: string = '';
  @State credentialMessage: string = '';

  build() {
    Scroll(this.scroller) {
      if (this.widthVp >= 840) {
        Row({ space: $r('sys.float.padding_level8') }) {
          Column({ space: $r('sys.float.padding_level8') }) {
            this.AccountSection(); this.SyncSection()
          }.layoutWeight(1)
          Column({ space: $r('sys.float.padding_level8') }) {
            this.AppearanceSection(); this.AboutSection()
          }.layoutWeight(1)
        }.alignItems(VerticalAlign.Top).padding({ left: AppTheme.gutter(this.widthVp),
          right: AppTheme.gutter(this.widthVp),
          bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) }).width('100%')
      } else {
        Column({ space: $r('sys.float.padding_level8') }) {
          this.AccountSection(); this.SyncSection(); this.AppearanceSection(); this.AboutSection()
        }.padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
          bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) })
          .width('100%')
      }
    }.width('100%').layoutWeight(1)
      .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
      .onScrollFrameBegin((offset: number, state: ScrollState) => {
        if (state === ScrollState.Scroll) this.onScrollDirection(offset);
        return { offsetRemain: offset };
      })
  }

  @Builder private AccountSection() {
    Column({ space: $r('sys.float.padding_level6') }) {
      this.SectionTitle('账号与认证', '验证码始终在校方可见网页中由你本人完成')
      this.LabeledInput('校园门户账号', '仅在选择记住账号时加密保存', this.username,
        (value: string) => this.username = value)
      this.LabeledInput('密码', '不会写入日志、备份或导出文件', this.password,
        (value: string) => this.password = value, true)
      this.ToggleRow('使用 HUKS 记住账号', this.settings.rememberAccount,
        (value: boolean) => this.settings.rememberAccount = value)
      Button('保存账号设置').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
        .height(AppTheme.TOUCH_TARGET).width('100%').onClick(() => this.storeCredential())
      Button('打开校方安全认证').type(ButtonType.Capsule).height(AppTheme.TOUCH_TARGET).width('100%')
        .buttonStyle(ButtonStyleMode.NORMAL)
        .onClick(() => this.authenticate(SyncTarget.SCHEDULE))
      if (this.credentialMessage.length > 0) {
        Text(this.credentialMessage).fontSize($r('sys.float.Body_S'))
          .fontColor($r('sys.color.font_secondary')).width('100%')
      }
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private SyncSection() {
    Column({ space: $r('sys.float.padding_level6') }) {
      this.SectionTitle('自动同步与通知', '系统根据能耗、网络和活跃程度择机执行，不保证精确时刻')
      this.ToggleRow('自动同步成绩', this.settings.autoGrade,
        (value: boolean) => this.settings.autoGrade = value)
      this.IntervalRow('成绩同步周期', this.settings.gradeIntervalHours,
        (value: number) => this.settings.gradeIntervalHours = value)
      this.ToggleRow('成绩变化通知', this.settings.gradeNotifications,
        (value: boolean) => this.settings.gradeNotifications = value)
      Divider().color($r('sys.color.comp_divider'))
      this.ToggleRow('自动同步课表', this.settings.autoSchedule,
        (value: boolean) => this.settings.autoSchedule = value)
      this.IntervalRow('课表同步周期', this.settings.scheduleIntervalHours,
        (value: number) => this.settings.scheduleIntervalHours = value)
      this.ToggleRow('课表变化通知', this.settings.scheduleNotifications,
        (value: boolean) => this.settings.scheduleNotifications = value)
      Divider().color($r('sys.color.comp_divider'))
      this.ToggleRow('自动同步电费', this.settings.autoElectricity,
        (value: boolean) => this.settings.autoElectricity = value)
      this.IntervalRow('电费同步周期', this.settings.electricityIntervalHours,
        (value: number) => this.settings.electricityIntervalHours = value)
      this.ToggleRow('电费不足通知', this.settings.electricityNotifications,
        (value: boolean) => this.settings.electricityNotifications = value)
      this.IntervalRow('电费提醒阈值', this.settings.electricityThreshold,
        (value: number) => this.settings.electricityThreshold = value, ' 度', [10, 20, 30, 50, 100])
      Button('保存同步设置').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
        .height(AppTheme.TOUCH_TARGET).width('100%')
        .onClick(() => this.saveSettings(this.settings))
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private AppearanceSection() {
    Column({ space: $r('sys.float.padding_level6') }) {
      this.SectionTitle('外观与导航', '跟随系统字体和深浅色，所有设备保持相同信息层级')
      Row() {
        Text('主题').fontSize($r('sys.float.Body_L')).layoutWeight(1)
        Select([{ value: '跟随系统' }, { value: '浅色' }, { value: '深色' }])
          .selected(this.themeIndex()).value(this.themeLabel()).height(AppTheme.TOUCH_TARGET)
          .backgroundColor(Color.Transparent)
          .onSelect((index: number) => this.settings.themeMode =
            [ThemeMode.SYSTEM, ThemeMode.LIGHT, ThemeMode.DARK][index])
          .accessibilityText('选择主题')
      }.width('100%').constraintSize({ minHeight: AppTheme.TOUCH_TARGET })
      Row() {
        Text('启动页面').fontSize($r('sys.float.Body_L')).layoutWeight(1)
        Select([{ value: '首页' }, { value: '课表' }, { value: '成绩' }, { value: '设置' }])
          .selected(this.destinationIndex()).value(this.destinationLabel()).height(AppTheme.TOUCH_TARGET)
          .backgroundColor(Color.Transparent)
          .onSelect((index: number) => this.settings.startDestination =
            ['home', 'schedule', 'grades', 'settings'][index])
          .accessibilityText('选择启动页面')
      }.width('100%')
      Row() {
        Text('品牌强调色').fontSize($r('sys.float.Body_L')).layoutWeight(1)
        Select(this.themeColorOptions()).selected(this.themeColorIndex()).value(this.themeColorLabel())
          .height(AppTheme.TOUCH_TARGET).backgroundColor(Color.Transparent)
          .onSelect((index: number) => this.settings.themeColor = this.themeColorValues()[index])
          .accessibilityText('选择品牌强调色')
      }.width('100%')
      this.ToggleRow('减少动画', this.settings.reducedMotion,
        (value: boolean) => this.settings.reducedMotion = value)
      Button('保存外观设置').type(ButtonType.Capsule).buttonStyle(ButtonStyleMode.EMPHASIZED)
        .height(AppTheme.TOUCH_TARGET).width('100%')
        .onClick(() => this.saveSettings(this.settings))
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private AboutSection() {
    Column({ space: $r('sys.float.padding_level6') }) {
      this.SectionTitle('关于与隐私', '翱翔助手是非官方校园工具，数据处理完全在本机完成')
      Text('账号凭据由 HUKS 加密；成绩、课表和电费保存在应用私有加密 RDB；不接入遥测或开发者服务器。')
        .fontSize($r('sys.float.Body_M')).fontColor($r('sys.color.font_secondary')).width('100%')
      Button('检查 AppGallery 更新').type(ButtonType.Capsule).height(AppTheme.TOUCH_TARGET).width('100%')
        .buttonStyle(ButtonStyleMode.NORMAL)
        .onClick(() => this.checkUpdate())
      Divider().color($r('sys.color.comp_divider'))
      Text('危险操作').fontSize($r('sys.float.Body_M')).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.app_danger')).width('100%')
      Button('安全退出并清除本地数据').type(ButtonType.Capsule).role(ButtonRole.ERROR)
        .buttonStyle(ButtonStyleMode.NORMAL)
        .height(AppTheme.TOUCH_TARGET).width('100%').onClick(() => this.logout())
    }.alignItems(HorizontalAlign.Start).padding($r('sys.float.padding_level8')).width('100%')
      .backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  @Builder private SectionTitle(title: string, helper: string) {
    Column({ space: $r('sys.float.padding_level2') }) {
      Text(title).fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_primary')).width('100%')
      Text(helper).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).width('100%')
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder private ToggleRow(label: string, value: boolean, change: (value: boolean) => void) {
    Row() {
      Text(label).fontSize($r('sys.float.Body_L')).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: value }).onChange(change).accessibilityText(label)
    }.width('100%').constraintSize({ minHeight: AppTheme.TOUCH_TARGET })
  }

  @Builder private IntervalRow(label: string, value: number, change: (value: number) => void,
    suffix: string = ' 小时', values: number[] = [2, 4, 8, 12, 24]) {
    Row() {
      Text(label).fontSize($r('sys.float.Body_L')).layoutWeight(1)
      Select(this.numberOptions(values, suffix))
        .selected(this.numberIndex(values, value)).value(String(value) + suffix)
        .height(AppTheme.TOUCH_TARGET).backgroundColor(Color.Transparent)
        .onSelect((index: number) => change(values[index]))
        .accessibilityText(label)
    }.width('100%')
  }

  @Builder private LabeledInput(label: string, helper: string, value: string,
    change: (value: string) => void, password: boolean = false) {
    Column({ space: $r('sys.float.padding_level2') }) {
      Text(label).fontSize($r('sys.float.Body_M')).fontWeight(FontWeight.Medium).width('100%')
      TextInput({ text: value, placeholder: helper }).type(password ? InputType.Password : InputType.Normal)
        .height(AppTheme.TOUCH_TARGET).onChange(change).accessibilityText(label)
      Text(helper).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).width('100%')
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  private storeCredential(): void {
    if (this.settings.rememberAccount && (this.username.trim().length === 0 || this.password.length === 0)) {
      this.credentialMessage = '启用记住账号时，请填写账号和密码'; return;
    }
    this.saveCredentials(new CampusCredentials(this.username.trim(), this.password), this.settings.rememberAccount);
    this.password = ''; this.credentialMessage = this.settings.rememberAccount ? '已提交验证，成功后将由 HUKS 加密保存' :
      '已关闭账号保存并清除本机密文';
  }

  private numberOptions(values: number[], suffix: string): SelectOption[] {
    const options: SelectOption[] = [];
    values.forEach((value: number) => options.push({ value: String(value) + suffix }));
    return options;
  }

  private numberIndex(values: number[], value: number): number {
    const index = values.indexOf(value);
    return index < 0 ? 0 : index;
  }

  private themeIndex(): number {
    const values: ThemeMode[] = [ThemeMode.SYSTEM, ThemeMode.LIGHT, ThemeMode.DARK];
    const index = values.indexOf(this.settings.themeMode);
    return index < 0 ? 0 : index;
  }

  private themeLabel(): string {
    return ['跟随系统', '浅色', '深色'][this.themeIndex()];
  }

  private destinationIndex(): number {
    const values: string[] = ['home', 'schedule', 'grades', 'settings'];
    const index = values.indexOf(this.settings.startDestination);
    return index < 0 ? 0 : index;
  }

  private destinationLabel(): string {
    const labels: string[] = ['首页', '课表', '成绩', '设置'];
    const values: string[] = ['home', 'schedule', 'grades', 'settings'];
    return labels[this.destinationIndex()];
  }

  private themeColorValues(): string[] {
    return ['#0A59F7', '#007DFF', '#087F5B', '#7A3DB8', '#A35A00'];
  }

  private themeColorLabels(): string[] {
    return ['西工大蓝', '系统蓝', '松石绿', '紫罗兰', '琥珀橙'];
  }

  private themeColorOptions(): SelectOption[] {
    const result: SelectOption[] = [];
    this.themeColorLabels().forEach((value: string) => result.push({ value: value }));
    return result;
  }

  private themeColorIndex(): number {
    const index = this.themeColorValues().indexOf(this.settings.themeColor);
    return index < 0 ? 0 : index;
  }

  private themeColorLabel(): string {
    return this.themeColorLabels()[this.themeColorIndex()];
  }
}
