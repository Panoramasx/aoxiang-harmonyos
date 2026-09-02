import { Course, CourseSlot, GradeRecord, ResolvedCourseInterval, SectionTime, Semester, SlotTimeMode } from './Models';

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

  /**
   * Computes a conservative GPA fallback when the portrait endpoint is empty.
   * The official point values are already normalized to the 0–5 scale; rows
   * without a point or credits are excluded instead of inventing a value.
   */
  static gpaFromGrades(records: GradeRecord[]): number | null {
    let weighted = 0;
    let credits = 0;
    records.forEach((grade: GradeRecord) => {
      if (grade.point !== null && Number.isFinite(grade.point) && grade.point >= 0 &&
        grade.point <= 5 && grade.credits > 0) {
        weighted += grade.point * grade.credits;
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

  /**
   * Parses the portal's mixed week syntax. Each comma-separated segment owns
   * its odd/even marker, so `4~6(双),7~9(单)周` becomes 4, 6, 7 and 9.
   */
  static parseWeekExpression(raw: string, maxWeek: number = 53): number[] {
    const values: number[] = [];
    const normalized = (raw || '').replace(/第/g, '').replace(/周/g, '')
      .replace(/（/g, '(').replace(/）/g, ')').replace(/~/g, '-');
    normalized.split(/[,，、;]/).forEach((rawPart: string) => {
      const part = rawPart.trim();
      if (part.length === 0) return;
      const odd = part.includes('(单)') || part.includes('单');
      const even = part.includes('(双)') || part.includes('双');
      const numeric = part.replace(/\s/g, '').replace(/\((?:单|双)\)/g, '')
        .replace(/单|双/g, '');
      const bounds = numeric.match(/(\d+)(?:-(\d+))?/);
      if (bounds === null) return;
      const start = Number(bounds[1]);
      const end = bounds[2] === undefined ? start : Number(bounds[2]);
      if (!Number.isInteger(start) || !Number.isInteger(end) || start < 1 || end < start) return;
      for (let week = start; week <= Math.min(end, maxWeek); week++) {
        if (odd && week % 2 === 0 || even && week % 2 !== 0) continue;
        if (!values.includes(week)) values.push(week);
      }
    });
    return values.sort((left: number, right: number) => left - right);
  }

  static slotTimeRange(semester: Semester, slot: CourseSlot, fallbackLocation: string,
    date: Date): string {
    if (slot.timeMode === SlotTimeMode.CLOCK && BusinessRules.validClockRange(
      slot.customStartTime, slot.customEndTime)) {
      return slot.customStartTime + '–' + slot.customEndTime;
    }
    const location = slot.location || fallbackLocation;
    const start = BusinessRules.sectionTime(semester, slot.startSection, location, date);
    const end = BusinessRules.sectionTime(semester, slot.endSection, location, date);
    if (start === null || end === null) return '';
    return start.start + '–' + end.end;
  }

  static resolveInterval(course: Course, slot: CourseSlot, semester: Semester,
    date: Date): ResolvedCourseInterval | null {
    if (slot.timeMode === SlotTimeMode.CLOCK) {
      const start = BusinessRules.clockMinute(slot.customStartTime);
      const end = BusinessRules.clockMinute(slot.customEndTime);
      return start >= 0 && end > start ? new ResolvedCourseInterval(course, slot, start, end) : null;
    }
    const startSection = BusinessRules.sectionTime(semester, slot.startSection,
      slot.location || course.location, date);
    const endSection = BusinessRules.sectionTime(semester, slot.endSection,
      slot.location || course.location, date);
    if (startSection === null || endSection === null) return null;
    const start = BusinessRules.clockMinute(startSection.start);
    const end = BusinessRules.clockMinute(endSection.end);
    return start >= 0 && end > start ? new ResolvedCourseInterval(course, slot, start, end) : null;
  }

  static slotStartUnit(semester: Semester, course: Course, slot: CourseSlot, date: Date): number {
    if (slot.timeMode === SlotTimeMode.SECTION) return Math.max(0, slot.startSection - 1);
    const interval = BusinessRules.resolveInterval(course, slot, semester, date);
    const bounds = BusinessRules.schemeBounds(semester);
    if (interval === null || bounds[1] <= bounds[0]) return Math.max(0, slot.startSection - 1);
    return Math.max(0, Math.min(semester.sectionCount,
      (interval.startMinute - bounds[0]) / (bounds[1] - bounds[0]) * semester.sectionCount));
  }

  static slotEndUnit(semester: Semester, course: Course, slot: CourseSlot, date: Date): number {
    if (slot.timeMode === SlotTimeMode.SECTION) return Math.max(slot.startSection, slot.endSection);
    const interval = BusinessRules.resolveInterval(course, slot, semester, date);
    const bounds = BusinessRules.schemeBounds(semester);
    if (interval === null || bounds[1] <= bounds[0]) return Math.max(slot.startSection, slot.endSection);
    return Math.max(0, Math.min(semester.sectionCount,
      (interval.endMinute - bounds[0]) / (bounds[1] - bounds[0]) * semester.sectionCount));
  }

  static clockMinute(value: string): number {
    const matched = value.match(/^(\d{2}):(\d{2})$/);
    if (matched === null) return -1;
    const hour = Number(matched[1]);
    const minute = Number(matched[2]);
    return hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59 ? hour * 60 + minute : -1;
  }

  static validClockRange(start: string, end: string): boolean {
    const startMinute = BusinessRules.clockMinute(start);
    const endMinute = BusinessRules.clockMinute(end);
    return startMinute >= 0 && endMinute > startMinute;
  }

  /**
   * Collapses portal rows that describe the same course occurrence pattern in
   * different week ranges. This must happen before overlap layout: otherwise
   * `1~8周` and `9~16周` of the same course are incorrectly drawn as two
   * simultaneous courses in the all-semester overview.
   */
  static mergeEquivalentSlots(slots: CourseSlot[]): CourseSlot[] {
    const result: CourseSlot[] = [];
    slots.forEach((source: CourseSlot) => {
      const existing = result.find((value: CourseSlot) => BusinessRules.sameSlotInterval(value, source));
      if (existing === undefined) {
        const copy = new CourseSlot(source.id, source.courseId, source.weekIndexes.slice(), source.dayOfWeek,
          source.startSection, source.endSection, source.teacher, source.location);
        copy.timeMode = source.timeMode;
        copy.customStartTime = source.customStartTime;
        copy.customEndTime = source.customEndTime;
        result.push(copy);
        return;
      }
      source.weekIndexes.forEach((week: number) => {
        if (!existing.weekIndexes.includes(week)) existing.weekIndexes.push(week);
      });
      existing.weekIndexes.sort((left: number, right: number) => left - right);
      existing.teacher = BusinessRules.joinDistinct(existing.teacher, source.teacher);
      existing.location = BusinessRules.joinDistinct(existing.location, source.location);
    });
    return result;
  }

  /** Assigns stable lanes to each connected overlap group without imposing a column limit. */
  static layoutOverlaps(intervals: ResolvedCourseInterval[]): ResolvedCourseInterval[] {
    const result = intervals.slice().sort((left: ResolvedCourseInterval, right: ResolvedCourseInterval) =>
      left.startMinute - right.startMinute || right.endMinute - left.endMinute ||
      left.slot.id.localeCompare(right.slot.id));
    let groupStart = 0;
    while (groupStart < result.length) {
      let groupEnd = groupStart + 1;
      let maximumEnd = result[groupStart].endMinute;
      while (groupEnd < result.length && result[groupEnd].startMinute < maximumEnd) {
        maximumEnd = Math.max(maximumEnd, result[groupEnd].endMinute);
        groupEnd++;
      }
      const laneEnds: number[] = [];
      for (let index = groupStart; index < groupEnd; index++) {
        let lane = laneEnds.findIndex((end: number) => end <= result[index].startMinute);
        if (lane < 0) {
          lane = laneEnds.length;
          laneEnds.push(result[index].endMinute);
        } else {
          laneEnds[lane] = result[index].endMinute;
        }
        result[index].lane = lane;
      }
      for (let index = groupStart; index < groupEnd; index++) result[index].laneCount = laneEnds.length;
      groupStart = groupEnd;
    }
    return result;
  }

  private static schemeBounds(semester: Semester): number[] {
    if (semester.sectionTimes.length === 0) return [8 * 60, 22 * 60];
    const first = BusinessRules.clockMinute(semester.sectionTimes[0].start);
    const last = BusinessRules.clockMinute(semester.sectionTimes[semester.sectionTimes.length - 1].end);
    return first >= 0 && last > first ? [first, last] : [8 * 60, 22 * 60];
  }

  private static sameSlotInterval(left: CourseSlot, right: CourseSlot): boolean {
    if (left.courseId !== right.courseId || left.dayOfWeek !== right.dayOfWeek ||
      left.timeMode !== right.timeMode) return false;
    if (left.timeMode === SlotTimeMode.CLOCK) {
      return left.customStartTime === right.customStartTime && left.customEndTime === right.customEndTime;
    }
    return left.startSection === right.startSection && left.endSection === right.endSection;
  }

  private static joinDistinct(left: string, right: string): string {
    const values: string[] = [];
    left.split(/[、,，]/).concat(right.split(/[、,，]/)).forEach((raw: string) => {
      const value = raw.trim();
      if (value.length > 0 && !values.includes(value)) values.push(value);
    });
    return values.join('、');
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

  static dateForWeekDay(semester: Semester, week: number, dayOfWeek: number): Date {
    const value = new Date(semester.startDate + 'T00:00:00');
    value.setDate(value.getDate() + (Math.max(1, week) - 1) * 7 + Math.max(1, dayOfWeek) - 1);
    return value;
  }

  static localDateKey(value: Date): string {
    const month = String(value.getMonth() + 1).padStart(2, '0');
    const day = String(value.getDate()).padStart(2, '0');
    return String(value.getFullYear()) + '-' + month + '-' + day;
  }

  static courseSlotsForWeekDay(course: Course, week: number, dayOfWeek: number): CourseSlot[] {
    return course.slots.filter((slot: CourseSlot) => slot.dayOfWeek === dayOfWeek &&
      slot.weekIndexes.includes(week));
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

  static compareVersions(left: string, right: string): number {
    const a = BusinessRules.versionParts(left);
    const b = BusinessRules.versionParts(right);
    const length = Math.max(a.length, b.length);
    for (let i = 0; i < length; i++) {
      const av = i < a.length ? a[i] : 0;
      const bv = i < b.length ? b[i] : 0;
      if (av !== bv) return av > bv ? 1 : -1;
    }
    return 0;
  }

  private static versionParts(value: string): number[] {
    const normalized = value.trim().replace(/^v/i, '').split('-')[0];
    return normalized.split('.').map((part: string) => {
      const parsed = Number(part.replace(/[^0-9]/g, ''));
      return Number.isFinite(parsed) ? parsed : 0;
    });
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
