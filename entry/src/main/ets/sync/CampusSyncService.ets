import { http } from '@kit.NetworkKit';
import { webview } from '@kit.ArkWeb';
import { AppConstants } from '../common/AppConstants';
import { AppPreferences } from '../data/AppPreferences';
import { CampusDatabase } from '../data/CampusDatabase';
import { BusinessRules } from '../domain/BusinessRules';
import { SyncMode, SyncResult, SyncState, SyncTarget } from '../domain/Models';
import { CampusParsers } from './CampusParsers';
import { AppNotificationId, NotificationService } from './NotificationService';

interface CollectorEnvelope {
  phase: string;
  response?: Object;
  message?: string;
}

export class CampusSyncService {
  private database: CampusDatabase;
  private preferences: AppPreferences;
  private notifications: NotificationService;

  constructor(database: CampusDatabase, preferences: AppPreferences, notifications: NotificationService) {
    this.database = database;
    this.preferences = preferences;
    this.notifications = notifications;
  }

  async sync(target: SyncTarget, mode: SyncMode): Promise<SyncResult> {
    if (mode !== SyncMode.BACKGROUND) {
      return new SyncResult(target, SyncState.AUTH_REQUIRED, '请在应用内通过安全网页会话同步');
    }
    if (target === SyncTarget.ELECTRICITY && BusinessRules.isElectricitySettlementTime()) {
      return await this.finish(new SyncResult(target, SyncState.PARTIAL, '00:00–01:00 为电费结算时段，已顺延'));
    }
    try {
      const result = await this.syncBackground(target);
      return await this.finish(result);
    } catch (error) {
      const message = error instanceof Error ? error.message : '后台同步失败';
      const state = message.includes('401') ? SyncState.AUTH_REQUIRED :
        message.includes('412') ? SyncState.RISK_CONTROLLED : SyncState.NETWORK_ERROR;
      const result = new SyncResult(target, state, message);
      if (state === SyncState.AUTH_REQUIRED || state === SyncState.RISK_CONTROLLED) {
        await this.preferences.setBoolean('interactive_auth_required', true);
        await this.preferences.setString('interactive_auth_target', target);
        await this.notifications.publish(AppNotificationId.AUTH, '翱翔助手需要重新认证',
          '打开应用完成统一身份认证后再同步', 'settings');
      }
      return await this.finish(result);
    }
  }

  async acceptCollectorResult(target: SyncTarget, rawEnvelope: string): Promise<SyncResult> {
    try {
      const envelope = JSON.parse(rawEnvelope) as CollectorEnvelope;
      if (envelope.phase === 'api_waiting') {
        return new SyncResult(target, SyncState.RUNNING, '正在从校方系统读取数据');
      }
      if (envelope.phase === 'target_error' || envelope.response === undefined) {
        return await this.finish(new SyncResult(target, SyncState.NETWORK_ERROR,
          envelope.message ?? '校方系统暂时不可用'));
      }
      const payload = JSON.stringify(envelope.response);
      if (target === SyncTarget.GRADES) {
        const before = await this.database.loadGrades();
        const parsed = CampusParsers.parseGrades(payload);
        await this.database.replaceGrades(parsed.grades, parsed.gpa);
        const changed = this.changedNames(before.map((value) => value.course),
          parsed.grades.map((value) => value.course));
        if (changed.length > 0) {
          await this.notifications.publish(AppNotificationId.GRADES, '成绩已更新', this.notificationText(changed),
            'grades');
        }
        return await this.finish(new SyncResult(target, SyncState.SUCCESS, '成绩同步完成', changed));
      }
      if (target === SyncTarget.SCHEDULE) {
        const before = await this.database.loadCourses();
        const parsed = CampusParsers.parseSchedule(payload);
        await this.database.replaceSchedule(parsed.semesters, parsed.courses);
        if (parsed.semesters.length > 0) {
          await this.preferences.setString('current_semester_id', parsed.semesters[0].id);
        }
        const changed = this.changedNames(before.map((value) => value.name),
          parsed.courses.map((value) => value.name));
        if (changed.length > 0) {
          await this.notifications.publish(AppNotificationId.SCHEDULE, '课表已更新', this.notificationText(changed),
            'schedule');
        }
        return await this.finish(new SyncResult(target, SyncState.SUCCESS, '课表同步完成', changed));
      }
      const electricity = CampusParsers.parseElectricity(payload);
      await this.database.saveElectricity(electricity);
      const threshold = await this.preferences.getNumber('electricity_threshold', 20);
      if (electricity.balance <= threshold) {
        await this.notifications.publish(AppNotificationId.ELECTRICITY, '宿舍电费不足',
          `当前余额 ${electricity.balance.toFixed(2)}，低于提醒阈值 ${threshold.toFixed(2)}`, 'home');
      }
      return await this.finish(new SyncResult(target, SyncState.SUCCESS, '电费同步完成'));
    } catch (error) {
      const message = error instanceof Error ? error.message : '数据解析失败';
      return await this.finish(new SyncResult(target, SyncState.PARSE_ERROR, message));
    }
  }

  private async syncBackground(target: SyncTarget): Promise<SyncResult> {
    const cookie = await webview.WebCookieManager.fetchCookie('https://' + AppConstants.EDUCATION_HOST);
    if (cookie.length === 0) {
      throw new Error('401 登录会话已失效');
    }
    const studentId = await this.preferences.getString('student_id', '');
    const semesterId = await this.preferences.getString('current_semester_id', '');
    if (studentId.length === 0) {
      throw new Error('401 缺少已验证的学生会话');
    }
    if (target === SyncTarget.GRADES) {
      if (semesterId.length === 0) {
        throw new Error('需要先在前台同步学期信息');
      }
      const grade = await this.requestText(
        `https://${AppConstants.EDUCATION_HOST}/student/for-std/grade/sheet/info/${studentId}?semester=${semesterId}`,
        cookie);
      const gpa = await this.requestText(
        `https://${AppConstants.EDUCATION_HOST}/student/for-std/student-portrait/getMyGpa?studentAssoc=${studentId}`,
        cookie);
      const parsed = CampusParsers.parseGrades('{"gradeResponses":[' + grade + '],"gpaResponse":' + gpa + '}');
      await this.database.replaceGrades(parsed.grades, parsed.gpa);
      return new SyncResult(target, SyncState.SUCCESS, '后台成绩同步完成');
    }
    if (target === SyncTarget.SCHEDULE) {
      if (semesterId.length === 0) {
        throw new Error('需要先在前台同步学期信息');
      }
      const semester = await this.requestText(
        `https://${AppConstants.EDUCATION_HOST}/student/ws/semester/get/${semesterId}`, cookie);
      const printData = await this.requestText(
        `https://${AppConstants.EDUCATION_HOST}/student/for-std/course-table/semester/${semesterId}/print-data/${studentId}`,
        cookie);
      const parsed = CampusParsers.parseSchedule('{"semester":' + semester + ',"printData":' + printData + '}');
      await this.database.replaceSchedule(parsed.semesters, parsed.courses);
      return new SyncResult(target, SyncState.SUCCESS, '后台课表同步完成');
    }
    await this.preferences.setBoolean('foreground_electricity_pending', true);
    return new SyncResult(target, SyncState.PARTIAL, '电费页面需要 ArkWeb，同步将在下次打开应用时继续');
  }

  private async requestText(url: string, cookie: string): Promise<string> {
    const client = http.createHttp();
    try {
      const response = await client.request(url, {
        method: http.RequestMethod.GET,
        header: { 'Accept': 'application/json', 'Cookie': cookie, 'Cache-Control': 'no-store' },
        connectTimeout: AppConstants.REQUEST_TIMEOUT_MS,
        readTimeout: AppConstants.REQUEST_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING
      });
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(String(response.responseCode) + ' 校方接口请求失败');
      }
      return response.result as string;
    } finally {
      client.destroy();
    }
  }

  private async finish(result: SyncResult): Promise<SyncResult> {
    await this.database.saveSyncResult(result);
    await this.preferences.setNumber('last_sync_' + result.target, result.completedAt);
    return result;
  }

  private changedNames(before: string[], after: string[]): string[] {
    const result: string[] = [];
    before.forEach((name: string) => {
      if (!after.includes(name) && !result.includes(name)) {
        result.push(name);
      }
    });
    after.forEach((name: string) => {
      if (!before.includes(name) && !result.includes(name)) {
        result.push(name);
      }
    });
    return result;
  }

  private notificationText(values: string[]): string {
    if (values.length <= 3) {
      return values.join('、');
    }
    return values.slice(0, 3).join('、') + ` 等 ${values.length} 门课程`;
  }
}
