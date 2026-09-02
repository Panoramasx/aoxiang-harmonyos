import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { AppConstants } from '../common/AppConstants';
import { CardSnapshot, Course, CourseSlot, ElectricitySnapshot, GradeRecord, ScheduleSnapshot, ScheduleTable,
  ScheduleTableSource, SectionTime, Semester, SlotTimeMode, SyncResult, TimeScheme } from '../domain/Models';
import { CardSnapshotRepository, ElectricityRepository, GradeRepository, ScheduleRepository } from '../domain/Contracts';

export class CampusDatabase implements GradeRepository, ScheduleRepository, ElectricityRepository,
  CardSnapshotRepository {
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
      'color TEXT NOT NULL, table_id TEXT NOT NULL DEFAULT \'\', updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS course_slot (' +
      'id TEXT PRIMARY KEY, course_id TEXT NOT NULL, week_indexes TEXT NOT NULL, day_of_week INTEGER NOT NULL,' +
      'start_section INTEGER NOT NULL, end_section INTEGER NOT NULL, teacher TEXT NOT NULL, location TEXT NOT NULL,' +
      'time_mode TEXT NOT NULL DEFAULT \'section\', custom_start_time TEXT NOT NULL DEFAULT \'\',' +
      'custom_end_time TEXT NOT NULL DEFAULT \'\')');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS grade (' +
      'id TEXT PRIMARY KEY, semester_id TEXT NOT NULL, course TEXT NOT NULL, category TEXT NOT NULL,' +
      'detail TEXT NOT NULL, credits REAL NOT NULL, point REAL, score REAL, updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS metric_snapshot (' +
      'metric_key TEXT PRIMARY KEY, numeric_value REAL, text_value TEXT NOT NULL, source TEXT NOT NULL,' +
      'updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS sync_log (' +
      'target TEXT PRIMARY KEY, state TEXT NOT NULL, message TEXT NOT NULL, completed_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS change_log (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, target TEXT NOT NULL, change_type TEXT NOT NULL,' +
      'item_key TEXT NOT NULL, created_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS time_scheme (' +
      'id TEXT PRIMARY KEY, semester_id TEXT NOT NULL, name TEXT NOT NULL, created_at INTEGER NOT NULL,' +
      'updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS time_scheme_item (' +
      'scheme_id TEXT NOT NULL, section_index INTEGER NOT NULL, start_time TEXT NOT NULL, end_time TEXT NOT NULL,' +
      'PRIMARY KEY (scheme_id, section_index))');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS schedule_table (' +
      'id TEXT PRIMARY KEY, semester_id TEXT NOT NULL, name TEXT NOT NULL, source TEXT NOT NULL,' +
      'time_scheme_id TEXT NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)');
    await this.store.executeSql('CREATE TABLE IF NOT EXISTS card_snapshot (' +
      'snapshot_key TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at INTEGER NOT NULL)');
    await this.ensureColumn('course', 'table_id', 'TEXT NOT NULL DEFAULT \'\'');
    await this.ensureColumn('course_slot', 'time_mode', 'TEXT NOT NULL DEFAULT \'section\'');
    await this.ensureColumn('course_slot', 'custom_start_time', 'TEXT NOT NULL DEFAULT \'\'');
    await this.ensureColumn('course_slot', 'custom_end_time', 'TEXT NOT NULL DEFAULT \'\'');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_course_semester ON course(semester_id)');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_course_table ON course(table_id)');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_slot_course ON course_slot(course_id)');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_grade_updated ON grade(updated_at)');
    await this.store.executeSql('CREATE INDEX IF NOT EXISTS idx_change_created ON change_log(created_at)');
    if (this.store.version < 3) {
      this.store.beginTransaction();
      try {
        const now = Date.now();
        await this.store.executeSql('INSERT OR IGNORE INTO time_scheme ' +
          '(id, semester_id, name, created_at, updated_at) ' +
          'SELECT ? || id, id, name || \'默认作息\', ?, ? FROM semester',
        [AppConstants.DEFAULT_SCHEME_PREFIX, now, now]);
        await this.store.executeSql('INSERT OR IGNORE INTO time_scheme_item ' +
          '(scheme_id, section_index, start_time, end_time) ' +
          'SELECT ? || semester_id, section_index, start_time, end_time FROM section_time',
        [AppConstants.DEFAULT_SCHEME_PREFIX]);
        await this.store.executeSql('INSERT OR IGNORE INTO schedule_table ' +
          '(id, semester_id, name, source, time_scheme_id, created_at, updated_at) ' +
          'SELECT ? || id, id, name, ?, ? || id, ?, ? FROM semester',
        [AppConstants.CAMPUS_TABLE_PREFIX, ScheduleTableSource.CAMPUS,
          AppConstants.DEFAULT_SCHEME_PREFIX, now, now]);
        await this.store.executeSql('UPDATE course SET table_id = ? || semester_id WHERE table_id = \'\'',
          [AppConstants.CAMPUS_TABLE_PREFIX]);
        this.store.commit();
      } catch (error) {
        this.store.rollBack();
        throw new Error('Failed to migrate schedule database to version 3');
      }
    }
    this.store.version = AppConstants.DATABASE_VERSION;
  }

  private async ensureColumn(table: string, column: string, declaration: string): Promise<void> {
    const rows = await this.store.querySql('PRAGMA table_info(' + table + ')');
    let found = false;
    while (rows.goToNextRow()) {
      if (rows.getString(1) === column) found = true;
    }
    rows.close();
    if (!found) await this.store.executeSql('ALTER TABLE ' + table + ' ADD COLUMN ' + column + ' ' + declaration);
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
      if (portraitGpa !== null) {
        await this.upsertMetric('gpa', portraitGpa, '', 'student-portrait', now);
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to replace grade data');
    }
  }

  async replaceGradesForSemesters(grades: GradeRecord[], semesterIds: string[],
    portraitGpa: number | null): Promise<void> {
    if (semesterIds.length === 0) {
      throw new Error('No successful semesters to replace');
    }
    this.store.beginTransaction();
    try {
      const now = Date.now();
      for (let index = 0; index < semesterIds.length; index++) {
        await this.store.executeSql('DELETE FROM grade WHERE semester_id = ?', [semesterIds[index]]);
      }
      for (let index = 0; index < grades.length; index++) {
        const grade = grades[index];
        await this.store.executeSql('INSERT INTO grade ' +
          '(id, semester_id, course, category, detail, credits, point, score, updated_at) ' +
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [grade.id, grade.semesterId, grade.course, grade.category, grade.detail, grade.credits,
          grade.point, grade.score, now]);
      }
      if (portraitGpa !== null) {
        await this.upsertMetric('gpa', portraitGpa, '', 'student-portrait', now);
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to replace semester grade data');
    }
  }

  async replaceSchedule(semesters: Semester[], courses: Course[]): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql('DELETE FROM course_slot');
      await this.store.executeSql('DELETE FROM course');
      await this.store.executeSql('DELETE FROM schedule_table');
      await this.store.executeSql('DELETE FROM time_scheme_item');
      await this.store.executeSql('DELETE FROM time_scheme');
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
        const schemeId = AppConstants.DEFAULT_SCHEME_PREFIX + semester.id;
        const tableId = AppConstants.CAMPUS_TABLE_PREFIX + semester.id;
        await this.store.executeSql('INSERT INTO time_scheme ' +
          '(id, semester_id, name, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
        [schemeId, semester.id, semester.name + '默认作息', now, now]);
        for (let j = 0; j < semester.sectionTimes.length; j++) {
          const section = semester.sectionTimes[j];
          await this.store.executeSql('INSERT INTO time_scheme_item ' +
            '(scheme_id, section_index, start_time, end_time) VALUES (?, ?, ?, ?)',
          [schemeId, section.index, section.start, section.end]);
        }
        await this.store.executeSql('INSERT INTO schedule_table ' +
          '(id, semester_id, name, source, time_scheme_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [tableId, semester.id, semester.name, ScheduleTableSource.CAMPUS, schemeId, now, now]);
      }
      for (let i = 0; i < courses.length; i++) {
        const course = courses[i];
        const tableId = course.tableId.length > 0 ? course.tableId : AppConstants.CAMPUS_TABLE_PREFIX + course.semesterId;
        await this.store.executeSql('INSERT INTO course ' +
          '(id, semester_id, name, code, credits, teacher, location, assessment_method, notes, color, table_id, updated_at) ' +
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [course.id, course.semesterId, course.name, course.code, course.credits, course.teacher,
          course.location, course.assessmentMethod, course.notes, course.color, tableId, now]);
        for (let j = 0; j < course.slots.length; j++) {
          const slot = course.slots[j];
          await this.store.executeSql('INSERT INTO course_slot ' +
            '(id, course_id, week_indexes, day_of_week, start_section, end_section, teacher, location, ' +
            'time_mode, custom_start_time, custom_end_time) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [slot.id, course.id, slot.weekIndexes.join(','), slot.dayOfWeek, slot.startSection,
            slot.endSection, slot.teacher, slot.location, slot.timeMode, slot.customStartTime, slot.customEndTime]);
        }
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to replace schedule data');
    }
  }

  async replaceCampusSchedule(semesters: Semester[], courses: Course[], successfulSemesterIds: string[]): Promise<void> {
    if (successfulSemesterIds.length === 0) throw new Error('No successful semesters to replace');
    this.store.beginTransaction();
    try {
      const now = Date.now();
      for (let index = 0; index < successfulSemesterIds.length; index++) {
        const semesterId = successfulSemesterIds[index];
        const semester = semesters.find((value: Semester) => value.id === semesterId);
        if (semester === undefined) continue;
        await this.store.executeSql('INSERT OR REPLACE INTO semester ' +
          '(id, name, start_date, end_date, week_count, section_count, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [semester.id, semester.name, semester.startDate, semester.endDate, semester.weekCount,
          semester.sectionCount, now]);
        await this.store.executeSql('DELETE FROM section_time WHERE semester_id = ?', [semester.id]);
        const schemeId = AppConstants.DEFAULT_SCHEME_PREFIX + semester.id;
        const tableId = AppConstants.CAMPUS_TABLE_PREFIX + semester.id;
        await this.store.executeSql('INSERT OR REPLACE INTO time_scheme ' +
          '(id, semester_id, name, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
        [schemeId, semester.id, semester.name + '默认作息', now, now]);
        await this.store.executeSql('DELETE FROM time_scheme_item WHERE scheme_id = ?', [schemeId]);
        for (let sectionIndex = 0; sectionIndex < semester.sectionTimes.length; sectionIndex++) {
          const section = semester.sectionTimes[sectionIndex];
          await this.store.executeSql('INSERT INTO section_time ' +
            '(semester_id, section_index, start_time, end_time) VALUES (?, ?, ?, ?)',
          [semester.id, section.index, section.start, section.end]);
          await this.store.executeSql('INSERT INTO time_scheme_item ' +
            '(scheme_id, section_index, start_time, end_time) VALUES (?, ?, ?, ?)',
          [schemeId, section.index, section.start, section.end]);
        }
        await this.store.executeSql('INSERT OR REPLACE INTO schedule_table ' +
          '(id, semester_id, name, source, time_scheme_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [tableId, semester.id, semester.name, ScheduleTableSource.CAMPUS, schemeId, now, now]);
        await this.store.executeSql('DELETE FROM course_slot WHERE course_id IN ' +
          '(SELECT id FROM course WHERE table_id = ?)', [tableId]);
        await this.store.executeSql('DELETE FROM course WHERE table_id = ?', [tableId]);
        const semesterCourses = courses.filter((course: Course) => course.semesterId === semesterId);
        for (let courseIndex = 0; courseIndex < semesterCourses.length; courseIndex++) {
          await this.insertCourse(semesterCourses[courseIndex], tableId, now);
        }
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to replace campus schedule data');
    }
  }

  async replaceAllScheduleData(semesters: Semester[], tables: ScheduleTable[], schemes: TimeScheme[],
    courses: Course[]): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql('DELETE FROM course_slot');
      await this.store.executeSql('DELETE FROM course');
      await this.store.executeSql('DELETE FROM schedule_table');
      await this.store.executeSql('DELETE FROM time_scheme_item');
      await this.store.executeSql('DELETE FROM time_scheme');
      await this.store.executeSql('DELETE FROM section_time');
      await this.store.executeSql('DELETE FROM semester');
      const now = Date.now();
      for (let index = 0; index < semesters.length; index++) {
        const semester = semesters[index];
        await this.store.executeSql('INSERT INTO semester ' +
          '(id, name, start_date, end_date, week_count, section_count, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [semester.id, semester.name, semester.startDate, semester.endDate, semester.weekCount,
          semester.sectionCount, now]);
        for (let itemIndex = 0; itemIndex < semester.sectionTimes.length; itemIndex++) {
          const item = semester.sectionTimes[itemIndex];
          await this.store.executeSql('INSERT INTO section_time ' +
            '(semester_id, section_index, start_time, end_time) VALUES (?, ?, ?, ?)',
          [semester.id, item.index, item.start, item.end]);
        }
      }
      for (let index = 0; index < schemes.length; index++) {
        const scheme = schemes[index];
        await this.store.executeSql('INSERT INTO time_scheme ' +
          '(id, semester_id, name, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
        [scheme.id, scheme.semesterId, scheme.name, scheme.createdAt, scheme.updatedAt]);
        for (let itemIndex = 0; itemIndex < scheme.items.length; itemIndex++) {
          const item = scheme.items[itemIndex];
          await this.store.executeSql('INSERT INTO time_scheme_item ' +
            '(scheme_id, section_index, start_time, end_time) VALUES (?, ?, ?, ?)',
          [scheme.id, item.index, item.start, item.end]);
        }
      }
      for (let index = 0; index < tables.length; index++) {
        const table = tables[index];
        await this.store.executeSql('INSERT INTO schedule_table ' +
          '(id, semester_id, name, source, time_scheme_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [table.id, table.semesterId, table.name, table.source, table.timeSchemeId, table.createdAt, table.updatedAt]);
      }
      for (let index = 0; index < courses.length; index++) {
        await this.insertCourse(courses[index], courses[index].tableId, now);
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to restore schedule backup');
    }
  }

  async saveElectricity(snapshot: ElectricitySnapshot): Promise<void> {
    await this.upsertMetric('electricity', snapshot.balance, '', snapshot.source, snapshot.updatedAt);
  }

  async saveSyncResult(result: SyncResult): Promise<void> {
    await this.store.executeSql('INSERT OR REPLACE INTO sync_log ' +
      '(target, state, message, completed_at) VALUES (?, ?, ?, ?)',
    [result.target, result.state, result.message, result.completedAt]);
    for (let i = 0; i < result.changes.added.length; i++) {
      await this.saveChange(result.target, 'added', result.changes.added[i], result.completedAt);
    }
    for (let i = 0; i < result.changes.updated.length; i++) {
      await this.saveChange(result.target, 'updated', result.changes.updated[i], result.completedAt);
    }
    for (let i = 0; i < result.changes.removed.length; i++) {
      await this.saveChange(result.target, 'removed', result.changes.removed[i], result.completedAt);
    }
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
      'assessment_method, notes, color, table_id FROM course ORDER BY name ASC');
    while (rows.goToNextRow()) {
      const course = new Course(rows.getString(0), rows.getString(1), rows.getString(2), []);
      course.code = rows.getString(3);
      course.credits = rows.isColumnNull(4) ? null : rows.getDouble(4);
      course.teacher = rows.getString(5);
      course.location = rows.getString(6);
      course.assessmentMethod = rows.getString(7);
      course.notes = rows.getString(8);
      course.color = rows.getString(9);
      course.tableId = rows.getString(10);
      course.slots = await this.loadSlots(course.id);
      result.push(course);
    }
    rows.close();
    return result;
  }

  async loadScheduleTables(): Promise<ScheduleTable[]> {
    const result: ScheduleTable[] = [];
    const rows = await this.store.querySql('SELECT id, semester_id, name, source, time_scheme_id, created_at, ' +
      'updated_at FROM schedule_table ORDER BY updated_at DESC, name ASC');
    while (rows.goToNextRow()) {
      result.push(new ScheduleTable(rows.getString(0), rows.getString(1), rows.getString(2),
        rows.getString(3) as ScheduleTableSource, rows.getString(4), rows.getLong(5), rows.getLong(6)));
    }
    rows.close();
    return result;
  }

  async loadTimeSchemes(): Promise<TimeScheme[]> {
    const result: TimeScheme[] = [];
    const rows = await this.store.querySql('SELECT id, semester_id, name, created_at, updated_at FROM time_scheme ' +
      'ORDER BY updated_at DESC, name ASC');
    while (rows.goToNextRow()) {
      const id = rows.getString(0);
      result.push(new TimeScheme(id, rows.getString(1), rows.getString(2), await this.loadTimeSchemeItems(id),
        rows.getLong(3), rows.getLong(4)));
    }
    rows.close();
    return result;
  }

  async loadScheduleSnapshot(tableId: string): Promise<ScheduleSnapshot | null> {
    const tables = await this.loadScheduleTables();
    const table = tables.find((value: ScheduleTable) => value.id === tableId);
    if (table === undefined) return null;
    const semesters = await this.loadSemesters();
    const semester = semesters.find((value: Semester) => value.id === table.semesterId);
    const schemes = await this.loadTimeSchemes();
    const scheme = schemes.find((value: TimeScheme) => value.id === table.timeSchemeId);
    if (semester === undefined || scheme === undefined) return null;
    const courses = (await this.loadCourses()).filter((course: Course) => course.tableId === table.id);
    const resolvedSemester = new Semester(semester.id, semester.name, semester.startDate, semester.endDate,
      semester.weekCount, scheme.items.length > 0 ? scheme.items.length : semester.sectionCount, scheme.items);
    return new ScheduleSnapshot(table, resolvedSemester, scheme, courses);
  }

  async cloneAsCustom(tableId: string, name: string): Promise<string> {
    const snapshot = await this.loadScheduleSnapshot(tableId);
    if (snapshot === null) throw new Error('Schedule table does not exist');
    const newTableId = util.generateRandomUUID(true);
    const newSchemeId = util.generateRandomUUID(true);
    const newSemesterId = util.generateRandomUUID(true);
    const semester = new Semester(newSemesterId, name, snapshot.semester.startDate, snapshot.semester.endDate,
      snapshot.semester.weekCount, snapshot.semester.sectionCount, snapshot.semester.sectionTimes.map(
        (item: SectionTime) => new SectionTime(item.index, item.start, item.end)));
    const scheme = new TimeScheme(newSchemeId, newSemesterId, name + '作息', snapshot.timeScheme.items.map(
      (item: SectionTime) => new SectionTime(item.index, item.start, item.end)));
    const table = new ScheduleTable(newTableId, newSemesterId, name, ScheduleTableSource.CUSTOM, newSchemeId);
    const courses: Course[] = snapshot.courses.map((value: Course) =>
      this.cloneCourse(value, newTableId, newSemesterId));
    await this.saveCustomTable(table, semester, scheme, courses);
    return newTableId;
  }

  async saveCustomTable(table: ScheduleTable, semester: Semester, scheme: TimeScheme,
    courses: Course[]): Promise<void> {
    if (table.source === ScheduleTableSource.CAMPUS) throw new Error('Campus schedule is read-only');
    this.store.beginTransaction();
    try {
      const now = Date.now();
      await this.store.executeSql('INSERT OR REPLACE INTO semester ' +
        '(id, name, start_date, end_date, week_count, section_count, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
      [semester.id, semester.name, semester.startDate, semester.endDate, semester.weekCount,
        semester.sectionCount, now]);
      await this.store.executeSql('INSERT OR REPLACE INTO time_scheme ' +
        '(id, semester_id, name, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
      [scheme.id, semester.id, scheme.name, scheme.createdAt, now]);
      await this.store.executeSql('DELETE FROM time_scheme_item WHERE scheme_id = ?', [scheme.id]);
      for (let itemIndex = 0; itemIndex < scheme.items.length; itemIndex++) {
        const item = scheme.items[itemIndex];
        await this.store.executeSql('INSERT INTO time_scheme_item ' +
          '(scheme_id, section_index, start_time, end_time) VALUES (?, ?, ?, ?)',
        [scheme.id, item.index, item.start, item.end]);
      }
      await this.store.executeSql('INSERT OR REPLACE INTO schedule_table ' +
        '(id, semester_id, name, source, time_scheme_id, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
      [table.id, semester.id, table.name, table.source, scheme.id, table.createdAt, now]);
      await this.store.executeSql('DELETE FROM course_slot WHERE course_id IN ' +
        '(SELECT id FROM course WHERE table_id = ?)', [table.id]);
      await this.store.executeSql('DELETE FROM course WHERE table_id = ?', [table.id]);
      for (let courseIndex = 0; courseIndex < courses.length; courseIndex++) {
        await this.insertCourse(courses[courseIndex], table.id, now);
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to save custom schedule');
    }
  }

  async deleteCustomTable(tableId: string): Promise<void> {
    const tables = await this.loadScheduleTables();
    const table = tables.find((value: ScheduleTable) => value.id === tableId);
    if (table === undefined) return;
    if (table.source === ScheduleTableSource.CAMPUS) throw new Error('Campus schedule cannot be deleted');
    this.store.beginTransaction();
    try {
      await this.store.executeSql('DELETE FROM course_slot WHERE course_id IN ' +
        '(SELECT id FROM course WHERE table_id = ?)', [tableId]);
      await this.store.executeSql('DELETE FROM course WHERE table_id = ?', [tableId]);
      await this.store.executeSql('DELETE FROM schedule_table WHERE id = ?', [tableId]);
      const references = await this.store.querySql('SELECT COUNT(*) FROM schedule_table WHERE time_scheme_id = ?',
        [table.timeSchemeId]);
      const count = references.goToFirstRow() ? references.getLong(0) : 0;
      references.close();
      if (count === 0) {
        await this.store.executeSql('DELETE FROM time_scheme_item WHERE scheme_id = ?', [table.timeSchemeId]);
        await this.store.executeSql('DELETE FROM time_scheme WHERE id = ?', [table.timeSchemeId]);
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw new Error('Failed to delete custom schedule');
    }
  }

  async loadCardSnapshot(): Promise<CardSnapshot | null> {
    const rows = await this.store.querySql('SELECT payload FROM card_snapshot WHERE snapshot_key = ?', ['current']);
    let value: CardSnapshot | null = null;
    if (rows.goToFirstRow()) {
      try {
        value = JSON.parse(rows.getString(0)) as CardSnapshot;
      } catch (error) {
        value = null;
      }
    }
    rows.close();
    return value;
  }

  async saveCardSnapshot(snapshot: CardSnapshot): Promise<void> {
    await this.store.executeSql('INSERT OR REPLACE INTO card_snapshot ' +
      '(snapshot_key, payload, updated_at) VALUES (?, ?, ?)', ['current', JSON.stringify(snapshot), snapshot.updatedAt]);
  }

  async clearPrivateData(): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql('DELETE FROM course_slot');
      await this.store.executeSql('DELETE FROM course');
      await this.store.executeSql('DELETE FROM schedule_table');
      await this.store.executeSql('DELETE FROM time_scheme_item');
      await this.store.executeSql('DELETE FROM time_scheme');
      await this.store.executeSql('DELETE FROM card_snapshot');
      await this.store.executeSql('DELETE FROM section_time');
      await this.store.executeSql('DELETE FROM semester');
      await this.store.executeSql('DELETE FROM grade');
      await this.store.executeSql('DELETE FROM metric_snapshot');
      await this.store.executeSql('DELETE FROM sync_log');
      await this.store.executeSql('DELETE FROM change_log');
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
      'teacher, location, time_mode, custom_start_time, custom_end_time FROM course_slot WHERE course_id = ? ' +
      'ORDER BY day_of_week, start_section', [courseId]);
    while (rows.goToNextRow()) {
      const weeks: number[] = rows.getString(1).split(',').filter((value: string) => value.length > 0)
        .map((value: string) => Number(value));
      const slot = new CourseSlot(rows.getString(0), courseId, weeks, rows.getLong(2), rows.getLong(3),
        rows.getLong(4), rows.getString(5), rows.getString(6));
      slot.timeMode = rows.getString(7) as SlotTimeMode;
      slot.customStartTime = rows.getString(8);
      slot.customEndTime = rows.getString(9);
      result.push(slot);
    }
    rows.close();
    return result;
  }

  private async loadTimeSchemeItems(schemeId: string): Promise<SectionTime[]> {
    const result: SectionTime[] = [];
    const rows = await this.store.querySql('SELECT section_index, start_time, end_time FROM time_scheme_item ' +
      'WHERE scheme_id = ? ORDER BY section_index', [schemeId]);
    while (rows.goToNextRow()) {
      result.push(new SectionTime(rows.getLong(0), rows.getString(1), rows.getString(2)));
    }
    rows.close();
    return result;
  }

  private async insertCourse(course: Course, tableId: string, updatedAt: number): Promise<void> {
    await this.store.executeSql('INSERT INTO course ' +
      '(id, semester_id, name, code, credits, teacher, location, assessment_method, notes, color, table_id, updated_at) ' +
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
    [course.id, course.semesterId, course.name, course.code, course.credits, course.teacher, course.location,
      course.assessmentMethod, course.notes, course.color, tableId, updatedAt]);
    for (let index = 0; index < course.slots.length; index++) {
      const slot = course.slots[index];
      await this.store.executeSql('INSERT INTO course_slot ' +
        '(id, course_id, week_indexes, day_of_week, start_section, end_section, teacher, location, time_mode, ' +
        'custom_start_time, custom_end_time) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [slot.id, course.id, slot.weekIndexes.join(','), slot.dayOfWeek, slot.startSection, slot.endSection,
        slot.teacher, slot.location, slot.timeMode, slot.customStartTime, slot.customEndTime]);
    }
  }

  private cloneCourse(source: Course, tableId: string, semesterId: string): Course {
    const id = util.generateRandomUUID(true);
    const slots = source.slots.map((value: CourseSlot) => {
      const slot = new CourseSlot(util.generateRandomUUID(true), id, value.weekIndexes.slice(), value.dayOfWeek,
        value.startSection, value.endSection, value.teacher, value.location);
      slot.timeMode = value.timeMode;
      slot.customStartTime = value.customStartTime;
      slot.customEndTime = value.customEndTime;
      return slot;
    });
    const course = new Course(id, semesterId, source.name, slots);
    course.tableId = tableId;
    course.code = source.code;
    course.credits = source.credits;
    course.teacher = source.teacher;
    course.location = source.location;
    course.assessmentMethod = source.assessmentMethod;
    course.notes = source.notes;
    course.color = source.color;
    return course;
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

  private async saveChange(target: string, type: string, key: string, createdAt: number): Promise<void> {
    await this.store.executeSql('INSERT INTO change_log (target, change_type, item_key, created_at) ' +
      'VALUES (?, ?, ?, ?)', [target, type, key, createdAt]);
  }
}
