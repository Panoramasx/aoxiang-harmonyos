import { AppConstants } from '../common/AppConstants';
import { CollectorPhase, SyncTarget } from '../domain/Models';

export class AuthenticationPolicy {
  static isExplicitCredentialError(phase: CollectorPhase): boolean {
    return phase === CollectorPhase.CREDENTIALS_ERROR;
  }

  static shouldWaitForCredentialRedirect(phase: CollectorPhase, submittedAt: number,
    now: number = Date.now()): boolean {
    return phase === CollectorPhase.CREDENTIALS_PENDING && submittedAt > 0 &&
      now - submittedAt < AppConstants.CREDENTIAL_REDIRECT_GRACE_MS;
  }

  static requiresInteractiveCollectionLogin(target: SyncTarget, phase: CollectorPhase): boolean {
    const collection = target === SyncTarget.GRADES || target === SyncTarget.SCHEDULE ||
      target === SyncTarget.ELECTRICITY;
    return collection && (phase === CollectorPhase.CREDENTIALS_REQUIRED ||
      phase === CollectorPhase.CREDENTIALS_ERROR || phase === CollectorPhase.INTERACTIVE_LOGIN ||
      phase === CollectorPhase.SMS_REQUIRED || phase === CollectorPhase.SMS_ERROR);
  }
}
