import { http } from '@kit.NetworkKit';
import { webview } from '@kit.ArkWeb';
import { AppConstants } from '../common/AppConstants';
import { AppPreferences } from '../data/AppPreferences';
import { CampusDatabase } from '../data/CampusDatabase';
import { BusinessRules } from '../domain/BusinessRules';
import { ChangeDetector } from '../domain/ChangeDetector';
import { SyncGateway } from '../domain/Contracts';
import { AuthState, CampusSessionContext, CollectorEnvelope, CollectorPhase, SyncMode, SyncResult, SyncState,
  SyncTarget, SyncTargetResult, GradeRecord, Course } from '../domain/Models';
import { CampusParsers } from './CampusParsers';
import { CollectorProtocol } from './CollectorProtocol';
import { AppNotificationId, NotificationService } from './NotificationService';

class BackgroundGradeResponse {
  semesterId: string;
  body: string | null;

  constructor(semesterId: string, body: string | null) {
    this.semesterId = semesterId;
    this.body = body;
  }
}

export class CampusSyncService implements SyncGateway {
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
    if (await this.preferences.getBoolean('interactive_auth_required', false)) {
      return await this.finish(new SyncResult(target, SyncState.AUTH_REQUIRED,
        '后台重试已暂停，等待用户在前台完成认证'));
    }
    if (target === SyncTarget.ALL) {
      return await this.syncAllBackground();
    }
    if (target === SyncTarget.ELECTRICITY && BusinessRules.isElectricitySettlementTime()) {
      await this.preferences.setBoolean('foreground_electricity_pending', true);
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
        await this.markInteractiveAuth(target, state);
      }
      return await this.finish(result);
    }
  }

  async acceptCollectorResult(target: SyncTarget, rawEnvelope: string, sessionId: string = ''): Promise<SyncResult> {
    try {
      const envelope: CollectorEnvelope = CollectorProtocol.decode(rawEnvelope, target, sessionId);
      if (envelope.phase === CollectorPhase.API_WAITING || envelope.phase === CollectorPhase.WAITING ||
        envelope.phase === CollectorPhase.CLICKED || envelope.phase === CollectorPhase.PAGE ||
        envelope.phase === CollectorPhase.CREDENTIALS_PENDING || envelope.phase === CollectorPhase.PORTRAIT_PAGE) {
        return new SyncResult(target, SyncState.RUNNING, envelope.message ?? '正在从校方系统读取数据');
      }
      if (envelope.authState === AuthState.INTERACTIVE_REQUIRED ||
        envelope.authState === AuthState.RISK_CONTROLLED) {
        const state = envelope.authState === AuthState.RISK_CONTROLLED ? SyncState.RISK_CONTROLLED :
          SyncState.AUTH_REQUIRED;
        await this.markInteractiveAuth(target, state);
        return await this.finish(new SyncResult(target, state, envelope.message ?? '需要在前台完成身份认证'));
      }
      if (envelope.phase === CollectorPhase.TARGET_ERROR || envelope.phase === CollectorPhase.API_UNAVAILABLE ||
        envelope.response === undefined) {
        return await this.finish(new SyncResult(target, SyncState.NETWORK_ERROR,
          envelope.message ?? '校方系统暂时不可用'));
      }
      const payload = JSON.stringify(envelope.response);
      if (target === SyncTarget.GRADES) {
        const before = await this.database.loadGrades();
        const parsed = CampusParsers.parseGrades(payload);
        if (parsed.grades.length === 0) {
          throw new Error('成绩响应未包含有效课程，已保留上一次数据');
        }
        const successfulIds = parsed.successfulSemesterIds.length > 0 ? parsed.successfulSemesterIds :
          this.uniqueSemesterIds(parsed.grades);
        if (successfulIds.length === 0) throw new Error('成绩响应未包含成功学期');
        const merged = BusinessRules.keepHighestGrades(before.filter((value) =>
          !successfulIds.includes(value.semesterId)).concat(parsed.grades));
        await this.database.replaceGrades(merged, parsed.gpa ?? BusinessRules.gpaFromGrades(merged));
        const changes = ChangeDetector.grades(before, merged);
        const changed = changes.names();
        if (changed.length > 0 && await this.preferences.getBoolean('notify_grades', true)) {
          const first = merged.find((value) => changed.includes(value.course));
          await this.notifications.publish(AppNotificationId.GRADES, '成绩已更新', this.notificationText(changed),
            'grades', first?.semesterId ?? '');
        }
        await this.persistSession(envelope, successfulIds, parsed.failedSemesterIds);
        const state = parsed.failedSemesterIds.length > 0 ? SyncState.PARTIAL : SyncState.SUCCESS;
        const message = state === SyncState.PARTIAL ?
          `成绩已部分同步，${parsed.failedSemesterIds.length} 个学期保留原数据` : '成绩同步完成';
        const result = new SyncResult(target, state, message, changed);
        result.changes = changes;
        return await this.finish(result);
      }
      if (target === SyncTarget.SCHEDULE) {
        const before = await this.database.loadCourses();
        const parsed = CampusParsers.parseSchedule(payload);
        const targetSemesterIds = parsed.semesters.map((value) => value.id);
        parsed.courses.forEach((course: Course) => course.tableId =
          AppConstants.CAMPUS_TABLE_PREFIX + course.semesterId);
        const beforeCampus = before.filter((value: Course) => targetSemesterIds.includes(value.semesterId) &&
          (value.tableId.length === 0 || value.tableId.startsWith(AppConstants.CAMPUS_TABLE_PREFIX)));
        await this.database.replaceCampusSchedule(parsed.semesters, parsed.courses, targetSemesterIds);
        await this.persistSession(envelope, targetSemesterIds, []);
        const changes = ChangeDetector.courses(beforeCampus, parsed.courses);
        const changed = changes.names();
        if (changed.length > 0 && await this.preferences.getBoolean('notify_schedule', true) &&
          await this.isActiveCampusSchedule(targetSemesterIds)) {
          const first = parsed.courses.find((value) => changed.includes(value.name));
          await this.notifications.publish(AppNotificationId.SCHEDULE, '课表已更新', this.notificationText(changed),
            'schedule', first?.semesterId ?? '', first?.id ?? '');
        }
        const result = new SyncResult(target, SyncState.SUCCESS, '课表同步完成', changed);
        result.changes = changes;
        return await this.finish(result);
      }
      const electricity = CampusParsers.parseElectricity(payload);
      await this.database.saveElectricity(electricity);
      const storedElectricity = await this.database.loadElectricity();
      if (storedElectricity === null || Math.abs(storedElectricity.balance - electricity.balance) > 0.001) {
        throw new Error('电费数据落库校验失败，未标记为同步完成');
      }
      await this.preferences.setBoolean('foreground_electricity_pending', false);
      await this.preferences.setString('interactive_auth_target', '');
      const threshold = await this.preferences.getNumber('electricity_threshold', 20);
      if (electricity.balance <= threshold && await this.preferences.getBoolean('notify_electricity', true)) {
        await this.notifications.publish(AppNotificationId.ELECTRICITY, '宿舍电费不足',
          `当前余额 ${electricity.balance.toFixed(2)} 度，低于提醒阈值 ${threshold.toFixed(2)} 度`, 'home');
      }
      await this.persistSession(envelope, [], []);
      return await this.finish(new SyncResult(target, SyncState.SUCCESS, '电费同步完成'));
    } catch (error) {
      const message = error instanceof Error ? error.message : '数据解析失败';
      return await this.finish(new SyncResult(target, SyncState.PARSE_ERROR, message));
    }
  }

  private async syncBackground(target: SyncTarget): Promise<SyncResult> {
    if (target === SyncTarget.ELECTRICITY) {
      return await this.syncElectricityBackground();
    }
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
      const session = await this.preferences.loadSessionContext();
      const semesterIds: string[] = [];
      session.successfulSemesterIds.concat(session.failedSemesterIds).concat([semesterId]).forEach((value: string) => {
        if (value.length > 0 && !semesterIds.includes(value)) semesterIds.push(value);
      });
      if (semesterIds.length === 0) {
        throw new Error('需要先在前台同步学期信息');
      }
      const before = await this.database.loadGrades();
      const responses: BackgroundGradeResponse[] = [];
      for (let offset = 0; offset < semesterIds.length; offset += AppConstants.MAX_SEMESTER_CONCURRENCY) {
        const batch = semesterIds.slice(offset, offset + AppConstants.MAX_SEMESTER_CONCURRENCY);
        const values = await Promise.all(batch.map(async (value: string) => {
          try {
            const body = await this.requestText(
              `https://${AppConstants.EDUCATION_HOST}/student/for-std/grade/sheet/info/${studentId}?semester=${value}`,
              cookie);
            return new BackgroundGradeResponse(value, body);
          } catch (error) {
            const message = error instanceof Error ? error.message : String(error);
            if (message.includes('401') || message.includes('412')) throw new Error(message);
            return new BackgroundGradeResponse(value, null);
          }
        }));
        responses.push(...values);
      }
      const successfulIds = responses.filter((value) => value.body !== null)
        .map((value) => value.semesterId);
      const failedIds = responses.filter((value) => value.body === null)
        .map((value) => value.semesterId);
      if (successfulIds.length === 0) throw new Error('全部学期成绩后台读取失败，已保留上次有效数据');
      let gpa = 'null';
      try {
        gpa = await this.requestText(
          `https://${AppConstants.EDUCATION_HOST}/student/for-std/student-portrait/getMyGpa?studentAssoc=${studentId}`,
          cookie);
      } catch (error) {
        const message = error instanceof Error ? error.message : String(error);
        if (message.includes('401') || message.includes('412')) throw new Error(message);
      }
      const bodies = responses.filter((value) => value.body !== null)
        .map((value) => value.body as string);
      const parsed = CampusParsers.parseGrades('{"gradeResponses":[' + bodies.join(',') +
        '],"gpaResponse":' + gpa + ',"successfulSemesterIds":' + JSON.stringify(successfulIds) +
        ',"failedSemesterIds":' + JSON.stringify(failedIds) + '}');
      const mergedGrades = BusinessRules.keepHighestGrades(before.filter((value) =>
        !successfulIds.includes(value.semesterId)).concat(parsed.grades));
      await this.database.replaceGrades(mergedGrades, parsed.gpa ?? BusinessRules.gpaFromGrades(mergedGrades));
      session.successfulSemesterIds = successfulIds;
      session.failedSemesterIds = failedIds;
      session.verifiedAt = Date.now();
      await this.preferences.saveSessionContext(session);
      const changes = ChangeDetector.grades(before, mergedGrades);
      const names = changes.names();
      if (names.length > 0 && await this.preferences.getBoolean('notify_grades', true)) {
        const first = mergedGrades.find((value) => names.includes(value.course));
        await this.notifications.publish(AppNotificationId.GRADES, '成绩已更新', this.notificationText(names),
          'grades', first?.semesterId ?? '');
      }
      const state = failedIds.length === 0 ? SyncState.SUCCESS : SyncState.PARTIAL;
      const result = new SyncResult(target, state, failedIds.length === 0 ? '后台成绩同步完成' :
        `后台成绩已部分同步，${failedIds.length} 个学期保留原数据`, names);
      result.changes = changes;
      return result;
    }
    if (target === SyncTarget.SCHEDULE) {
      if (semesterId.length === 0) {
        throw new Error('需要先在前台同步学期信息');
      }
      const before = await this.database.loadCourses();
      const semester = await this.requestText(
        `https://${AppConstants.EDUCATION_HOST}/student/ws/semester/get/${semesterId}`, cookie);
      const printData = await this.requestText(
        `https://${AppConstants.EDUCATION_HOST}/student/for-std/course-table/semester/${semesterId}/print-data/${studentId}`,
        cookie);
      const parsed = CampusParsers.parseSchedule('{"semester":' + semester + ',"printData":' + printData + '}');
      const targetSemesterIds = parsed.semesters.map((value) => value.id);
      parsed.courses.forEach((course: Course) => course.tableId =
        AppConstants.CAMPUS_TABLE_PREFIX + course.semesterId);
      const beforeCampus = before.filter((value: Course) => targetSemesterIds.includes(value.semesterId) &&
        (value.tableId.length === 0 || value.tableId.startsWith(AppConstants.CAMPUS_TABLE_PREFIX)));
      await this.database.replaceCampusSchedule(parsed.semesters, parsed.courses, targetSemesterIds);
      const changes = ChangeDetector.courses(beforeCampus, parsed.courses);
      const names = changes.names();
      if (names.length > 0 && await this.preferences.getBoolean('notify_schedule', true) &&
        await this.isActiveCampusSchedule(targetSemesterIds)) {
        const first = parsed.courses.find((value) => names.includes(value.name));
        await this.notifications.publish(AppNotificationId.SCHEDULE, '课表已更新', this.notificationText(names),
          'schedule', first?.semesterId ?? '', first?.id ?? '');
      }
      const result = new SyncResult(target, SyncState.SUCCESS, '后台课表同步完成', names);
      result.changes = changes;
      return result;
    }
    return new SyncResult(target, SyncState.NETWORK_ERROR, '未知后台同步目标');
  }

  private async syncElectricityBackground(): Promise<SyncResult> {
    const cookie = await webview.WebCookieManager.fetchCookie('https://' + AppConstants.CARD_HOST);
    if (cookie.length === 0) {
      await this.preferences.setBoolean('foreground_electricity_pending', true);
      return new SyncResult(SyncTarget.ELECTRICITY, SyncState.PARTIAL,
        '一卡通没有可复用会话，已等待前台 ArkWeb 认证');
    }
    try {
      // Some valid sessions return the current Vue bootstrap payload directly
      // from the card home page. Parse it without creating a hidden WebView.
      const body = await this.requestText(AppConstants.CARD_HOME, cookie);
      const electricity = CampusParsers.parseElectricity(body);
      await this.database.saveElectricity(electricity);
      await this.preferences.setBoolean('foreground_electricity_pending', false);
      const threshold = await this.preferences.getNumber('electricity_threshold', 20);
      if (electricity.balance <= threshold && await this.preferences.getBoolean('notify_electricity', true)) {
        await this.notifications.publish(AppNotificationId.ELECTRICITY, '宿舍电费不足',
          `当前余额 ${electricity.balance.toFixed(2)} 度，低于提醒阈值 ${threshold.toFixed(2)} 度`, 'home');
      }
      return new SyncResult(SyncTarget.ELECTRICITY, SyncState.SUCCESS, '后台电费同步完成');
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      if (message.includes('401') || message.includes('412')) throw new Error(message);
      await this.preferences.setBoolean('foreground_electricity_pending', true);
      return new SyncResult(SyncTarget.ELECTRICITY, SyncState.PARTIAL,
        '一卡通会话需在前台读取动态页面，已等待安全 ArkWeb 恢复');
    }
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
      const body = response.result as string;
      if (/uis\.nwpu\.edu\.cn|统一身份认证|name=["']password["']|\/student\/sso-login|berserker-auth\/cas\/login/i
        .test(body)) {
        throw new Error('401 登录会话已失效');
      }
      return body;
    } finally {
      client.destroy();
    }
  }

  private async syncAllBackground(): Promise<SyncResult> {
    const aggregate = new SyncResult(SyncTarget.ALL, SyncState.SUCCESS, '后台同步完成');
    const targets: SyncTarget[] = [SyncTarget.GRADES, SyncTarget.SCHEDULE, SyncTarget.ELECTRICITY];
    for (let index = 0; index < targets.length; index++) {
      let result: SyncResult;
      try {
        result = await this.syncBackground(targets[index]);
      } catch (error) {
        const message = error instanceof Error ? error.message : '后台同步失败';
        const state = message.includes('412') ? SyncState.RISK_CONTROLLED :
          message.includes('401') ? SyncState.AUTH_REQUIRED : SyncState.NETWORK_ERROR;
        result = new SyncResult(targets[index], state, message);
        if (state === SyncState.AUTH_REQUIRED || state === SyncState.RISK_CONTROLLED) {
          await this.markInteractiveAuth(targets[index], state);
        }
      }
      await this.finish(result);
      aggregate.targetResults.push(new SyncTargetResult(result.target, result.state, result.message));
      if (result.state !== SyncState.SUCCESS) aggregate.failedTargets.push(result.target);
      if (result.state === SyncState.AUTH_REQUIRED || result.state === SyncState.RISK_CONTROLLED) {
        for (let pending = index + 1; pending < targets.length; pending++) {
          aggregate.targetResults.push(new SyncTargetResult(targets[pending], SyncState.AUTH_REQUIRED,
            '后台同步已暂停，等待前台认证'));
          aggregate.failedTargets.push(targets[pending]);
        }
        break;
      }
    }
    aggregate.state = aggregate.failedTargets.length === 0 ? SyncState.SUCCESS : SyncState.PARTIAL;
    aggregate.message = aggregate.failedTargets.length === 0 ? '成绩、课表和电费后台同步完成' :
      `后台同步完成，${aggregate.failedTargets.length} 项需要稍后处理`;
    return await this.finish(aggregate);
  }

  private async persistSession(envelope: CollectorEnvelope, successfulIds: string[],
    failedIds: string[]): Promise<void> {
    const context = await this.preferences.loadSessionContext();
    const incoming = envelope.sessionContext;
    const incomingStudentId = incoming?.studentId ?? '';
    const incomingSemesterId = incoming?.currentSemesterId ?? '';
    if (incomingStudentId.length > 0) context.studentId = incomingStudentId;
    if (incomingSemesterId.length > 0) context.currentSemesterId = incomingSemesterId;
    if (context.currentSemesterId.length === 0 && successfulIds.length > 0) {
      context.currentSemesterId = successfulIds[0];
    }
    if (successfulIds.length > 0 || failedIds.length > 0) {
      context.successfulSemesterIds = successfulIds;
      context.failedSemesterIds = failedIds;
    }
    context.verifiedAt = incoming?.verifiedAt ?? Date.now();
    if (context.verifiedAt === 0) context.verifiedAt = Date.now();
    await this.preferences.saveSessionContext(context);
  }

  private uniqueSemesterIds(grades: GradeRecord[]): string[] {
    const values: string[] = [];
    grades.forEach((grade) => {
      if (grade.semesterId.length > 0 && !values.includes(grade.semesterId)) values.push(grade.semesterId);
    });
    return values;
  }

  private async finish(result: SyncResult): Promise<SyncResult> {
    await this.database.saveSyncResult(result);
    await this.preferences.setNumber('last_sync_' + result.target, result.completedAt);
    await this.preferences.setString('last_sync_state_' + result.target, result.state);
    if (result.state === SyncState.SUCCESS || result.state === SyncState.PARTIAL) {
      await this.preferences.setNumber('data_revision', result.completedAt);
    }
    return result;
  }

  private async markInteractiveAuth(target: SyncTarget, state: SyncState): Promise<void> {
    await this.preferences.setString('interactive_auth_target', target);
    if (target !== SyncTarget.ELECTRICITY) {
      await this.preferences.setBoolean('interactive_auth_required', true);
    }
    const detail = state === SyncState.RISK_CONTROLLED ? '校方系统触发安全验证，请打开应用继续' :
      '登录会话已失效，请打开应用重新认证';
    await this.notifications.publish(AppNotificationId.AUTH, '翱翔助手需要认证', detail, 'settings');
  }

  private notificationText(values: string[]): string {
    if (values.length <= 3) {
      return values.join('、');
    }
    return values.slice(0, 3).join('、') + ` 等 ${values.length} 门课程`;
  }

  private async isActiveCampusSchedule(semesterIds: string[]): Promise<boolean> {
    const settings = await this.preferences.loadSettings();
    if (settings.activeScheduleTableId.length === 0) return true;
    return semesterIds.some((semesterId: string) => settings.activeScheduleTableId ===
      AppConstants.CAMPUS_TABLE_PREFIX + semesterId);
  }
}
