import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { AppSettings, Course, CourseSlot, ScheduleTable, ScheduleTableSource, SectionTime, Semester, SlotTimeMode,
  ThemeMode, TimeScheme } from '../domain/Models';
import { AppConstants } from '../common/AppConstants';
import { AppPreferences } from './AppPreferences';
import { CampusDatabase } from './CampusDatabase';
import { BackupGateway } from '../domain/Contracts';
import { NavigationPolicy } from '../common/NavigationPolicy';
import { BusinessRules } from '../domain/BusinessRules';

class AppearanceExport {
  themeMode: ThemeMode;
  themeColor: string;
  startDestination: string;
  activeScheduleTableId: string;
  constructor(settings: AppSettings) {
    this.themeMode = settings.themeMode;
    this.themeColor = settings.themeColor;
    this.startDestination = settings.startDestination;
    this.activeScheduleTableId = settings.activeScheduleTableId;
  }
}

class ExportBundle {
  schemaVersion: number = AppConstants.BACKUP_SCHEMA_VERSION;
  platform: string = 'HarmonyOS';
  exportedAt: string = new Date().toISOString();
  semesters: Semester[];
  courses: Course[];
  scheduleTables: ScheduleTable[];
  timeSchemes: TimeScheme[];
  appearance: AppearanceExport;
  constructor(semesters: Semester[], courses: Course[], scheduleTables: ScheduleTable[], timeSchemes: TimeScheme[],
    settings: AppSettings) {
    this.semesters = semesters;
    this.courses = courses;
    this.scheduleTables = scheduleTables;
    this.timeSchemes = timeSchemes;
    this.appearance = new AppearanceExport(settings);
  }
}

export class BackupService implements BackupGateway {
  private database: CampusDatabase;
  private preferences: AppPreferences;
  constructor(database: CampusDatabase, preferences: AppPreferences) {
    this.database = database;
    this.preferences = preferences;
  }

  async exportToPicker(context: common.UIAbilityContext): Promise<string> {
    const bundle = new ExportBundle(await this.database.loadSemesters(), await this.database.loadCourses(),
      await this.database.loadScheduleTables(), await this.database.loadTimeSchemes(),
      await this.preferences.loadSettings());
    const documentPicker = new picker.DocumentViewPicker(context);
    const uris = await documentPicker.save({ newFileNames: ['aoxiang-harmonyos-' + Date.now() + '.json'] });
    if (uris.length === 0) throw new Error('未选择导出位置');
    const file: fileIo.File = await fileIo.open(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      await fileIo.write(file.fd, JSON.stringify(bundle, null, 2));
    } finally {
      await fileIo.close(file);
    }
    return uris[0];
  }

  async importFromPicker(context: common.UIAbilityContext): Promise<void> {
    const documentPicker = new picker.DocumentViewPicker(context);
    const uris = await documentPicker.select({ maxSelectNumber: 1, fileSuffixFilters: ['.json'] });
    if (uris.length !== 1) throw new Error('请选择一个 JSON 文件');
    const raw = fileIo.readTextSync(uris[0]);
    const value = JSON.parse(raw) as ExportBundle;
    const semesters = this.validateSemesters(value);
    const courses = this.validateCourses(value, semesters);
    const appearance = this.validateAppearance(value);
    if (value.schemaVersion === AppConstants.BACKUP_SCHEMA_VERSION) {
      const tables = this.validateScheduleTables(value, semesters);
      const schemes = this.validateTimeSchemes(value, semesters);
      if (!courses.every((course: Course) => tables.some((table: ScheduleTable) => table.id === course.tableId)) ||
        !tables.every((table: ScheduleTable) => schemes.some((scheme: TimeScheme) => scheme.id === table.timeSchemeId))) {
        throw new Error('课表、课程或作息方案引用无效');
      }
      await this.database.replaceAllScheduleData(semesters, tables, schemes, courses);
    } else {
      await this.database.replaceSchedule(semesters, courses);
    }
    const settings = await this.preferences.loadSettings();
    settings.themeMode = appearance.themeMode;
    settings.themeColor = appearance.themeColor;
    settings.startDestination = NavigationPolicy.normalizeTopDestination(appearance.startDestination);
    const restoredTables = await this.database.loadScheduleTables();
    settings.activeScheduleTableId = restoredTables.some((table: ScheduleTable) =>
      table.id === appearance.activeScheduleTableId) ? appearance.activeScheduleTableId : restoredTables[0]?.id ?? '';
    await this.preferences.saveSettings(settings);
  }

  private validateSemesters(value: ExportBundle): Semester[] {
    if ((value.schemaVersion !== 1 && value.schemaVersion !== 2 &&
      value.schemaVersion !== AppConstants.BACKUP_SCHEMA_VERSION) ||
      !Array.isArray(value.semesters)) throw new Error('不支持的导出格式');
    if (value.schemaVersion === AppConstants.BACKUP_SCHEMA_VERSION && value.platform !== 'HarmonyOS')
      throw new Error('仅支持 HarmonyOS 导出文件');
    const result: Semester[] = [];
    value.semesters.forEach((raw: Semester) => {
      if (typeof raw.id !== 'string' || raw.id.length === 0 || typeof raw.name !== 'string' ||
        typeof raw.startDate !== 'string' || typeof raw.endDate !== 'string' ||
        typeof raw.weekCount !== 'number' || raw.weekCount < 1 || raw.weekCount > 30 ||
        !Array.isArray(raw.sectionTimes)) throw new Error('学期字段无效');
      const times: SectionTime[] = [];
      raw.sectionTimes.forEach((time: SectionTime) => {
        if (typeof time.index !== 'number' || typeof time.start !== 'string' || typeof time.end !== 'string')
          throw new Error('节次字段无效');
        times.push(new SectionTime(time.index, time.start, time.end));
      });
      result.push(new Semester(raw.id, raw.name, raw.startDate, raw.endDate, raw.weekCount,
        raw.sectionCount, times));
    });
    return result;
  }

  private validateCourses(value: ExportBundle, semesters: Semester[]): Course[] {
    if (!Array.isArray(value.courses)) throw new Error('课程字段无效');
    const result: Course[] = [];
    value.courses.forEach((raw: Course) => {
      if (typeof raw.id !== 'string' || raw.id.length === 0 || typeof raw.name !== 'string' ||
        !semesters.some((semester: Semester) => semester.id === raw.semesterId) || !Array.isArray(raw.slots))
        throw new Error('课程字段无效');
      const slots: CourseSlot[] = [];
      raw.slots.forEach((slot: CourseSlot) => {
        if (typeof slot.id !== 'string' || !Array.isArray(slot.weekIndexes) ||
          !slot.weekIndexes.every((week: number) => Number.isInteger(week) && week >= 1 && week <= 30) ||
          typeof slot.dayOfWeek !== 'number' || slot.dayOfWeek < 1 || slot.dayOfWeek > 7 ||
          typeof slot.startSection !== 'number' || typeof slot.endSection !== 'number' ||
          slot.startSection < 1 || slot.endSection < slot.startSection)
          throw new Error('课程时段字段无效');
        const value = new CourseSlot(slot.id, raw.id, slot.weekIndexes, slot.dayOfWeek, slot.startSection,
          slot.endSection, typeof slot.teacher === 'string' ? slot.teacher : '',
          typeof slot.location === 'string' ? slot.location : '');
        value.timeMode = slot.timeMode === SlotTimeMode.CLOCK ? SlotTimeMode.CLOCK : SlotTimeMode.SECTION;
        value.customStartTime = typeof slot.customStartTime === 'string' ? slot.customStartTime : '';
        value.customEndTime = typeof slot.customEndTime === 'string' ? slot.customEndTime : '';
        if (value.timeMode === SlotTimeMode.CLOCK && !BusinessRules.validClockRange(
          value.customStartTime, value.customEndTime)) throw new Error('自定义课程时间无效');
        slots.push(value);
      });
      const course = new Course(raw.id, raw.semesterId, raw.name, slots);
      course.code = typeof raw.code === 'string' ? raw.code : '';
      course.credits = typeof raw.credits === 'number' ? raw.credits : null;
      course.teacher = typeof raw.teacher === 'string' ? raw.teacher : '';
      course.location = typeof raw.location === 'string' ? raw.location : '';
      course.assessmentMethod = typeof raw.assessmentMethod === 'string' ? raw.assessmentMethod : '';
      course.notes = typeof raw.notes === 'string' ? raw.notes : '';
      course.color = typeof raw.color === 'string' && /^#[0-9a-fA-F]{6}$/.test(raw.color) ? raw.color : '';
      course.tableId = typeof raw.tableId === 'string' ? raw.tableId : '';
      result.push(course);
    });
    return result;
  }

  private validateAppearance(value: ExportBundle): AppearanceExport {
    const appearance = value.appearance;
    if (appearance === undefined || typeof appearance.themeColor !== 'string' ||
      !/^#[0-9a-fA-F]{6}$/.test(appearance.themeColor) ||
      !['system', 'light', 'dark'].includes(appearance.themeMode) ||
      !['home', 'schedule', 'grades', 'manage', 'scheduleManager', 'settings'].includes(appearance.startDestination))
      throw new Error('外观字段无效');
    appearance.activeScheduleTableId = typeof appearance.activeScheduleTableId === 'string' ?
      appearance.activeScheduleTableId : '';
    return appearance;
  }

  private validateScheduleTables(value: ExportBundle, semesters: Semester[]): ScheduleTable[] {
    if (!Array.isArray(value.scheduleTables)) throw new Error('课表列表无效');
    const result: ScheduleTable[] = [];
    value.scheduleTables.forEach((raw: ScheduleTable) => {
      if (typeof raw.id !== 'string' || raw.id.length === 0 || typeof raw.name !== 'string' ||
        !semesters.some((semester: Semester) => semester.id === raw.semesterId) ||
        ![ScheduleTableSource.CAMPUS, ScheduleTableSource.CUSTOM, ScheduleTableSource.IMPORT].includes(raw.source) ||
        typeof raw.timeSchemeId !== 'string' || raw.timeSchemeId.length === 0) throw new Error('课表字段无效');
      result.push(new ScheduleTable(raw.id, raw.semesterId, raw.name, raw.source, raw.timeSchemeId,
        typeof raw.createdAt === 'number' ? raw.createdAt : Date.now(),
        typeof raw.updatedAt === 'number' ? raw.updatedAt : Date.now()));
    });
    return result;
  }

  private validateTimeSchemes(value: ExportBundle, semesters: Semester[]): TimeScheme[] {
    if (!Array.isArray(value.timeSchemes)) throw new Error('作息方案列表无效');
    const result: TimeScheme[] = [];
    value.timeSchemes.forEach((raw: TimeScheme) => {
      if (typeof raw.id !== 'string' || raw.id.length === 0 || typeof raw.name !== 'string' ||
        !semesters.some((semester: Semester) => semester.id === raw.semesterId) || !Array.isArray(raw.items))
        throw new Error('作息方案字段无效');
      const items: SectionTime[] = [];
      raw.items.forEach((item: SectionTime) => {
        if (!Number.isInteger(item.index) || item.index < 1 || !BusinessRules.validClockRange(item.start, item.end))
          throw new Error('作息时间字段无效');
        items.push(new SectionTime(item.index, item.start, item.end));
      });
      result.push(new TimeScheme(raw.id, raw.semesterId, raw.name, items,
        typeof raw.createdAt === 'number' ? raw.createdAt : Date.now(),
        typeof raw.updatedAt === 'number' ? raw.updatedAt : Date.now()));
    });
    return result;
  }
}
