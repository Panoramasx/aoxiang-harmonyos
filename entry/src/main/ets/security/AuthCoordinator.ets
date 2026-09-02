import { webview } from '@kit.ArkWeb';
import { AppConstants } from '../common/AppConstants';
import { AppPreferences } from '../data/AppPreferences';
import { AuthState, CampusCredentials, SyncTarget } from '../domain/Models';
import { CredentialVault } from './CredentialVault';

export class AuthCoordinator {
  private preferences: AppPreferences;
  private vault: CredentialVault;

  constructor(preferences: AppPreferences, vault: CredentialVault) {
    this.preferences = preferences;
    this.vault = vault;
  }

  async state(): Promise<AuthState> {
    if (await this.preferences.getBoolean('interactive_auth_required', false)) {
      const stored = await this.preferences.getString('auth_state', AuthState.INTERACTIVE_REQUIRED);
      return stored === AuthState.RISK_CONTROLLED ? AuthState.RISK_CONTROLLED : AuthState.INTERACTIVE_REQUIRED;
    }
    const cookie = await webview.WebCookieManager.fetchCookie('https://' + AppConstants.EDUCATION_HOST);
    const verifiedAt = await this.preferences.getNumber('session_verified_at', 0);
    return cookie.length > 0 && verifiedAt > 0 ? AuthState.AUTHENTICATED : AuthState.SIGNED_OUT;
  }

  async requireInteractive(target: SyncTarget, riskControlled: boolean = false): Promise<void> {
    await this.preferences.setBoolean('interactive_auth_required', true);
    await this.preferences.setString('interactive_auth_target', target);
    await this.preferences.setString('auth_state', riskControlled ? AuthState.RISK_CONTROLLED :
      AuthState.INTERACTIVE_REQUIRED);
  }

  async markAuthenticated(protectedUrl: string = ''): Promise<void> {
    if (protectedUrl.length > 0 && (!protectedUrl.startsWith('https://' + AppConstants.EDUCATION_HOST + '/student/') ||
      protectedUrl.includes('/sso-login'))) {
      throw new Error('尚未进入受保护的教务页面');
    }
    await this.preferences.setBoolean('interactive_auth_required', false);
    await this.preferences.setString('auth_state', AuthState.AUTHENTICATED);
    await this.preferences.setNumber('credential_failure_count', 0);
    await this.preferences.setBoolean('credentials_verified', true);
    await this.preferences.setNumber('session_verified_at', Date.now());
  }

  async recordCredentialFailure(): Promise<number> {
    const current = await this.preferences.getNumber('credential_failure_count', 0);
    const next = Math.min(2, current + 1);
    await this.preferences.setNumber('credential_failure_count', next);
    await this.preferences.setBoolean('credentials_verified', false);
    return next;
  }

  async remember(credentials: CampusCredentials, enabled: boolean): Promise<void> {
    await this.preferences.setBoolean('remember_account', enabled);
    if (enabled) {
      await this.vault.save(credentials);
    } else {
      await this.vault.clear();
    }
  }

  async clear(): Promise<void> {
    await this.vault.clear();
    await webview.WebCookieManager.clearAllCookies();
    await this.preferences.clearAuthentication();
  }
}
