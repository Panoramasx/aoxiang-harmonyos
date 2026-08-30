import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { AppSettings, Course, CourseSlot, SectionTime, Semester, ThemeMode } from '../domain/Models';
import { AppPreferences } from './AppPreferences';
import { CampusDatabase } from './CampusDatabase';

class AppearanceExport {
  themeMode: ThemeMode;
  themeColor: string;
  startDestination: string;
  constructor(settings: AppSettings) {
    this.themeMode = settings.themeMode;
    this.themeColor = settings.themeColor;
    this.startDestination = settings.startDestination;
  }
}

class ExportBundle {
  schemaVersion: number = 1;
  exportedAt: string = new Date().toISOString();
  semesters: Semester[];
  courses: Course[];
  appearance: AppearanceExport;
  constructor(semesters: Semester[], courses: Course[], settings: AppSettings) {
    this.semesters = semesters;
    this.courses = courses;
    this.appearance = new AppearanceExport(settings);
  }
}

export class BackupService {
  private database: CampusDatabase;
  private preferences: AppPreferences;
  constructor(database: CampusDatabase, preferences: AppPreferences) {
    this.database = database;
    this.preferences = preferences;
  }

  async exportToPicker(context: common.UIAbilityContext): Promise<string> {
    const bundle = new ExportBundle(await this.database.loadSemesters(), await this.database.loadCourses(),
      await this.preferences.loadSettings());
    const documentPicker = new picker.DocumentViewPicker(context);
    const uris = await documentPicker.save({ newFileNames: ['aoxiang-harmonyos-' + Date.now() + '.json'] });
    if (uris.length === 0) throw new Error('未选择导出位置');
    const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      fileIo.writeSync(file.fd, JSON.stringify(bundle, null, 2));
    } finally {
      fileIo.closeSync(file);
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
    await this.database.replaceSchedule(semesters, courses);
    const settings = await this.preferences.loadSettings();
    settings.themeMode = appearance.themeMode;
    settings.themeColor = appearance.themeColor;
    settings.startDestination = appearance.startDestination;
    await this.preferences.saveSettings(settings);
  }

  private validateSemesters(value: ExportBundle): Semester[] {
    if (value.schemaVersion !== 1 || !Array.isArray(value.semesters)) throw new Error('不支持的导出格式');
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
        if (!Array.isArray(slot.weekIndexes) || typeof slot.dayOfWeek !== 'number' || slot.dayOfWeek < 1 ||
          slot.dayOfWeek > 7 || typeof slot.startSection !== 'number' || typeof slot.endSection !== 'number')
          throw new Error('课程时段字段无效');
        slots.push(new CourseSlot(slot.id, raw.id, slot.weekIndexes, slot.dayOfWeek, slot.startSection,
          slot.endSection, slot.teacher, slot.location));
      });
      const course = new Course(raw.id, raw.semesterId, raw.name, slots);
      course.code = raw.code; course.credits = raw.credits; course.teacher = raw.teacher;
      course.location = raw.location; course.assessmentMethod = raw.assessmentMethod;
      course.notes = raw.notes; course.color = raw.color;
      result.push(course);
    });
    return result;
  }

  private validateAppearance(value: ExportBundle): AppearanceExport {
    const appearance = value.appearance;
    if (appearance === undefined || typeof appearance.themeColor !== 'string' ||
      !/^#[0-9a-fA-F]{6}$/.test(appearance.themeColor) ||
      !['system', 'light', 'dark'].includes(appearance.themeMode) ||
      !['home', 'schedule', 'grades', 'manage', 'settings'].includes(appearance.startDestination))
      throw new Error('外观字段无效');
    return appearance;
  }
}
