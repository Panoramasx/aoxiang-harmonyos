import { BusinessRules } from '../domain/BusinessRules';
import { Course, CourseSlot, ElectricitySnapshot, GradeRecord, SectionTime, Semester } from '../domain/Models';

interface RawCourseInfo {
  nameZh?: string;
  credits?: number;
}

interface RawGrade {
  published?: boolean;
  course?: RawCourseInfo;
  lessonNameZh?: string;
  gp?: number;
  gaGrade?: string | number;
  gradeDetail?: string;
  courseTypeName?: string;
  semesterId?: string | number;
}

interface GradeApiResponse {
  semesterId2studentGrades?: Record<string, RawGrade[]>;
}

interface GradeCollectionPayload {
  gradeResponses?: GradeApiResponse[];
  gpaResponse?: GpaResponse;
}

interface GpaDto {
  gpa?: number;
  avgGpa?: number;
  cumulativeGpa?: number;
}

interface GpaResponse {
  stdGpaRankDto?: GpaDto;
  data?: GpaDto;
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
  courseName?: string;
  courseCode?: string;
  weekday?: number;
  startUnit?: number;
  endUnit?: number;
  weekIndexes?: number[];
  campus?: string;
  building?: string;
  room?: string;
  teachers?: string[];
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
  balance?: number;
  value?: number;
}

export class ParsedGrades {
  grades: GradeRecord[];
  gpa: number | null;

  constructor(grades: GradeRecord[], gpa: number | null) {
    this.grades = grades;
    this.gpa = gpa;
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
    responses.forEach((response: GradeApiResponse) => {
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
          const name = courseInfo?.nameZh ?? row.lessonNameZh ?? '';
          if (name.trim().length === 0) {
            return;
          }
          const score = CampusParsers.parseOptionalNumber(row.gaGrade);
          const point = row.gp === undefined || !Number.isFinite(row.gp) ? null : row.gp;
          const credits = courseInfo?.credits ?? 0;
          const id = semesterId + ':' + index + ':' + BusinessRules.normalizeCourseName(name);
          grades.push(new GradeRecord(id, name, credits, point, score, row.courseTypeName ?? '课程',
            CampusParsers.cleanHtml(row.gradeDetail ?? ''), semesterId));
        });
      });
    });
    return new ParsedGrades(BusinessRules.keepHighestGrades(grades), CampusParsers.parseGpa(payload.gpaResponse));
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
    const startDate = source.startDate ?? new Date().toISOString().substring(0, 10);
    const endDate = source.endDate ?? CampusParsers.addDays(startDate, Math.max(14, maxWeek * 7) - 1);
    const semester = new Semester(id, source.nameZh ?? source.name ?? source.code ?? '当前学期', startDate,
      endDate, Math.max(2, maxWeek), 13, CampusParsers.defaultSectionTimes());
    const courses: Course[] = [];
    activities.forEach((activity: RawActivity, index: number) => {
      const name = activity.courseName ?? '';
      const location = CampusParsers.joinUnique([activity.campus ?? '', activity.building ?? '', activity.room ?? '']);
      if (name.length === 0 || CampusParsers.containsOnline(name) || CampusParsers.containsOnline(location)) {
        return;
      }
      const courseId = id + ':' + (activity.courseCode ?? name) + ':' + index;
      const teachers = (activity.teachers ?? []).join('、');
      const slot = new CourseSlot(courseId + ':slot', courseId, activity.weekIndexes ?? [],
        activity.weekday ?? 1, activity.startUnit ?? 1, activity.endUnit ?? activity.startUnit ?? 1,
        teachers, location);
      const course = new Course(courseId, id, name, [slot]);
      course.code = activity.courseCode ?? '';
      course.teacher = teachers;
      course.location = location;
      courses.push(course);
    });
    return new ParsedSchedule([semester], courses);
  }

  static parseElectricity(raw: string): ElectricitySnapshot {
    const payload = JSON.parse(raw) as ElectricityResponse;
    const value = payload.balance ?? payload.value;
    if (value === undefined || !Number.isFinite(value) || value < 0 || value >= 100000) {
      throw new Error('电费余额格式无效');
    }
    return new ElectricitySnapshot(value, 'yktapp.nwpu.edu.cn');
  }

  static parseGpa(response?: GpaResponse): number | null {
    if (response === undefined) {
      return null;
    }
    const candidates: Array<number | undefined> = [response.stdGpaRankDto?.gpa, response.gpa,
      response.avgGpa, response.cumulativeGpa, response.data?.gpa, response.data?.avgGpa,
      response.data?.cumulativeGpa];
    const value = candidates.find((candidate: number | undefined) =>
      candidate !== undefined && Number.isFinite(candidate) && candidate >= 0 && candidate <= 5);
    return value === undefined ? null : value;
  }

  static cleanHtml(raw: string): string {
    return raw.replace(/&nbsp;/g, ' ').replace(/&quot;/g, '"').replace(/&#39;|&#x27;/g, "'")
      .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&')
      .replace(/<br\s*\/?>/gi, ' ').replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim();
  }

  private static parseOptionalNumber(value?: string | number): number | null {
    if (value === undefined) {
      return null;
    }
    const parsed = typeof value === 'number' ? value : Number(value.replace(/[^0-9.\-]/g, ''));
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
    return value.toISOString().substring(0, 10);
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
