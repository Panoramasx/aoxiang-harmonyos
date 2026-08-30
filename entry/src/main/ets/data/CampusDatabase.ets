import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { AppConstants } from '../common/AppConstants';
import { Course, CourseSlot, ElectricitySnapshot, GradeRecord, SectionTime, Semester, SyncResult } from '../domain/Models';

export class CampusDatabase {
  private store: relationalStore.RdbStore;

  private constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  static async open(context: common.Context): Promise<CampusDatabase> {
    const config: relationalStore.StoreConfig = {
      name: AppConstants.DATABASE_NAME,
      securityLevel: relationalStore.SecurityLevel.S1,
      encrypt: true
    };
    const store = await relationalStore.getRdbStore(context, config);
    const database = new CampusDatabase(store);
    await database.migrate();
    return database;
  }

  private async migrate(): Promise<void> {
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS semester (' +
      'id TEXT PRIMARY KEY, name TEXT NOT NULL, start_date TEXT NOT NULL, end_date TEXT NOT NULL,' +
      'week_count INTEGER NOT NULL, section_count INTEGER NOT NULL, updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS section_time (' +
      'semester_id TEXT NOT NULL, section_index INTEGER NOT NULL, start_time TEXT NOT NULL, end_time TEXT NOT NULL,' +
      'PRIMARY KEY (semester_id, section_index))');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS course (' +
      'id TEXT PRIMARY KEY, semester_id TEXT NOT NULL, name TEXT NOT NULL, code TEXT NOT NULL, credits REAL,' +
      'teacher TEXT NOT NULL, location TEXT NOT NULL, assessment_method TEXT NOT NULL, notes TEXT NOT NULL,' +
      'color TEXT NOT NULL, updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS course_slot (' +
      'id TEXT PRIMARY KEY, course_id TEXT NOT NULL, week_indexes TEXT NOT NULL, day_of_week INTEGER NOT NULL,' +
      'start_section INTEGER NOT NULL, end_section INTEGER NOT NULL, teacher TEXT NOT NULL, location TEXT NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS grade (' +
      'id TEXT PRIMARY KEY, semester_id TEXT NOT NULL, course TEXT NOT NULL, category TEXT NOT NULL,' +
      'detail TEXT NOT NULL, credits REAL NOT NULL, point REAL, score REAL, updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS metric_snapshot (' +
      'metric_key TEXT PRIMARY KEY, numeric_value REAL, text_value TEXT NOT NULL, source TEXT NOT NULL,' +
      'updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS sync_log (' +
      'target TEXT PRIMARY KEY, state TEXT NOT NULL, message TEXT NOT NULL, completed_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_course_semester ON course(semester_id)');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_slot_course ON course_slot(course_id)');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_grade_updated ON grade(updated_at)');
    this.store.version = AppConstants.DATABASE_VERSION;
  }

  async replaceGrades(grades: GradeRecord[], portraitGpa: number | null): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql('DELETE FROM grade');
      const now = Date.now();
      for (let i = 0; i < grades.length; i++) {
        const grade = grades[i];
        await this.store.executeSql('INSERT INTO grade ' +
          '(id, semester_id, course, category, detail, credits, point, score, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [grade.id, grade.semesterId, grade.course, grade.category, grade.detail, grade.credits,
          grade.point, grade.score, now]);
      }
      await this.upsertMetric('gpa', portraitGpa, '', 'student-portrait', now);
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to replace grade data');
    }
  }

  async replaceSchedule(semesters: Semester[], courses: Course[]): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql('DELETE FROM course_slot');
      await this.store.executeSql('DELETE FROM course');
      await this.store.executeSql('DELETE FROM section_time');
      await this.store.executeSql('DELETE FROM semester');
      const now = Date.now();
      for (let i = 0; i < semesters.length; i++) {
        const semester = semesters[i];
        await this.store.executeSql('INSERT INTO semester ' +
          '(id, name, start_date, end_date, week_count, section_count, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [semester.id, semester.name, semester.startDate, semester.endDate, semester.weekCount,
          semester.sectionCount, now]);
        for (let j = 0; j < semester.sectionTimes.length; j++) {
          const section = semester.sectionTimes[j];
          await this.store.executeSql('INSERT INTO section_time ' +
            '(semester_id, section_index, start_time, end_time) VALUES (?, ?, ?, ?)',
          [semester.id, section.index, section.start, section.end]);
        }
      }
      for (let i = 0; i < courses.length; i++) {
        const course = courses[i];
        await this.store.executeSql('INSERT INTO course ' +
          '(id, semester_id, name, code, credits, teacher, location, assessment_method, notes, color, updated_at) ' +
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [course.id, course.semesterId, course.name, course.code, course.credits, course.teacher,
          course.location, course.assessmentMethod, course.notes, course.color, now]);
        for (let j = 0; j < course.slots.length; j++) {
          const slot = course.slots[j];
          await this.store.executeSql('INSERT INTO course_slot ' +
            '(id, course_id, week_indexes, day_of_week, start_section, end_section, teacher, location) ' +
            'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          [slot.id, course.id, slot.weekIndexes.join(','), slot.dayOfWeek, slot.startSection,
            slot.endSection, slot.teacher, slot.location]);
        }
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to replace schedule data');
    }
  }

  async saveElectricity(snapshot: ElectricitySnapshot): Promise<void> {
    await this.upsertMetric('electricity', snapshot.balance, '', snapshot.source, snapshot.updatedAt);
  }

  async saveSyncResult(result: SyncResult): Promise<void> {
    await this.store.executeSql('INSERT OR REPLACE INTO sync_log ' +
      '(target, state, message, completed_at) VALUES (?, ?, ?, ?)',
    [result.target, result.state, result.message, result.completedAt]);
  }

  async loadGrades(): Promise<GradeRecord[]> {
    const result: GradeRecord[] = [];
    const rows = await this.store.querySql('SELECT id, course, credits, point, score, category, detail, semester_id ' +
      'FROM grade ORDER BY updated_at DESC, course ASC');
    while (rows.goToNextRow()) {
      result.push(new GradeRecord(rows.getString(0), rows.getString(1), rows.getDouble(2),
        rows.isColumnNull(3) ? null : rows.getDouble(3), rows.isColumnNull(4) ? null : rows.getDouble(4),
        rows.getString(5), rows.getString(6), rows.getString(7)));
    }
    rows.close();
    return result;
  }

  async loadGpa(): Promise<number | null> {
    return await this.loadMetricNumber('gpa');
  }

  async loadElectricity(): Promise<ElectricitySnapshot | null> {
    const rows = await this.store.querySql('SELECT numeric_value, source, updated_at FROM metric_snapshot ' +
      'WHERE metric_key = ?', ['electricity']);
    let value: ElectricitySnapshot | null = null;
    if (rows.goToFirstRow() && !rows.isColumnNull(0)) {
      value = new ElectricitySnapshot(rows.getDouble(0), rows.getString(1), rows.getLong(2));
    }
    rows.close();
    return value;
  }

  async loadSemesters(): Promise<Semester[]> {
    const result: Semester[] = [];
    const rows = await this.store.querySql('SELECT id, name, start_date, end_date, week_count, section_count ' +
      'FROM semester ORDER BY start_date DESC');
    while (rows.goToNextRow()) {
      const semester = new Semester(rows.getString(0), rows.getString(1), rows.getString(2), rows.getString(3),
        rows.getLong(4), rows.getLong(5), []);
      semester.sectionTimes = await this.loadSectionTimes(semester.id);
      result.push(semester);
    }
    rows.close();
    return result;
  }

  async loadCourses(): Promise<Course[]> {
    const result: Course[] = [];
    const rows = await this.store.querySql('SELECT id, semester_id, name, code, credits, teacher, location, ' +
      'assessment_method, notes, color FROM course ORDER BY name ASC');
    while (rows.goToNextRow()) {
      const course = new Course(rows.getString(0), rows.getString(1), rows.getString(2), []);
      course.code = rows.getString(3);
      course.credits = rows.isColumnNull(4) ? null : rows.getDouble(4);
      course.teacher = rows.getString(5);
      course.location = rows.getString(6);
      course.assessmentMethod = rows.getString(7);
      course.notes = rows.getString(8);
      course.color = rows.getString(9);
      course.slots = await this.loadSlots(course.id);
      result.push(course);
    }
    rows.close();
    return result;
  }

  async clearPrivateData(): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql('DELETE FROM course_slot');
      await this.store.executeSql('DELETE FROM course');
      await this.store.executeSql('DELETE FROM section_time');
      await this.store.executeSql('DELETE FROM semester');
      await this.store.executeSql('DELETE FROM grade');
      await this.store.executeSql('DELETE FROM metric_snapshot');
      await this.store.executeSql('DELETE FROM sync_log');
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to clear private data');
    }
  }

  private async loadSectionTimes(semesterId: string): Promise<SectionTime[]> {
    const result: SectionTime[] = [];
    const rows = await this.store.querySql('SELECT section_index, start_time, end_time FROM section_time ' +
      'WHERE semester_id = ? ORDER BY section_index', [semesterId]);
    while (rows.goToNextRow()) {
      result.push(new SectionTime(rows.getLong(0), rows.getString(1), rows.getString(2)));
    }
    rows.close();
    return result;
  }

  private async loadSlots(courseId: string): Promise<CourseSlot[]> {
    const result: CourseSlot[] = [];
    const rows = await this.store.querySql('SELECT id, week_indexes, day_of_week, start_section, end_section, ' +
      'teacher, location FROM course_slot WHERE course_id = ? ORDER BY day_of_week, start_section', [courseId]);
    while (rows.goToNextRow()) {
      const weeks: number[] = rows.getString(1).split(',').filter((value: string) => value.length > 0)
        .map((value: string) => Number(value));
      result.push(new CourseSlot(rows.getString(0), courseId, weeks, rows.getLong(2), rows.getLong(3),
        rows.getLong(4), rows.getString(5), rows.getString(6)));
    }
    rows.close();
    return result;
  }

  private async upsertMetric(key: string, numeric: number | null, text: string,
    source: string, updatedAt: number): Promise<void> {
    await this.store.executeSql('INSERT OR REPLACE INTO metric_snapshot ' +
      '(metric_key, numeric_value, text_value, source, updated_at) VALUES (?, ?, ?, ?, ?)',
    [key, numeric, text, source, updatedAt]);
  }

  private async loadMetricNumber(key: string): Promise<number | null> {
    const rows = await this.store.querySql('SELECT numeric_value FROM metric_snapshot WHERE metric_key = ?', [key]);
    let value: number | null = null;
    if (rows.goToFirstRow() && !rows.isColumnNull(0)) {
      value = rows.getDouble(0);
    }
    rows.close();
    return value;
  }
}
