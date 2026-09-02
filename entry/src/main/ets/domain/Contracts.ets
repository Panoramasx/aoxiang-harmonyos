import { common } from '@kit.AbilityKit';
import { AppSettings, CampusCredentials, CardSnapshot, Course, DataChangeSet, ElectricitySnapshot, GradeRecord,
  ScheduleSnapshot, ScheduleTable, Semester, SyncMode, SyncResult, SyncTarget, TimeScheme } from './Models';

export interface GradeRepository {
  loadGrades(): Promise<GradeRecord[]>;
  loadGpa(): Promise<number | null>;
  replaceGrades(grades: GradeRecord[], gpa: number | null): Promise<void>;
  replaceGradesForSemesters(grades: GradeRecord[], semesterIds: string[], gpa: number | null): Promise<void>;
}

export interface ScheduleRepository {
  loadSemesters(): Promise<Semester[]>;
  loadCourses(): Promise<Course[]>;
  loadScheduleTables(): Promise<ScheduleTable[]>;
  loadTimeSchemes(): Promise<TimeScheme[]>;
  loadScheduleSnapshot(tableId: string): Promise<ScheduleSnapshot | null>;
  replaceSchedule(semesters: Semester[], courses: Course[]): Promise<void>;
  replaceCampusSchedule(semesters: Semester[], courses: Course[], successfulSemesterIds: string[]): Promise<void>;
  cloneAsCustom(tableId: string, name: string): Promise<string>;
  saveCustomTable(table: ScheduleTable, semester: Semester, scheme: TimeScheme, courses: Course[]): Promise<void>;
  deleteCustomTable(tableId: string): Promise<void>;
}

export interface CardSnapshotRepository {
  loadCardSnapshot(): Promise<CardSnapshot | null>;
  saveCardSnapshot(snapshot: CardSnapshot): Promise<void>;
}

export interface ElectricityRepository {
  loadElectricity(): Promise<ElectricitySnapshot | null>;
  saveElectricity(snapshot: ElectricitySnapshot): Promise<void>;
}

export interface SettingsRepository {
  loadSettings(): Promise<AppSettings>;
  saveSettings(settings: AppSettings): Promise<void>;
}

export interface CredentialStore {
  save(credentials: CampusCredentials): Promise<void>;
  load(): Promise<CampusCredentials | null>;
  clear(): Promise<void>;
}

export interface SyncGateway {
  sync(target: SyncTarget, mode: SyncMode): Promise<SyncResult>;
}

export interface BackupGateway {
  exportToPicker(context: common.UIAbilityContext): Promise<string>;
  importFromPicker(context: common.UIAbilityContext): Promise<void>;
}

export class RepositoryChange {
  target: SyncTarget;
  changes: DataChangeSet;
  constructor(target: SyncTarget, changes: DataChangeSet) {
    this.target = target;
    this.changes = changes;
  }
}
