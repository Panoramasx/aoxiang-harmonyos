import { describe, it, expect } from '@ohos/hypium';
import { BusinessRules } from '../main/ets/domain/BusinessRules';
import { CollectorPhase, Course, CourseSlot, GradeRecord, ResolvedCourseInterval, ScheduleTable,
  ScheduleTableSource, ScheduleSnapshot, SectionTime, Semester, SlotTimeMode, SyncTarget,
  TimeScheme } from '../main/ets/domain/Models';
import { CampusParsers } from '../main/ets/sync/CampusParsers';
import { ChangeDetector } from '../main/ets/domain/ChangeDetector';
import { AppConstants } from '../main/ets/common/AppConstants';
import { CollectorProtocol } from '../main/ets/sync/CollectorProtocol';
import { AuthenticationPolicy } from '../main/ets/security/AuthenticationPolicy';
import { AppTheme } from '../main/ets/common/AppTheme';
import { NavigationPolicy } from '../main/ets/common/NavigationPolicy';
import { IcsExportService } from '../main/ets/data/IcsExportService';

export default function localUnitTest() {
  describe('AoxiangBusinessRules', () => {
    it('keepsHighestRetake', 0, () => {
      const values: GradeRecord[] = [new GradeRecord('1', '高等数学', 5, 2, 72),
        new GradeRecord('2', '高等数学 ', 5, 4, 92)];
      const result = BusinessRules.keepHighestGrades(values);
      expect(result.length).assertEqual(1); expect(result[0].score).assertEqual(92);
    });
    it('calculatesWeightedScore', 0, () => {
      const values: GradeRecord[] = [new GradeRecord('1', 'A', 2, 4, 90),
        new GradeRecord('2', 'B', 1, 3, 60)];
      expect(BusinessRules.weightedScore(values)).assertEqual(80);
    });
    it('fallsBackToWeightedGpaWhenPortraitIsEmpty', 0, () => {
      const values: GradeRecord[] = [new GradeRecord('1', 'A', 2, 4, 90),
        new GradeRecord('2', 'B', 1, 3, 60)];
      expect(Math.round((BusinessRules.gpaFromGrades(values) ?? 0) * 1000) / 1000).assertEqual(3.667);
    });
    it('compactsWeeks', 0, () => {
      expect(BusinessRules.compactWeeks([1, 2, 3, 5, 7, 8])).assertEqual('1~3,5,7~8周');
    });
    it('parsesMixedOddEvenWeeks', 0, () => {
      expect(JSON.stringify(BusinessRules.parseWeekExpression('4~6(双),7~9(单)周')))
        .assertEqual('[4,6,7,9]');
      expect(JSON.stringify(BusinessRules.parseWeekExpression('第1-4周,6,8（双）')))
        .assertEqual('[1,2,3,4,6,8]');
    });
    it('settlementWindow', 0, () => {
      expect(BusinessRules.isElectricitySettlementTime(new Date('2026-01-01T00:30:00'))).assertTrue();
      expect(BusinessRules.isElectricitySettlementTime(new Date('2026-01-01T01:00:00'))).assertFalse();
    });
    it('validEmptySchedule', 0, () => {
      const payload = '{"semester":{"id":"2026","name":"2026春","startDate":"2026-02-23",' +
        '"endDate":"2026-07-12","weekCount":20},"printData":{"activities":[]}}';
      const result = CampusParsers.parseSchedule(payload);
      expect(result.semesters.length).assertEqual(1); expect(result.courses.length).assertEqual(0);
    });
    it('filtersOnlineCourse', 0, () => {
      const payload = '{"semester":{"id":"s","name":"学期","startDate":"2026-02-23",' +
        '"endDate":"2026-07-12","weekCount":20},"printData":{"activities":[{' +
        '"courseName":"线上课程","courseId":"c","room":"线上","weekIndexes":[1],"weekday":1,' +
        '"startUnit":1,"endUnit":2}]}}';
      expect(CampusParsers.parseSchedule(payload).courses.length).assertEqual(0);
    });
    it('selectsCourseForDate', 0, () => {
      const semester = new Semester('s', '学期', '2026-08-24', '2027-01-10', 20, 13, []);
      const course = new Course('course', 's', '编译原理',
        [new CourseSlot('slot', 'course', [1], 1, 1, 2)]);
      expect(BusinessRules.coursesForDate([course], semester, new Date('2026-08-24T10:00:00')).length)
        .assertEqual(1);
    });
    it('usesFriendshipSeasonTime', 0, () => {
      const semester = new Semester('s', '学期', '2026-02-23', '2027-01-10', 20, 13, []);
      expect(BusinessRules.sectionTime(semester, 7, '友谊校区', new Date('2026-06-01'))?.start)
        .assertEqual('14:30');
      expect(BusinessRules.sectionTime(semester, 7, '友谊校区', new Date('2026-12-01'))?.start)
        .assertEqual('14:00');
    });
    it('comparesSemanticVersions', 0, () => {
      expect(BusinessRules.compareVersions('v2.2.1', '2.2.0')).assertEqual(1);
      expect(BusinessRules.compareVersions('2.2', '2.2.0')).assertEqual(0);
      expect(BusinessRules.compareVersions('2.1.9', '2.2.0')).assertEqual(-1);
    });
    it('detectsGradeUpdates', 0, () => {
      const before = [new GradeRecord('1', '大学物理', 3, 3, 80)];
      const after = [new GradeRecord('2', '大学物理', 3, 4, 92), new GradeRecord('3', '编译原理', 2, 4, 90)];
      const changes = ChangeDetector.grades(before, after);
      expect(changes.updated.length).assertEqual(1);
      expect(changes.added.length).assertEqual(1);
      expect(changes.removed.length).assertEqual(0);
    });
    it('rejectsInvalidElectricity', 0, () => {
      let rejected = false;
      try { CampusParsers.parseElectricity('{"balance":-1}'); } catch (error) { rejected = true; }
      expect(rejected).assertTrue();
    });
    it('acceptsPartialGradePayload', 0, () => {
      const result = CampusParsers.parseGrades('{"gradeResponses":[{"semesterId2studentGrades":{"s":[{' +
        '"published":true,"course":{"nameZh":"数据结构","credits":3},"gaGrade":"88","gp":3.7}]}},null],' +
        '"gpaResponse":{"gpa":3.2}}');
      expect(result.grades.length).assertEqual(1);
      expect(result.gpa).assertEqual(3.2);
    });
    it('rejectsEmptyGradeSuccess', 0, () => {
      let rejected = false;
      try { CampusParsers.parseGrades('{"gradeResponses":[{}],"gpaResponse":{"gpa":3.2}}'); }
      catch (_) { rejected = true; }
      expect(rejected).assertTrue();
    });
    it('mergesMultipleCourseSlots', 0, () => {
      const payload = '{"semester":{"id":"s","name":"学期","startDate":"2026-02-23",' +
        '"endDate":"2026-07-12"},"printData":{"studentTableVm":{"activities":[' +
        '{"courseId":"c","courseName":"操作系统","weekIndexes":[1,2],"weekday":1,"startUnit":1,"endUnit":2},' +
        '{"courseId":"c","courseName":"操作系统","weekIndexes":[1,2],"weekday":3,"startUnit":3,"endUnit":4}' +
        ']}}}';
      const result = CampusParsers.parseSchedule(payload);
      expect(result.courses.length).assertEqual(1);
      expect(result.courses[0].slots.length).assertEqual(2);
    });
    it('allowsOnlyExactCampusOrigins', 0, () => {
      expect(AppConstants.isAllowedCampusUrl('https://jwxt.nwpu.edu.cn')).assertTrue();
      expect(AppConstants.isAllowedCampusUrl('https://uis.nwpu.edu.cn/login')).assertTrue();
      expect(AppConstants.isAllowedCampusUrl('http://jwxt.nwpu.edu.cn/student')).assertFalse();
      expect(AppConstants.isAllowedCampusUrl('https://jwxt.nwpu.edu.cn.attacker.invalid/')).assertFalse();
    });
    it('decodesArkWebCollectorEnvelope', 0, () => {
      const envelope = '{"version":2,"sessionId":"session","mode":"schedule",' +
        '"phase":"api_waiting","target":"schedule","recoverable":true,"authState":"verifying"}';
      expect(CollectorProtocol.decode(envelope, 'schedule', 'session').target).assertEqual('schedule');
      expect(CollectorProtocol.decode(JSON.stringify(envelope)).version).assertEqual(2);
    });
    it('rejectsExpiredCollectorSession', 0, () => {
      const envelope = '{"version":2,"sessionId":"old","mode":"schedule",' +
        '"phase":"api_waiting","target":"schedule","recoverable":true,"authState":"verifying"}';
      let rejected = false;
      try { CollectorProtocol.decode(envelope, 'schedule', 'new'); } catch (error) { rejected = true; }
      expect(rejected).assertTrue();
    });
    it('honorsCredentialRedirectGrace', 0, () => {
      expect(AuthenticationPolicy.shouldWaitForCredentialRedirect(CollectorPhase.CREDENTIALS_PENDING,
        1000, 20000)).assertTrue();
      expect(AuthenticationPolicy.shouldWaitForCredentialRedirect(CollectorPhase.CREDENTIALS_PENDING,
        1000, 22000)).assertFalse();
      expect(AuthenticationPolicy.requiresInteractiveCollectionLogin(SyncTarget.GRADES,
        CollectorPhase.SMS_REQUIRED)).assertTrue();
    });
    it('parsesNestedGpa', 0, () => {
      expect(CampusParsers.parseGpa(JSON.parse('{"data":{"portrait":{"平均学分绩点":"3.876"}}}')))
        .assertEqual(3.876);
      expect(CampusParsers.parseGpa(JSON.parse('{"data":{"cumulative_gpa":"3.76"}}')))
        .assertEqual(3.76);
      const encodedGpa: Object = '{"stdGpaRankDto":{"personalGpa":"3.58"}}';
      expect(CampusParsers.parseGpa(encodedGpa)).assertEqual(3.58);
    });
    it('parsesTeacherObjectsAndEffectiveEnd', 0, () => {
      const payload = '{"semester":{"id":"s","name":"学期","startDate":"2026-02-25",' +
        '"endDate":"2026-12-31"},"printData":{"studentTableVm":{"activities":[{' +
        '"courseId":"c","courseName":"编译原理","weekIndexes":[3],"weekday":5,' +
        '"startUnit":1,"endUnit":2,"teachers":[{"nameZh":"教师甲"},{"teacherName":"教师乙"}]' +
        '}]}}}';
      const result = CampusParsers.parseSchedule(payload);
      expect(result.courses[0].teacher).assertEqual('教师甲、教师乙');
      expect(result.semesters[0].endDate).assertEqual('2026-03-13');
    });
    it('parsesElectricityShowDataObject', 0, () => {
      const result = CampusParsers.parseElectricity('{"map":{"showData":{"当前剩余电量":"36.50元"}}}');
      expect(result.balance).assertEqual(36.5);
    });
    it('parsesElectricityStringAndRowPayloads', 0, () => {
      expect(CampusParsers.parseElectricity('{"balance":"36.50 度"}').balance).assertEqual(36.5);
      const rows = '{"response":{"map":{"showData":[{"name":"电量余额","value":"18.25"}]}}}';
      expect(CampusParsers.parseElectricity(rows).balance).assertEqual(18.25);
      const encoded: string = '"{\\"map\\":{"showData":{"电费余额":"12.40 元"}}}"';
      expect(CampusParsers.parseElectricity(encoded).balance).assertEqual(12.4);
    });
    it('rejectsAllFailedGradeResponses', 0, () => {
      let rejected = false;
      try { CampusParsers.parseGrades('{"gradeResponses":[null],"failedSemesterIds":["s"]}'); }
      catch (error) { rejected = true; }
      expect(rejected).assertTrue();
    });
    it('usesOfficialHdsNavigationMetrics', 0, () => {
      expect(AppTheme.TOUCH_TARGET).assertEqual(48);
      expect(AppTheme.BOTTOM_TAB_BAR_HEIGHT).assertEqual(56);
      expect(AppTheme.TOP_NAVIGATION_HEIGHT).assertEqual(56);
      expect(AppTheme.rootContentBottom(599, 0)).assertEqual(80);
      expect(AppTheme.rootContentBottom(599, 24)).assertEqual(104);
      expect(AppTheme.rootContentBottom(599, 34)).assertEqual(114);
      expect(AppTheme.rootContentBottom(599, 34) - AppTheme.rootContentBottom(599, 0)).assertEqual(34);
      expect(AppTheme.rootContentBottom(600, 24)).assertEqual(104);
      expect(AppTheme.rootContentBottom(839, 34)).assertEqual(114);
      expect(AppTheme.rootContentBottom(840, 24)).assertEqual(56);
      expect(AppTheme.secondaryContentBottom(24)).assertEqual(56);
      expect(AppTheme.navigationOverlapsContent(599)).assertTrue();
      expect(AppTheme.navigationOverlapsContent(600)).assertTrue();
      expect(AppTheme.navigationOverlapsContent(839)).assertTrue();
      expect(AppTheme.navigationOverlapsContent(840)).assertFalse();
    });
    it('fitsSevenScheduleDaysWithoutHorizontalOverflow', 0, () => {
      const compactViewport = AppTheme.scheduleViewport(360);
      const compactUsed = 44 + AppTheme.scheduleDayColumn(360) * 7;
      expect(Math.round(compactUsed * 100)).assertEqual(Math.round(compactViewport * 100));
      expect(Math.round(AppTheme.scheduleDayColumn(360) * 100)).assertEqual(4057);
      const expandedViewport = AppTheme.scheduleViewport(840);
      const expandedUsed = AppTheme.scheduleTimeAxis(840) + AppTheme.scheduleDayColumn(840) * 7;
      expect(Math.round(expandedUsed * 100)).assertEqual(Math.round(expandedViewport * 100));
      const narrowViewport = AppTheme.scheduleViewport(280);
      const narrowUsed = AppTheme.scheduleTimeAxis(280) + AppTheme.scheduleDayColumn(280) * 7;
      expect(Math.round(narrowUsed * 100)).assertEqual(Math.round(narrowViewport * 100));
    });
    it('migratesLegacyManageDestination', 0, () => {
      expect(NavigationPolicy.normalizeTopDestination('manage')).assertEqual('schedule');
      expect(NavigationPolicy.normalizeTopDestination('scheduleManager')).assertEqual('schedule');
      expect(NavigationPolicy.opensScheduleManager('manage')).assertTrue();
      expect(NavigationPolicy.normalizeTopDestination('invalid')).assertEqual('home');
    });
    it('resolvesSectionAndClockIntervals', 0, () => {
      const semester = new Semester('s', '学期', '2026-08-24', '2027-01-10', 20, 2,
        [new SectionTime(1, '08:00', '08:50'), new SectionTime(2, '09:00', '09:50')]);
      const course = new Course('c', 's', '自定义课程');
      const section = new CourseSlot('section', 'c', [1], 1, 1, 2);
      const clock = new CourseSlot('clock', 'c', [1], 1, 1, 1).useClockTime('08:20', '10:10');
      expect(BusinessRules.resolveInterval(course, section, semester, new Date('2026-08-24'))?.startMinute)
        .assertEqual(480);
      expect(BusinessRules.resolveInterval(course, clock, semester, new Date('2026-08-24'))?.endMinute)
        .assertEqual(610);
      expect(BusinessRules.validClockRange('09:30', '09:00')).assertFalse();
    });
    it('laysOutFiveOverlappingCoursesAndReusesLaneAtBoundary', 0, () => {
      const values: ResolvedCourseInterval[] = [];
      for (let index = 0; index < 5; index++) {
        const course = new Course('c' + index, 's', '课程' + index);
        const slot = new CourseSlot('slot' + index, course.id, [1], 1, 1, 2);
        values.push(new ResolvedCourseInterval(course, slot, 480, 540));
      }
      const nextCourse = new Course('next', 's', '相邻课程');
      values.push(new ResolvedCourseInterval(nextCourse,
        new CourseSlot('next-slot', 'next', [1], 1, 2, 3), 540, 600));
      const laidOut = BusinessRules.layoutOverlaps(values);
      expect(laidOut[0].laneCount).assertEqual(5);
      expect(laidOut[4].lane).assertEqual(4);
      expect(laidOut[5].lane).assertEqual(0);
      expect(laidOut[5].laneCount).assertEqual(1);
    });
    it('mergesEquivalentSlotsAcrossWeekRangesBeforeOverlapLayout', 0, () => {
      const first = new CourseSlot('first', 'course', [1, 2, 3], 2, 3, 4, '张老师', '教西B201');
      const second = new CourseSlot('second', 'course', [4, 5, 6], 2, 3, 4, '李老师', '教西B201');
      const differentTime = new CourseSlot('third', 'course', [1, 2], 2, 5, 6, '张老师', '教西B201');
      const merged = BusinessRules.mergeEquivalentSlots([first, second, differentTime]);
      expect(merged.length).assertEqual(2);
      expect(JSON.stringify(merged[0].weekIndexes)).assertEqual('[1,2,3,4,5,6]');
      expect(merged[0].teacher).assertEqual('张老师、李老师');
      expect(merged[1].id).assertEqual('third');
    });
    it('exportsExpandedIcsWithStableUidAndEscaping', 0, () => {
      const semester = new Semester('s', '秋季', '2026-08-24', '2026-09-06', 2, 2,
        [new SectionTime(1, '08:00', '08:50'), new SectionTime(2, '09:00', '09:50')]);
      const table = new ScheduleTable('table', 's', '我的课表', ScheduleTableSource.CUSTOM, 'scheme');
      const course = new Course('course', 's', '设计,实践',
        [new CourseSlot('slot', 'course', [1, 2], 1, 1, 2, '教师;甲', '教室')]);
      course.tableId = table.id;
      const value = IcsExportService.build(new ScheduleSnapshot(table, semester,
        new TimeScheme('scheme', 's', '默认', semester.sectionTimes), [course]));
      expect(value.includes('\r\n')).assertTrue();
      expect(value.split('BEGIN:VEVENT').length - 1).assertEqual(2);
      expect(value.includes('SUMMARY:设计\\,实践')).assertTrue();
      expect(value.includes('course-slot-20260824@cn.nwpu.aoxiangassistant')).assertTrue();
      expect(value.includes('Cookie')).assertFalse();
    });
  });
}
