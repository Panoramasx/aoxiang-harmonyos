import { Course, DataChangeSet, GradeRecord } from './Models';
import { BusinessRules } from './BusinessRules';

export class ChangeDetector {
  static grades(before: GradeRecord[], after: GradeRecord[]): DataChangeSet {
    return ChangeDetector.detect(
      before.map((value: GradeRecord) => new ComparableItem(BusinessRules.normalizeCourseName(value.course),
        value.course, `${value.score}|${value.point}|${value.credits}|${value.detail}`)),
      after.map((value: GradeRecord) => new ComparableItem(BusinessRules.normalizeCourseName(value.course),
        value.course, `${value.score}|${value.point}|${value.credits}|${value.detail}`)));
  }

  static courses(before: Course[], after: Course[]): DataChangeSet {
    return ChangeDetector.detect(
      before.map((value: Course) => new ComparableItem(ChangeDetector.courseKey(value), value.name,
        ChangeDetector.courseSignature(value))),
      after.map((value: Course) => new ComparableItem(ChangeDetector.courseKey(value), value.name,
        ChangeDetector.courseSignature(value))));
  }

  private static detect(before: ComparableItem[], after: ComparableItem[]): DataChangeSet {
    const changes = new DataChangeSet();
    before.forEach((oldValue: ComparableItem) => {
      const current = after.find((value: ComparableItem) => value.key === oldValue.key);
      if (current === undefined) changes.removed.push(oldValue.name);
      else if (current.signature !== oldValue.signature) changes.updated.push(current.name);
    });
    after.forEach((current: ComparableItem) => {
      if (!before.some((value: ComparableItem) => value.key === current.key)) changes.added.push(current.name);
    });
    return changes;
  }

  private static courseKey(value: Course): string {
    return value.semesterId + ':' + BusinessRules.normalizeCourseName(value.name);
  }

  private static courseSignature(value: Course): string {
    const slots = value.slots.map((slot) => `${slot.dayOfWeek}/${slot.startSection}/${slot.endSection}/` +
      `${slot.weekIndexes.join(',')}/${slot.location}/${slot.teacher}`).sort().join('|');
    return `${value.code}|${value.teacher}|${value.location}|${value.notes}|${slots}`;
  }
}

class ComparableItem {
  key: string;
  name: string;
  signature: string;
  constructor(key: string, name: string, signature: string) {
    this.key = key;
    this.name = name;
    this.signature = signature;
  }
}
