export class AppTheme {
  static readonly COMPACT_MAX: number = 599;
  static readonly MEDIUM_MAX: number = 839;
  static readonly TOUCH_TARGET: number = 48;
  static readonly BOTTOM_TAB_BAR_HEIGHT: number = 56;
  static readonly TOP_NAVIGATION_HEIGHT: number = 56;
  static readonly GUTTER_COMPACT: number = 16;
  static readonly GUTTER_MEDIUM: number = 24;
  static readonly GUTTER_EXPANDED: number = 32;

  static gutter(widthVp: number): number {
    if (widthVp <= AppTheme.COMPACT_MAX) return AppTheme.GUTTER_COMPACT;
    if (widthVp <= AppTheme.MEDIUM_MAX) return AppTheme.GUTTER_MEDIUM;
    return AppTheme.GUTTER_EXPANDED;
  }

  static rootContentBottom(widthVp: number, navigationIndicatorHeightVp: number): number {
    const safeBottom = Math.max(0, navigationIndicatorHeightVp);
    if (widthVp <= AppTheme.MEDIUM_MAX) {
      return AppTheme.BOTTOM_TAB_BAR_HEIGHT + safeBottom + AppTheme.GUTTER_MEDIUM;
    }
    return safeBottom + AppTheme.GUTTER_EXPANDED;
  }

  static secondaryContentBottom(navigationIndicatorHeightVp: number): number {
    return Math.max(0, navigationIndicatorHeightVp) + AppTheme.GUTTER_EXPANDED;
  }

  /** Width available to the seven-day timetable, excluding the optional expanded detail pane. */
  static scheduleViewport(widthVp: number): number {
    const detailPane = widthVp > AppTheme.MEDIUM_MAX ? 304 : 0;
    return Math.max(1, widthVp - AppTheme.gutter(widthVp) * 2 - detailPane);
  }

  static scheduleTimeAxis(widthVp: number): number {
    const standard = widthVp <= AppTheme.COMPACT_MAX ? 44 : 56;
    return Math.max(1, Math.min(standard, AppTheme.scheduleViewport(widthVp) * 0.18));
  }

  /** Fits all seven days in the viewport; the grid must never require horizontal scrolling. */
  static scheduleDayColumn(widthVp: number): number {
    return Math.max(1, (AppTheme.scheduleViewport(widthVp) - AppTheme.scheduleTimeAxis(widthVp)) / 7);
  }

  static isCompact(widthVp: number): boolean {
    return widthVp <= AppTheme.COMPACT_MAX;
  }

  static isExpanded(widthVp: number): boolean {
    return widthVp > AppTheme.MEDIUM_MAX;
  }

  /** Floating bottom tabs overlay content; the expanded side rail must participate in layout. */
  static navigationOverlapsContent(widthVp: number): boolean {
    return widthVp <= AppTheme.MEDIUM_MAX;
  }
}
