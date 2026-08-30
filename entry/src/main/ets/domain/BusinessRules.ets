import { Course, CourseSlot, GradeRecord, SectionTime, Semester } from './Models';

export class BusinessRules {
  private static readonly FRIENDSHIP_SUMMER: string[][] = [
    ['08:00', '08:50'], ['09:00', '09:50'], ['10:10', '11:00'], ['11:10', '12:00'],
    ['12:20', '13:05'], ['13:05', '13:50'], ['14:30', '15:20'], ['15:30', '16:20'],
    ['16:40', '17:30'], ['17:40', '18:30'], ['19:30', '20:20'], ['20:30', '21:20'],
    ['21:30', '22:20']
  ];
  private static readonly FRIENDSHIP_WINTER: string[][] = [
    ['08:00', '08:50'], ['09:00', '09:50'], ['10:10', '11:00'], ['11:10', '12:00'],
    ['12:20', '13:05'], ['13:05', '13:50'], ['14:00', '14:50'], ['15:00', '15:50'],
    ['16:10', '17:00'], ['17:10', '18:00'], ['19:00', '19:50'], ['20:00', '20:50'],
    ['21:00', '21:50']
  ];

  static keepHighestGrades(records: GradeRecord[]): GradeRecord[] {
    const result: GradeRecord[] = [];
    records.forEach((candidate: GradeRecord) => {
      const key = BusinessRules.normalizeCourseName(candidate.course);
      const index = result.findIndex((value: GradeRecord) =>
        BusinessRules.normalizeCourseName(value.course) === key);
      if (index < 0) {
        result.push(candidate);
      } else if (BusinessRules.isHigherGrade(candidate, result[index])) {
        result[index] = candidate;
      }
    });
    return result;
  }

  static weightedScore(records: GradeRecord[]): number | null {
    let weighted: number = 0;
    let credits: number = 0;
    records.forEach((grade: GradeRecord) => {
      if (grade.score !== null && grade.credits > 0) {
        weighted += grade.score * grade.credits;
        credits += grade.credits;
      }
    });
    return credits > 0 ? weighted / credits : null;
  }

  static isElectricitySettlementTime(time: Date = new Date()): boolean {
    return time.getHours() === 0;
  }

  static compactWeeks(weeks: number[]): string {
    if (weeks.length === 0) {
      return '';
    }
    const values = weeks.slice().sort((a: number, b: number) => a - b)
      .filter((value: number, index: number, array: number[]) => index === 0 || value !== array[index - 1]);
    const parts: string[] = [];
    let start = values[0];
    let end = values[0];
    for (let i = 1; i <= values.length; i++) {
      if (i < values.length && values[i] === end + 1) {
        end = values[i];
      } else {
        parts.push(start === end ? `${start}` : `${start}~${end}`);
        if (i < values.length) {
          start = values[i];
          end = values[i];
        }
      }
    }
    return parts.join(',') + '周';
  }

  static currentWeek(semester: Semester, time: Date = new Date()): number {
    const start = new Date(semester.startDate + 'T00:00:00');
    const day = 24 * 60 * 60 * 1000;
    const week = Math.floor((time.getTime() - start.getTime()) / (7 * day)) + 1;
    return Math.max(1, Math.min(semester.weekCount, week));
  }

  static coursesForDate(courses: Course[], semester: Semester, date: Date): Course[] {
    const week = BusinessRules.currentWeek(semester, date);
    const day = date.getDay() === 0 ? 7 : date.getDay();
    return courses.filter((course: Course) => course.semesterId === semester.id &&
      course.slots.some((slot: CourseSlot) => slot.dayOfWeek === day && slot.weekIndexes.includes(week)));
  }

  static sectionTime(semester: Semester, section: number, location: string, date: Date): SectionTime | null {
    if (section < 1) {
      return null;
    }
    if (location.includes('友谊')) {
      const month = date.getMonth() + 1;
      const source = month >= 5 && month <= 9 ? BusinessRules.FRIENDSHIP_SUMMER : BusinessRules.FRIENDSHIP_WINTER;
      if (section <= source.length) {
        return new SectionTime(section, source[section - 1][0], source[section - 1][1]);
      }
    }
    const value = semester.sectionTimes.find((item: SectionTime) => item.index === section);
    return value === undefined ? null : value;
  }

  static normalizeCourseName(value: string): string {
    return value.trim().replace(/\s+/g, ' ').toLocaleLowerCase();
  }

  private static isHigherGrade(candidate: GradeRecord, current: GradeRecord): boolean {
    if (candidate.score !== null || current.score !== null) {
      if (candidate.score === null) {
        return false;
      }
      if (current.score === null) {
        return true;
      }
      if (candidate.score !== current.score) {
        return candidate.score > current.score;
      }
    }
    return candidate.point !== null && (current.point === null || candidate.point > current.point);
  }
}
