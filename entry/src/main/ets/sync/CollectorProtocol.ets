import { AppConstants } from '../common/AppConstants';
import { CollectorEnvelope, CollectorMode, CollectorPhase } from '../domain/Models';

/**
 * Normalizes ArkWeb JavaScript results before they cross into the sync layer.
 *
 * A physical device normally returns the JSON text produced by the collector.
 * Some emulator ArkWeb versions JSON-encode that text once more, so one parse
 * yields a string instead of the envelope object.
 */
export class CollectorProtocol {
  private static readonly PHASES: string[] = [
    CollectorPhase.CREDENTIALS_VALID, CollectorPhase.INTERACTIVE_LOGIN, CollectorPhase.SMS_ERROR,
    CollectorPhase.SMS_REQUIRED, CollectorPhase.SMS_SUBMITTING, CollectorPhase.CREDENTIALS_ERROR,
    CollectorPhase.CREDENTIALS_SUBMITTING, CollectorPhase.CREDENTIALS_PENDING,
    CollectorPhase.CREDENTIALS_REQUIRED, CollectorPhase.CLICKED, CollectorPhase.PAGE,
    CollectorPhase.WAITING, CollectorPhase.API_WAITING, CollectorPhase.API_UNAVAILABLE,
    CollectorPhase.TARGET_ERROR, CollectorPhase.GRADE_API_RAW, CollectorPhase.SCHEDULE_API_RAW,
    CollectorPhase.ELECTRICITY_API_RAW, CollectorPhase.DATA, CollectorPhase.PORTRAIT_PAGE,
    CollectorPhase.PORTRAIT_DATA, CollectorPhase.SCHEDULE_DATA, CollectorPhase.ELECTRICITY_DATA
  ];

  static decode(raw: string, expectedMode: string = '', expectedSessionId: string = ''): CollectorEnvelope {
    let parsed = JSON.parse(raw) as Object;
    if (typeof parsed === 'string') {
      parsed = JSON.parse(parsed as string) as Object;
    }
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      throw new Error('采集协议返回格式无效');
    }
    const envelope = parsed as CollectorEnvelope;
    if (envelope.version !== AppConstants.COLLECTOR_PROTOCOL_VERSION) {
      throw new Error('采集协议版本不匹配');
    }
    const mode = envelope.mode === undefined || envelope.mode.length === 0 ? envelope.target : envelope.mode;
    if (mode === undefined || !CollectorProtocol.isMode(mode)) {
      throw new Error('采集协议目标无效');
    }
    envelope.mode = mode;
    envelope.target = mode;
    if (!CollectorProtocol.PHASES.includes(envelope.phase as string)) {
      throw new Error('采集协议阶段无效');
    }
    if (expectedMode.length > 0 && mode !== expectedMode) {
      throw new Error('采集协议目标不匹配');
    }
    if (expectedSessionId.length > 0 && envelope.sessionId !== expectedSessionId) {
      throw new Error('采集协议会话已失效');
    }
    return envelope;
  }

  private static isMode(value: string): boolean {
    return value === CollectorMode.BOOTSTRAP || value === CollectorMode.VALIDATE ||
      value === CollectorMode.GRADES || value === CollectorMode.SCHEDULE ||
      value === CollectorMode.ELECTRICITY;
  }
}
