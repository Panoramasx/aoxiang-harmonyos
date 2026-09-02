import { InternalDestination, TopDestination } from '../domain/Models';

export class NavigationPolicy {
  static readonly TOP_DESTINATIONS: string[] = [TopDestination.HOME, TopDestination.SCHEDULE,
    TopDestination.GRADES, TopDestination.SETTINGS];

  static normalizeTopDestination(value: string): string {
    if (value === 'manage' || value === InternalDestination.SCHEDULE_MANAGER) return TopDestination.SCHEDULE;
    return NavigationPolicy.TOP_DESTINATIONS.includes(value) ? value : TopDestination.HOME;
  }

  static opensScheduleManager(value: string): boolean {
    return value === 'manage' || value === InternalDestination.SCHEDULE_MANAGER;
  }

  static isAllowedDeepLink(value: string): boolean {
    return NavigationPolicy.TOP_DESTINATIONS.includes(value) || NavigationPolicy.opensScheduleManager(value);
  }
}
