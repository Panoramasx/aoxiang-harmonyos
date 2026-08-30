import { describe, it, expect } from '@ohos/hypium';
import { BusinessRules } from '../main/ets/domain/BusinessRules';
import { Course, CourseSlot, GradeRecord, Semester } from '../main/ets/domain/Models';
import { CampusParsers } from '../main/ets/sync/CampusParsers';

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
    it('compactsWeeks', 0, () => {
      expect(BusinessRules.compactWeeks([1, 2, 3, 5, 7, 8])).assertEqual('1~3,5,7~8周');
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
  });
}
