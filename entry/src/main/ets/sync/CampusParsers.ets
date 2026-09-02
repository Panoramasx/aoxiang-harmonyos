import { BusinessRules } from '../domain/BusinessRules';
import { Course, CourseSlot, ElectricitySnapshot, GradeRecord, SectionTime, Semester } from '../domain/Models';

interface RawCourseInfo {
  nameZh?: string;
  name?: string;
  credits?: number;
  credit?: number | string;
  creditHours?: number | string;
}

interface RawGrade {
  published?: boolean;
  course?: RawCourseInfo;
  lessonNameZh?: string;
  gp?: number;
  gradePoint?: number | string;
  point?: number | string;
  gaGrade?: string | number;
  score?: string | number;
  scoreValue?: string | number;
  grade?: string | number;
  gradeDetail?: string;
  courseTypeName?: string;
  semesterId?: string | number;
}

interface GradeApiResponse {
  semesterId2studentGrades?: Record<string, RawGrade[]>;
}

interface GradeCollectionPayload {
  gradeResponses?: Array<GradeApiResponse | null>;
  gpaResponse?: Object;
  successfulSemesterIds?: string[];
  failedSemesterIds?: string[];
}

interface GpaDto {
  gpa?: number;
  avgGpa?: number;
  cumulativeGpa?: number;
}

interface RawSemester {
  id?: string | number;
  nameZh?: string;
  name?: string;
  code?: string;
  startDate?: string;
  endDate?: string;
}

interface RawActivity {
  courseId?: string | number;
  courseName?: string;
  courseCode?: string;
  weekday?: number;
  startUnit?: number;
  endUnit?: number;
  weekIndexes?: number[];
  campus?: string;
  building?: string;
  room?: string;
  teachers?: Array<string | RawTeacher>;
}

interface RawTeacher {
  nameZh?: string;
  name?: string;
  teacherName?: string;
}

interface StudentTableVm {
  activities?: RawActivity[];
}

interface PrintData {
  studentTableVm?: StudentTableVm;
}

interface ScheduleCollectionPayload {
  semester?: RawSemester;
  printData?: PrintData;
}

interface ElectricityResponse {
  balance?: number | string;
  value?: number | string;
  response?: ElectricityResponse;
  map?: ElectricityMap;
}

interface ElectricityMap {
  showData?: Object;
}

export class ParsedGrades {
  grades: GradeRecord[];
  gpa: number | null;
  successfulSemesterIds: string[];
  failedSemesterIds: string[];

  constructor(grades: GradeRecord[], gpa: number | null, successfulSemesterIds: string[] = [],
    failedSemesterIds: string[] = []) {
    this.grades = grades;
    this.gpa = gpa;
    this.successfulSemesterIds = successfulSemesterIds;
    this.failedSemesterIds = failedSemesterIds;
  }
}

export class ParsedSchedule {
  semesters: Semester[];
  courses: Course[];

  constructor(semesters: Semester[], courses: Course[]) {
    this.semesters = semesters;
    this.courses = courses;
  }
}

export class CampusParsers {
  static parseGrades(raw: string): ParsedGrades {
    const payload = JSON.parse(raw) as GradeCollectionPayload;
    const grades: GradeRecord[] = [];
    const responses = payload.gradeResponses === undefined ? [] : payload.gradeResponses;
    const usableResponses = responses.filter((value: GradeApiResponse | null) => value !== null);
    if (usableResponses.length === 0) {
      throw new Error('所有学期成绩读取失败，已保留上次有效数据');
    }
    responses.forEach((response: GradeApiResponse | null) => {
      if (response === null) {
        return;
      }
      const groups = response.semesterId2studentGrades;
      if (groups === undefined) {
        return;
      }
      Object.keys(groups).forEach((semesterId: string) => {
        const rows = groups[semesterId];
        rows.forEach((row: RawGrade, index: number) => {
          if (row.published === false) {
            return;
          }
          const courseInfo = row.course;
          const name = courseInfo?.nameZh ?? courseInfo?.name ?? row.lessonNameZh ?? '';
          if (name.trim().length === 0) {
            return;
          }
          const score = CampusParsers.parseOptionalNumber(row.gaGrade ?? row.score ?? row.scoreValue ?? row.grade);
          const point = CampusParsers.parseOptionalNumber(row.gp ?? row.gradePoint ?? row.point);
          const credits = CampusParsers.parseOptionalNumber(courseInfo?.credits ?? courseInfo?.credit ??
            courseInfo?.creditHours) ?? 0;
          const id = semesterId + ':' + index + ':' + BusinessRules.normalizeCourseName(name);
          grades.push(new GradeRecord(id, name, credits, point, score, row.courseTypeName ?? '课程',
            CampusParsers.cleanHtml(row.gradeDetail ?? ''), semesterId));
        });
      });
    });
    if (grades.length === 0) {
      throw new Error('成绩响应未包含有效课程，已保留上一次数据');
    }
    return new ParsedGrades(BusinessRules.keepHighestGrades(grades), CampusParsers.parseGpa(payload.gpaResponse),
      payload.successfulSemesterIds ?? [], payload.failedSemesterIds ?? []);
  }

  static parseSchedule(raw: string): ParsedSchedule {
    const payload = JSON.parse(raw) as ScheduleCollectionPayload;
    if (payload.semester === undefined || payload.printData === undefined) {
      throw new Error('课表响应缺少学期或打印数据');
    }
    const source = payload.semester;
    const id = String(source.id ?? 'semester-current');
    const activities = payload.printData.studentTableVm?.activities ?? [];
    const maxWeek = activities.reduce((value: number, activity: RawActivity) =>
      Math.max(value, ...(activity.weekIndexes ?? [1])), 1);
    const startDate = source.startDate ?? BusinessRules.localDateKey(new Date());
    const endDate = CampusParsers.effectiveEndDate(startDate, activities, source.endDate ?? '');
    const semester = new Semester(id, source.nameZh ?? source.name ?? source.code ?? '当前学期', startDate,
      endDate, Math.max(2, maxWeek), 13, CampusParsers.defaultSectionTimes());
    const courses: Course[] = [];
    activities.forEach((activity: RawActivity, index: number) => {
      const name = activity.courseName ?? '';
      const location = CampusParsers.joinUnique([activity.campus ?? '', activity.building ?? '', activity.room ?? '']);
      if (name.length === 0 || CampusParsers.containsOnline(name) || CampusParsers.containsOnline(location)) {
        return;
      }
      const courseId = id + ':' + String(activity.courseId ?? activity.courseCode ??
        BusinessRules.normalizeCourseName(name));
      const teachers = CampusParsers.teacherNames(activity.teachers ?? []);
      const slot = new CourseSlot(courseId + ':slot:' + index, courseId, activity.weekIndexes ?? [],
        activity.weekday ?? 1, activity.startUnit ?? 1, activity.endUnit ?? activity.startUnit ?? 1,
        teachers, location);
      const existing = courses.find((value: Course) => value.id === courseId);
      if (existing === undefined) {
        const course = new Course(courseId, id, name, [slot]);
        course.code = activity.courseCode ?? '';
        course.teacher = teachers;
        course.location = location;
        courses.push(course);
      } else {
        existing.slots.push(slot);
        existing.teacher = CampusParsers.joinUnique([existing.teacher, teachers]);
        existing.location = CampusParsers.joinUnique([existing.location, location]);
      }
    });
    return new ParsedSchedule([semester], courses);
  }

  static parseElectricity(raw: string): ElectricitySnapshot {
    let parsed: Object = JSON.parse(raw) as Object;
    // ArkWeb may return the collector payload as a JSON string (and some
    // versions wrap it one additional time). Unwrap before looking at the
    // portal's map.showData structure.
    for (let depth = 0; depth < 2 && typeof parsed === 'string'; depth++) {
      parsed = JSON.parse(parsed as string) as Object;
    }
    const payload = parsed as ElectricityResponse;
    let value = CampusParsers.parseElectricityNumber(payload.balance ?? payload.value ??
      payload.response?.balance ?? payload.response?.value ??
      CampusParsers.showDataValue(payload.map?.showData));
    if (value === undefined) {
      value = CampusParsers.findElectricityValue(raw);
    }
    if (value === undefined || !Number.isFinite(value) || value < 0 || value >= 100000) {
      throw new Error('电费余额格式无效');
    }
    return new ElectricitySnapshot(value, 'yktapp.nwpu.edu.cn');
  }

  static parseGpa(response?: Object): number | null {
    if (response === undefined) {
      return null;
    }
    let parsed: Object = response;
    // The ArkWeb bridge can double-encode a JSON response. Decode it before
    // matching keys; otherwise escaped quotes hide the GPA field.
    for (let depth = 0; depth < 2 && typeof parsed === 'string'; depth++) {
      try {
        parsed = JSON.parse(parsed as string) as Object;
      } catch (_) {
        break;
      }
    }
    if (typeof parsed === 'number' && Number.isFinite(parsed) && parsed >= 0 && parsed <= 5) {
      return parsed;
    }
    const serialized = JSON.stringify(parsed);
    // The portal has returned both camelCase and snake_case keys over time.
    const key = '(?:[A-Za-z][A-Za-z0-9_-]*gpa[A-Za-z0-9_-]*|gpa|avgGpa|avg_gpa|averageGpa|average_gpa|studentGpa|student_gpa|' +
      'cumulativeGpa|cumulative_gpa|gradePointAverage|grade_point_average|' +
      'averageGradePoint|average_grade_point|personalGpa|personal_gpa|myGpa|my_gpa|' +
      'gpaValue|gpa_value|gpaScore|gpa_score|averagePoint|average_point|' +
      '平均绩点|平均学分绩点|累计平均学分绩点)';
    const matcher = new RegExp('"' + key + '"\\s*:\\s*"?([^",}\\]]+)', 'ig');
    let match = matcher.exec(serialized);
    while (match !== null) {
      const valueMatch = String(match[1]).match(/(?:^|[^0-9])(\d(?:\.\d{1,4})?)(?:[^0-9]|$)/);
      if (valueMatch !== null) {
        const value = Number(valueMatch[1]);
        if (Number.isFinite(value) && value >= 0 && value <= 5) return value;
      }
      match = matcher.exec(serialized);
    }
    return null;
  }

  static cleanHtml(raw: string): string {
    return raw.replace(/&nbsp;/g, ' ').replace(/&quot;/g, '"').replace(/&#39;|&#x27;/g, "'")
      .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&')
      .replace(/<br\s*\/?>/gi, ' ').replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim();
  }

  private static parseOptionalNumber(value?: string | number | Object): number | null {
    if (value === undefined) {
      return null;
    }
    if (typeof value === 'object' && value !== null) {
      const objectValue = value as Record<string, string | number>;
      const nested = objectValue.value ?? objectValue.score ?? objectValue.point ?? objectValue.number ??
        objectValue.text;
      return nested === undefined ? null : CampusParsers.parseOptionalNumber(nested);
    }
    const parsed = typeof value === 'number' ? value : Number(String(value).replace(/[^0-9.\-]/g, ''));
    return Number.isFinite(parsed) ? parsed : null;
  }

  private static containsOnline(value: string): boolean {
    return value.includes('网课') || value.includes('线上') || value.includes('在线');
  }

  private static joinUnique(values: string[]): string {
    const result: string[] = [];
    values.forEach((value: string) => {
      const trimmed = value.trim();
      if (trimmed.length > 0 && !result.includes(trimmed)) {
        result.push(trimmed);
      }
    });
    return result.join(' ');
  }

  private static addDays(date: string, days: number): string {
    const value = new Date(date + 'T00:00:00');
    value.setDate(value.getDate() + days);
    return BusinessRules.localDateKey(value);
  }

  private static effectiveEndDate(startDate: string, activities: RawActivity[], fallback: string): string {
    if (startDate.length === 0) return fallback;
    const start = new Date(startDate + 'T00:00:00');
    if (!Number.isFinite(start.getTime())) return fallback;
    const weekday = start.getDay();
    start.setDate(start.getDate() - (weekday === 0 ? 6 : weekday - 1));
    let lastOffset = 13;
    activities.forEach((activity: RawActivity) => {
      const day = activity.weekday ?? 0;
      if (day < 1 || day > 7) return;
      (activity.weekIndexes ?? []).forEach((week: number) => {
        if (Number.isFinite(week) && week > 0) lastOffset = Math.max(lastOffset, (week - 1) * 7 + day - 1);
      });
    });
    return CampusParsers.addDays(BusinessRules.localDateKey(start), lastOffset);
  }

  private static teacherNames(values: Array<string | RawTeacher>): string {
    const names: string[] = [];
    values.forEach((value: string | RawTeacher) => {
      const name = typeof value === 'string' ? value : value.nameZh ?? value.name ?? value.teacherName ?? '';
      const trimmed = name.trim();
      if (trimmed.length > 0 && !names.includes(trimmed)) names.push(trimmed);
    });
    return names.join('、');
  }

  private static findElectricityValue(raw: string): number | undefined {
    const labels: string[] = ['当前剩余电量', '剩余电量', '电量余额', '电费余额', '剩余电费', '剩余金额'];
    for (let i = 0; i < labels.length; i++) {
      const index = raw.indexOf(labels[i]);
      if (index < 0) continue;
      const fragment = raw.substring(index, Math.min(raw.length, index + 360));
      const direct = fragment.match(/^[^:]{0,24}:\s*"?[^\d-]{0,12}(-?\d+(?:\.\d+)?)/);
      const named = fragment.match(/"(?:value|val|data|amount|balance|showValue|remain(?:ing)?(?:Power|Fee|Amount)?|electric(?:ity)?(?:Balance|Fee)?)"\s*:\s*"?[^\d-]{0,12}(-?\d+(?:\.\d+)?)/i);
      const match = direct ?? named;
      if (match !== null) {
        const value = Number(match[1]);
        if (Number.isFinite(value) && value >= 0 && value < 100000) return value;
      }
    }
    return undefined;
  }

  private static showDataValue(showData?: Object): number | undefined {
    if (showData === undefined || showData === null) return undefined;
    const serialized = JSON.stringify(showData);
    const labels = '(?:当前剩余电量|剩余电量|电量余额|电费余额|剩余电费|剩余金额|' +
      'remaining(?:Power|Fee|Amount)|remain(?:Power|Fee|Amount)|electric(?:ity)?(?:Balance|Fee))';
    const matcher = new RegExp('"' + labels + '"\\s*:\\s*"?[^\\d-]{0,12}(-?\\d+(?:\\.\\d+)?)', 'i');
    const match = matcher.exec(serialized);
    if (match === null) return undefined;
    const value = Number(match[1]);
    return Number.isFinite(value) && value >= 0 && value < 100000 ? value : undefined;
  }

  private static parseElectricityNumber(raw?: number | string): number | undefined {
    if (raw === undefined) return undefined;
    const match = String(raw).match(/-?\d+(?:\.\d+)?/);
    if (match === null) return undefined;
    const value = Number(match[0]);
    return Number.isFinite(value) ? value : undefined;
  }

  private static defaultSectionTimes(): SectionTime[] {
    const source: string[][] = [
      ['08:30', '09:15'], ['09:25', '10:10'], ['10:30', '11:15'], ['11:25', '12:10'],
      ['12:20', '13:05'], ['13:05', '13:50'], ['14:00', '14:45'], ['14:55', '15:40'],
      ['16:00', '16:45'], ['16:55', '17:40'], ['19:00', '19:45'], ['19:55', '20:40'],
      ['20:40', '21:25']
    ];
    return source.map((value: string[], index: number) => new SectionTime(index + 1, value[0], value[1]));
  }
}
