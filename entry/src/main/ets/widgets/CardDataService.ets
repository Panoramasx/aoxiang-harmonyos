import { common } from '@kit.AbilityKit';
import { AppPreferences } from '../data/AppPreferences';
import { CampusDatabase } from '../data/CampusDatabase';
import { BusinessRules } from '../domain/BusinessRules';
import { CardCourseItem, CardSnapshot, Course, CourseSlot, ScheduleTable, Semester } from '../domain/Models';

// Service cards receive display-only values. Account identifiers, cookies and credentials never enter this DTO.
export class CardBindingData {
  value: string = '打开翱翔助手同步';
  gpa: string = '--';
  electricity: string = '--';
  todayTitle: string = '今日暂无课程';
  todayDetail: string = '轻触打开课表';
  tomorrowTitle: string = '明日暂无课程';
  tomorrowDetail: string = '轻触打开课表';
  updatedText: string = '等待首次同步';
  loggedIn: boolean = false;
  formDimension: number = 0;
  weightedScore: string = '--';
  courseCount: string = '0';
}

/**
 * Cards read one redacted snapshot instead of traversing the private business
 * tables. The main app refreshes the snapshot after every committed change.
 */
export class CardDataService {
  static async load(context: common.Context, formName: string, formDimension: number = 0): Promise<CardBindingData> {
    const database = await CampusDatabase.open(context);
    const snapshot = await database.loadCardSnapshot();
    const data = new CardBindingData();
    data.formDimension = formDimension;
    if (snapshot !== null) CardDataService.applySnapshot(data, snapshot);
    data.value = CardDataService.valueFor(formName, data);
    return data;
  }

  static async refreshSnapshot(context: common.Context): Promise<void> {
    const database = await CampusDatabase.open(context);
    const preferences = await AppPreferences.open(context);
    const settings = await preferences.loadSettings();
    const tables = await database.loadScheduleTables();
    let activeId = settings.activeScheduleTableId;
    if (!tables.some((value: ScheduleTable) => value.id === activeId)) activeId = tables[0]?.id ?? '';
    const schedule = activeId.length === 0 ? null : await database.loadScheduleSnapshot(activeId);
    const grades = await database.loadGrades();
    const electricity = await database.loadElectricity();
    const storedGpa = await database.loadGpa();
    const snapshot = new CardSnapshot();
    const latestCommittedAt = Math.max(await preferences.getNumber('last_sync_grades', 0),
      await preferences.getNumber('last_sync_schedule', 0),
      await preferences.getNumber('last_sync_electricity', electricity?.updatedAt ?? 0));
    snapshot.updatedAt = latestCommittedAt > 0 ? latestCommittedAt : Date.now();
    snapshot.tableId = activeId;
    snapshot.loggedIn = await preferences.getBoolean('credentials_verified', false);
    const gpa = storedGpa ?? BusinessRules.gpaFromGrades(grades);
    snapshot.gpa = gpa === null ? '--' : gpa.toFixed(2);
    const weighted = BusinessRules.weightedScore(grades);
    snapshot.weightedScore = weighted === null ? '--' : weighted.toFixed(2);
    snapshot.electricity = electricity === null ? '--' : electricity.balance.toFixed(2) + ' 度';
    snapshot.courseCount = String(schedule?.courses.length ?? 0);
    if (schedule !== null) {
      const today = new Date();
      snapshot.today = CardDataService.itemsForDate(schedule.courses, schedule.semester, today);
      const tomorrow = new Date(); tomorrow.setDate(tomorrow.getDate() + 1);
      snapshot.tomorrow = CardDataService.itemsForDate(schedule.courses, schedule.semester, tomorrow);
      const cursor = new Date(today);
      for (let offset = 0; offset < 7; offset++) {
        cursor.setTime(today.getTime());
        cursor.setDate(today.getDate() + offset);
        snapshot.upcoming.push(...CardDataService.itemsForDate(schedule.courses, schedule.semester, cursor));
      }
    }
    await database.saveCardSnapshot(snapshot);
  }

  private static itemsForDate(courses: Course[], semester: Semester, date: Date): CardCourseItem[] {
    const day = date.getDay() === 0 ? 7 : date.getDay();
    const result: CardCourseItem[] = [];
    BusinessRules.coursesForDate(courses, semester, date).forEach((course: Course) => {
      const slot = course.slots.find((value: CourseSlot) => value.dayOfWeek === day &&
        value.weekIndexes.includes(BusinessRules.currentWeek(semester, date)));
      if (slot === undefined) return;
      const item = new CardCourseItem();
      item.courseId = course.id;
      item.date = BusinessRules.localDateKey(date);
      item.title = course.name;
      item.location = slot.location || course.location;
      item.time = BusinessRules.slotTimeRange(semester, slot, course.location, date);
      result.push(item);
    });
    return result;
  }

  private static applySnapshot(data: CardBindingData, snapshot: CardSnapshot): void {
    data.loggedIn = snapshot.loggedIn;
    data.gpa = snapshot.gpa;
    data.weightedScore = snapshot.weightedScore;
    data.electricity = snapshot.electricity;
    data.courseCount = snapshot.courseCount;
    data.updatedText = CardDataService.updatedText(snapshot.updatedAt);
    CardDataService.applyCourseItems(data, snapshot.today, snapshot.tomorrow);
  }

  private static applyCourseItems(data: CardBindingData, today: CardCourseItem[], tomorrow: CardCourseItem[]): void {
    data.tomorrowTitle = tomorrow.length === 0 ? '明日暂无课程' :
      (tomorrow.length === 1 ? '明日 · ' + tomorrow[0].title : `明日 ${tomorrow.length} 门课`);
    if (tomorrow.length > 0) {
      data.tomorrowDetail = [tomorrow[0].time, tomorrow[0].location].filter((value: string) => value.length > 0)
        .join(' · ');
    }
    if (today.length === 0) {
      data.todayDetail = data.tomorrowTitle;
      return;
    }
    data.todayTitle = today.length === 1 ? today[0].title : `今日 ${today.length} 门课`;
    data.todayDetail = [today[0].time, today[0].location].filter((value: string) => value.length > 0).join(' · ');
  }

  private static valueFor(formName: string, data: CardBindingData): string {
    if (formName === 'gpa') return data.gpa;
    if (formName === 'electricity') return data.electricity;
    if (formName === 'gpa_electricity') return `GPA ${data.gpa} · 电费 ${data.electricity}`;
    if (formName === 'course') return data.todayTitle + '\n' + data.todayDetail;
    return `${data.todayTitle}\nGPA ${data.gpa} · 加权 ${data.weightedScore} · 电费 ${data.electricity}`;
  }

  private static updatedText(updatedAt: number): string {
    if (updatedAt <= 0) return '等待首次同步';
    const date = new Date(updatedAt);
    const hour = String(date.getHours()).padStart(2, '0');
    const minute = String(date.getMinutes()).padStart(2, '0');
    return `${hour}:${minute} 更新`;
  }
}
