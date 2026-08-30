export enum SyncTarget {
  GRADES = 'grades',
  SCHEDULE = 'schedule',
  ELECTRICITY = 'electricity',
  ALL = 'all'
}

export enum SyncMode {
  MANUAL = 'manual',
  FOREGROUND = 'foreground',
  BACKGROUND = 'background'
}

export enum SyncState {
  IDLE = 'idle',
  RUNNING = 'running',
  SUCCESS = 'success',
  PARTIAL = 'partial',
  AUTH_REQUIRED = 'auth_required',
  RISK_CONTROLLED = 'risk_controlled',
  NETWORK_ERROR = 'network_error',
  PARSE_ERROR = 'parse_error'
}

export class SyncResult {
  target: SyncTarget;
  state: SyncState;
  message: string;
  changedCourses: string[];
  completedAt: number;

  constructor(target: SyncTarget, state: SyncState, message: string,
    changedCourses: string[] = [], completedAt: number = Date.now()) {
    this.target = target;
    this.state = state;
    this.message = message;
    this.changedCourses = changedCourses;
    this.completedAt = completedAt;
  }
}

export class StudentProfile {
  studentId: string = '';
  displayName: string = '';
  accountMasked: string = '';
  gpa: number | null = null;
}

export class GradeRecord {
  id: string;
  course: string;
  category: string;
  detail: string;
  credits: number;
  point: number | null;
  score: number | null;
  semesterId: string;

  constructor(id: string, course: string, credits: number, point: number | null,
    score: number | null, category: string = '课程', detail: string = '', semesterId: string = '') {
    this.id = id;
    this.course = course;
    this.credits = credits;
    this.point = point;
    this.score = score;
    this.category = category;
    this.detail = detail;
    this.semesterId = semesterId;
  }
}

export class SectionTime {
  index: number;
  start: string;
  end: string;

  constructor(index: number, start: string, end: string) {
    this.index = index;
    this.start = start;
    this.end = end;
  }
}

export class CourseSlot {
  id: string;
  courseId: string;
  weekIndexes: number[];
  dayOfWeek: number;
  startSection: number;
  endSection: number;
  teacher: string;
  location: string;

  constructor(id: string, courseId: string, weekIndexes: number[], dayOfWeek: number,
    startSection: number, endSection: number, teacher: string = '', location: string = '') {
    this.id = id;
    this.courseId = courseId;
    this.weekIndexes = weekIndexes;
    this.dayOfWeek = dayOfWeek;
    this.startSection = startSection;
    this.endSection = endSection;
    this.teacher = teacher;
    this.location = location;
  }
}

export class Course {
  id: string;
  semesterId: string;
  name: string;
  code: string = '';
  credits: number | null = null;
  teacher: string = '';
  location: string = '';
  assessmentMethod: string = '';
  notes: string = '';
  color: string = '';
  slots: CourseSlot[];

  constructor(id: string, semesterId: string, name: string, slots: CourseSlot[] = []) {
    this.id = id;
    this.semesterId = semesterId;
    this.name = name;
    this.slots = slots;
  }
}

export class Semester {
  id: string;
  name: string;
  startDate: string;
  endDate: string;
  weekCount: number;
  sectionCount: number;
  sectionTimes: SectionTime[];

  constructor(id: string, name: string, startDate: string, endDate: string,
    weekCount: number = 20, sectionCount: number = 13, sectionTimes: SectionTime[] = []) {
    this.id = id;
    this.name = name;
    this.startDate = startDate;
    this.endDate = endDate;
    this.weekCount = weekCount;
    this.sectionCount = sectionCount;
    this.sectionTimes = sectionTimes;
  }
}

export class ElectricitySnapshot {
  balance: number;
  source: string;
  updatedAt: number;

  constructor(balance: number, source: string, updatedAt: number = Date.now()) {
    this.balance = balance;
    this.source = source;
    this.updatedAt = updatedAt;
  }
}

export enum ThemeMode {
  SYSTEM = 'system',
  LIGHT = 'light',
  DARK = 'dark'
}

export class AppSettings {
  themeMode: ThemeMode = ThemeMode.SYSTEM;
  themeColor: string = '#0A59F7';
  startDestination: string = 'home';
  gradeNotifications: boolean = true;
  scheduleNotifications: boolean = true;
  electricityNotifications: boolean = true;
  electricityThreshold: number = 20;
  gradeIntervalHours: number = 4;
  scheduleIntervalHours: number = 8;
  electricityIntervalHours: number = 4;
  autoGrade: boolean = true;
  autoSchedule: boolean = true;
  autoElectricity: boolean = true;
}
