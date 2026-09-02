export class AppConstants {
  static readonly BUNDLE_NAME: string = 'cn.nwpu.aoxiangassistant';
  static readonly DATABASE_NAME: string = 'aoxiang.db';
  static readonly DATABASE_VERSION: number = 3;
  static readonly PREFERENCES_NAME: string = 'aoxiang.settings';
  static readonly CREDENTIAL_ALIAS: string = 'aoxiang.credentials.v1';

  static readonly EDUCATION_HOST: string = 'jwxt.nwpu.edu.cn';
  static readonly AUTH_HOST: string = 'uis.nwpu.edu.cn';
  static readonly CARD_HOST: string = 'yktapp.nwpu.edu.cn';
  static readonly EDUCATION_LOGIN: string = 'https://jwxt.nwpu.edu.cn/student/sso-login';
  static readonly EDUCATION_HOME: string = 'https://jwxt.nwpu.edu.cn/student/home';
  static readonly CARD_LOGIN: string =
    'https://yktapp.nwpu.edu.cn/berserker-auth/cas/login/supwisdom?targetUrl=https%3A%2F%2Fyktapp.nwpu.edu.cn%2Fplat';
  static readonly CARD_HOME: string = 'https://yktapp.nwpu.edu.cn/plat/shouyeUser';

  static readonly REQUEST_TIMEOUT_MS: number = 12000;
  static readonly MAX_SEMESTER_CONCURRENCY: number = 4;
  static readonly MIN_BACKGROUND_INTERVAL_HOURS: number = 2;
  static readonly DEFAULT_THEME_COLOR: string = '#0A59F7';
  static readonly COLLECTOR_PROTOCOL_VERSION: number = 2;
  static readonly COLLECTOR_POLL_INTERVAL_MS: number = 1000;
  static readonly COLLECTOR_MAX_ATTEMPTS: number = 180;
  static readonly CREDENTIAL_REDIRECT_GRACE_MS: number = 20000;
  static readonly NAVIGATION_CLICK_COOLDOWN_MS: number = 2500;
  static readonly NAVIGATION_PAGE_COOLDOWN_MS: number = 1500;
  static readonly BACKUP_SCHEMA_VERSION: number = 3;
  static readonly CAMPUS_TABLE_PREFIX: string = 'campus:';
  static readonly DEFAULT_SCHEME_PREFIX: string = 'scheme:';

  static isAllowedCampusUrl(url: string): boolean {
    return AppConstants.matchesOrigin(url, AppConstants.AUTH_HOST) ||
      AppConstants.matchesOrigin(url, AppConstants.EDUCATION_HOST) ||
      AppConstants.matchesOrigin(url, AppConstants.CARD_HOST);
  }

  private static matchesOrigin(url: string, host: string): boolean {
    const origin = 'https://' + host;
    return url === origin || url.startsWith(origin + '/');
  }
}
