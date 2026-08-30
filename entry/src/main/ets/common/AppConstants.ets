export class AppConstants {
  static readonly BUNDLE_NAME: string = 'cn.nwpu.aoxiangassistant';
  static readonly DATABASE_NAME: string = 'aoxiang.db';
  static readonly DATABASE_VERSION: number = 1;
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

  static isAllowedCampusUrl(url: string): boolean {
    return url.startsWith('https://' + AppConstants.AUTH_HOST + '/') ||
      url.startsWith('https://' + AppConstants.EDUCATION_HOST + '/') ||
      url.startsWith('https://' + AppConstants.CARD_HOST + '/');
  }
}
