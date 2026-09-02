export enum SyncTarget {
  GRADES = 'grades',
  SCHEDULE = 'schedule',
  ELECTRICITY = 'electricity',
  ALL = 'all'
}

export enum TopDestination {
  HOME = 'home',
  SCHEDULE = 'schedule',
  GRADES = 'grades',
  SETTINGS = 'settings'
}

export enum InternalDestination {
  SCHEDULE_MANAGER = 'scheduleManager'
}

export enum CollectorMode {
  BOOTSTRAP = 'bootstrap',
  VALIDATE = 'validate',
  GRADES = 'grades',
  SCHEDULE = 'schedule',
  ELECTRICITY = 'electricity'
}

export enum CollectorPhase {
  CREDENTIALS_VALID = 'credentials_valid',
  INTERACTIVE_LOGIN = 'interactive_login',
  SMS_ERROR = 'sms_error',
  SMS_REQUIRED = 'sms_required',
  SMS_SUBMITTING = 'sms_submitting',
  CREDENTIALS_ERROR = 'credentials_error',
  CREDENTIALS_SUBMITTING = 'credentials_submitting',
  CREDENTIALS_PENDING = 'credentials_pending',
  CREDENTIALS_REQUIRED = 'credentials_required',
  CLICKED = 'clicked',
  PAGE = 'page',
  WAITING = 'waiting',
  API_WAITING = 'api_waiting',
  API_UNAVAILABLE = 'api_unavailable',
  TARGET_ERROR = 'target_error',
  GRADE_API_RAW = 'grade_api_raw',
  SCHEDULE_API_RAW = 'schedule_api_raw',
  ELECTRICITY_API_RAW = 'electricity_api_raw',
  DATA = 'data',
  PORTRAIT_PAGE = 'portrait_page',
  PORTRAIT_DATA = 'portrait_data',
  SCHEDULE_DATA = 'schedule_data',
  ELECTRICITY_DATA = 'electricity_data'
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

export enum AuthState {
  SIGNED_OUT = 'signed_out',
  INTERACTIVE_REQUIRED = 'interactive_required',
  VERIFYING = 'verifying',
  AUTHENTICATED = 'authenticated',
  RISK_CONTROLLED = 'risk_controlled'
}

export enum UpdateState {
  IDLE = 'idle',
  CHECKING = 'checking',
  CURRENT = 'current',
  AVAILABLE = 'available',
  UNAVAILABLE = 'unavailable'
}

export class DataChangeSet {
  added: string[];
  updated: string[];
  removed: string[];

  constructor(added: string[] = [], updated: string[] = [], removed: string[] = []) {
    this.added = added;
    this.updated = updated;
    this.removed = removed;
  }

  get count(): number {
    return this.added.length + this.updated.length + this.removed.length;
  }

  names(): string[] {
    const result: string[] = [];
    this.added.concat(this.updated).concat(this.removed).forEach((value: string) => {
      if (!result.includes(value)) result.push(value);
    });
    return result;
  }
}

export class CollectorEnvelope {
  version: number = 2;
  sessionId: string = '';
  mode: string = '';
  phase: CollectorPhase = CollectorPhase.API_WAITING;
  target: string = '';
  response?: Object;
  sessionContext?: CampusSessionContext;
  message?: string;
  recoverable: boolean = true;
  authState: AuthState = AuthState.VERIFYING;
}

export class CampusSessionContext {
  studentId: string = '';
  currentSemesterId: string = '';
  successfulSemesterIds: string[] = [];
  failedSemesterIds: string[] = [];
  verifiedAt: number = 0;
}

export class SyncTargetResult {
  target: SyncTarget;
  state: SyncState;
  message: string;

  constructor(target: SyncTarget, state: SyncState, message: string) {
    this.target = target;
    this.state = state;
    this.message = message;
  }
}

export class SyncResult {
  target: SyncTarget;
  state: SyncState;
  message: string;
  changedCourses: string[];
  completedAt: number;
  changes: DataChangeSet;
  targetResults: SyncTargetResult[];
  failedTargets: SyncTarget[];

  constructor(target: SyncTarget, state: SyncState, message: string,
    changedCourses: string[] = [], completedAt: number = Date.now()) {
    this.target = target;
    this.state = state;
    this.message = message;
    this.changedCourses = changedCourses;
    this.completedAt = completedAt;
    this.changes = new DataChangeSet(changedCourses);
    this.targetResults = [];
    this.failedTargets = [];
  }
}

export class CampusCredentials {
  username: string;
  password: string;

  constructor(username: string, password: string) {
    this.username = username;
    this.password = password;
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

export enum ScheduleTableSource {
  CAMPUS = 'campus',
  CUSTOM = 'custom',
  IMPORT = 'import'
}

export enum SlotTimeMode {
  SECTION = 'section',
  CLOCK = 'clock'
}

export class TimeScheme {
  id: string;
  semesterId: string;
  name: string;
  items: SectionTime[];
  createdAt: number;
  updatedAt: number;

  constructor(id: string, semesterId: string, name: string, items: SectionTime[] = [],
    createdAt: number = Date.now(), updatedAt: number = Date.now()) {
    this.id = id;
    this.semesterId = semesterId;
    this.name = name;
    this.items = items;
    this.createdAt = createdAt;
    this.updatedAt = updatedAt;
  }
}

export class ScheduleTable {
  id: string;
  semesterId: string;
  name: string;
  source: ScheduleTableSource;
  timeSchemeId: string;
  createdAt: number;
  updatedAt: number;

  constructor(id: string, semesterId: string, name: string, source: ScheduleTableSource,
    timeSchemeId: string, createdAt: number = Date.now(), updatedAt: number = Date.now()) {
    this.id = id;
    this.semesterId = semesterId;
    this.name = name;
    this.source = source;
    this.timeSchemeId = timeSchemeId;
    this.createdAt = createdAt;
    this.updatedAt = updatedAt;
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
  timeMode: SlotTimeMode = SlotTimeMode.SECTION;
  customStartTime: string = '';
  customEndTime: string = '';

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

  useClockTime(start: string, end: string): CourseSlot {
    this.timeMode = SlotTimeMode.CLOCK;
    this.customStartTime = start;
    this.customEndTime = end;
    return this;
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
  tableId: string = '';
  slots: CourseSlot[];

  constructor(id: string, semesterId: string, name: string, slots: CourseSlot[] = []) {
    this.id = id;
    this.semesterId = semesterId;
    this.name = name;
    this.slots = slots;
  }
}

export class ScheduleSnapshot {
  table: ScheduleTable;
  semester: Semester;
  timeScheme: TimeScheme;
  courses: Course[];

  constructor(table: ScheduleTable, semester: Semester, timeScheme: TimeScheme, courses: Course[]) {
    this.table = table;
    this.semester = semester;
    this.timeScheme = timeScheme;
    this.courses = courses;
  }
}

export class ResolvedCourseInterval {
  course: Course;
  slot: CourseSlot;
  startMinute: number;
  endMinute: number;
  lane: number = 0;
  laneCount: number = 1;

  constructor(course: Course, slot: CourseSlot, startMinute: number, endMinute: number) {
    this.course = course;
    this.slot = slot;
    this.startMinute = startMinute;
    this.endMinute = endMinute;
  }
}

export class CardCourseItem {
  courseId: string = '';
  date: string = '';
  title: string = '';
  time: string = '';
  location: string = '';
}

export class CardSnapshot {
  version: number = 2;
  updatedAt: number = 0;
  tableId: string = '';
  gpa: string = '--';
  weightedScore: string = '--';
  electricity: string = '--';
  courseCount: string = '0';
  loggedIn: boolean = false;
  today: CardCourseItem[] = [];
  tomorrow: CardCourseItem[] = [];
  upcoming: CardCourseItem[] = [];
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
  activeScheduleTableId: string = '';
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
  rememberAccount: boolean = false;
  reducedMotion: boolean = false;
}
