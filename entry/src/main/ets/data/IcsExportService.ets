import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { BusinessRules } from '../domain/BusinessRules';
import { Course, CourseSlot, ScheduleSnapshot, SlotTimeMode } from '../domain/Models';

/**
 * Native ArkTS reimplementation informed by the occurrence-expansion design
 * in shiguangschedule@b137e350. No Kotlin/Compose runtime code is included.
 */
export class IcsExportService {
  static async exportSnapshot(context: common.UIAbilityContext, snapshot: ScheduleSnapshot): Promise<string> {
    const content = IcsExportService.build(snapshot);
    const pickerView = new picker.DocumentViewPicker(context);
    const safeName = snapshot.table.name.replace(/[\\/:*?"<>|]/g, '_');
    const uris = await pickerView.save({ newFileNames: [safeName + '.ics'] });
    if (uris.length === 0) throw new Error('未选择导出位置');
    const file: fileIo.File = await fileIo.open(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      await fileIo.write(file.fd, content);
    } finally {
      await fileIo.close(file);
    }
    return uris[0];
  }

  static build(snapshot: ScheduleSnapshot): string {
    const lines: string[] = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Aoxiang Assistant//HarmonyOS//CN',
      'CALSCALE:GREGORIAN', 'METHOD:PUBLISH', 'X-WR-CALNAME:' + IcsExportService.escape(snapshot.table.name),
      'X-WR-TIMEZONE:Asia/Shanghai'];
    const stamp = IcsExportService.utcTimestamp(new Date());
    snapshot.courses.forEach((course: Course) => {
      course.slots.forEach((slot: CourseSlot) => {
        slot.weekIndexes.forEach((week: number) => {
          if (week < 1 || week > snapshot.semester.weekCount) return;
          const date = BusinessRules.dateForWeekDay(snapshot.semester, week, slot.dayOfWeek);
          const times = IcsExportService.slotTimes(snapshot, course, slot, date);
          if (times.length !== 2) return;
          const dateKey = BusinessRules.localDateKey(date).replace(/-/g, '');
          const uid = (course.id + '-' + slot.id + '-' + dateKey).replace(/[^a-zA-Z0-9._-]/g, '') +
            '@cn.nwpu.aoxiangassistant';
          lines.push('BEGIN:VEVENT');
          lines.push('UID:' + uid);
          lines.push('DTSTAMP:' + stamp);
          lines.push('DTSTART;TZID=Asia/Shanghai:' + dateKey + 'T' + times[0].replace(':', '') + '00');
          lines.push('DTEND;TZID=Asia/Shanghai:' + dateKey + 'T' + times[1].replace(':', '') + '00');
          lines.push('SUMMARY:' + IcsExportService.escape(course.name));
          const location = slot.location || course.location;
          if (location.length > 0) lines.push('LOCATION:' + IcsExportService.escape(location));
          const details = [slot.teacher || course.teacher, course.notes].filter((value: string) => value.length > 0);
          if (details.length > 0) lines.push('DESCRIPTION:' + IcsExportService.escape(details.join('\n')));
          lines.push('END:VEVENT');
        });
      });
    });
    lines.push('END:VCALENDAR');
    return lines.join('\r\n') + '\r\n';
  }

  private static slotTimes(snapshot: ScheduleSnapshot, course: Course, slot: CourseSlot, date: Date): string[] {
    if (slot.timeMode === SlotTimeMode.CLOCK && BusinessRules.validClockRange(
      slot.customStartTime, slot.customEndTime)) return [slot.customStartTime, slot.customEndTime];
    const start = BusinessRules.sectionTime(snapshot.semester, slot.startSection,
      slot.location || course.location, date);
    const end = BusinessRules.sectionTime(snapshot.semester, slot.endSection,
      slot.location || course.location, date);
    return start === null || end === null ? [] : [start.start, end.end];
  }

  private static escape(value: string): string {
    return value.replace(/\\/g, '\\\\').replace(/\r?\n/g, '\\n').replace(/,/g, '\\,').replace(/;/g, '\\;');
  }

  private static utcTimestamp(value: Date): string {
    return value.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}Z$/, 'Z');
  }
}
