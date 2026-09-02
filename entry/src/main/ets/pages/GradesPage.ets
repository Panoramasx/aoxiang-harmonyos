import { AppTheme } from '../common/AppTheme';
import { BusinessRules } from '../domain/BusinessRules';
import { GradeRecord } from '../domain/Models';
import { HdsListItemCard, SuffixText } from '@kit.UIDesignKit';

enum GradeMetricKind {
  GPA,
  WEIGHTED_SCORE
}

@Component
export struct GradesPage {
  @Prop widthVp: number = 360;
  @Prop bottomInsetVp: number = 0;
  @Link grades: GradeRecord[];
  @Link gpa: number | null;
  @Prop reducedMotion: boolean = false;
  scroller: Scroller = new Scroller();
  onScrollDirection: (offset: number) => void = () => {};
  @State selectedId: string = '';

  build() {
    if (this.widthVp >= 840) {
      Row({ space: $r('sys.float.padding_level8') }) {
        this.GradeList()
        this.Overview(false)
      }
      .padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
        bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) })
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
    } else {
      Scroll(this.scroller) {
        Column({ space: $r('sys.float.padding_level6') }) {
          this.Overview(true)
          this.GradeItems()
        }
        .padding({ left: AppTheme.gutter(this.widthVp), right: AppTheme.gutter(this.widthVp),
          bottom: AppTheme.rootContentBottom(this.widthVp, this.bottomInsetVp) })
        .width('100%')
      }
      .width('100%')
      .layoutWeight(1)
      .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
      .onScrollFrameBegin((offset: number, state: ScrollState) => {
        if (state === ScrollState.Scroll) this.onScrollDirection(offset);
        return { offsetRemain: offset };
      })
    }
  }

  @Builder private GradeList() {
    Scroll(this.scroller) {
      Column({ space: $r('sys.float.padding_level4') }) {
        this.GradeItems()
      }.width('100%')
    }
    .layoutWeight(1)
    .edgeEffect(this.reducedMotion ? EdgeEffect.Fade : EdgeEffect.Spring, { alwaysEnabled: true })
    .onScrollFrameBegin((offset: number, state: ScrollState) => {
      if (state === ScrollState.Scroll) this.onScrollDirection(offset);
      return { offsetRemain: offset };
    })
  }

  @Builder private GradeItems() {
    if (this.grades.length === 0) {
      this.EmptyState()
    }
    ForEach(this.grades, (grade: GradeRecord) => {
      Column({ space: $r('sys.float.padding_level3') }) {
        HdsListItemCard({
          textItem: {
            primaryText: { text: grade.course },
            secondaryText: { text: grade.credits.toFixed(1) + ' 学分 · ' + grade.category + ' · ' +
              (grade.point === null ? '绩点 --' : '绩点 ' + grade.point.toFixed(2)) }
          },
          suffixItem: new SuffixText({ text: grade.score === null ? '--' : grade.score.toFixed(1) }),
          cardBorderRadius: $r('sys.float.corner_radius_level8'),
          cardBackgroundColor: $r('sys.color.comp_background_primary'),
          onClick: () => this.toggleGrade(grade.id)
        })
        if (this.selectedId === grade.id && grade.detail.length > 0) {
          Text(grade.detail).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary'))
            .padding({ left: $r('sys.float.padding_level8'), right: $r('sys.float.padding_level8'),
              bottom: $r('sys.float.padding_level4') }).width('100%')
            .transition(TransitionEffect.OPACITY)
        }
      }.width('100%').accessibilityText(grade.course + '，成绩' +
        (grade.score === null ? '未知' : grade.score.toFixed(1)) +
        (this.selectedId === grade.id ? '，详情已展开' : '，详情已收起'))
    }, (grade: GradeRecord) => grade.id)
  }

  @Builder private Overview(inline: boolean) {
    Column({ space: $r('sys.float.padding_level6') }) {
      Text('成绩概览').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold).width('100%')
      if (inline) {
        Row({ space: $r('sys.float.padding_level8') }) {
          this.OverviewMetric(GradeMetricKind.GPA, 'GPA')
          Divider().vertical(true).color($r('sys.color.comp_divider')).height(48)
          this.OverviewMetric(GradeMetricKind.WEIGHTED_SCORE, '加权平均')
        }.width('100%')
      } else {
        this.OverviewMetric(GradeMetricKind.GPA, 'GPA')
        Divider().color($r('sys.color.comp_divider'))
        this.OverviewMetric(GradeMetricKind.WEIGHTED_SCORE, '加权平均成绩')
      }
      Text('共 ' + this.grades.length + ' 门课程').fontSize($r('sys.float.Body_M'))
        .fontColor($r('sys.color.font_secondary')).width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .width(inline ? '100%' : 320)
    .padding($r('sys.float.padding_level8'))
    .backgroundColor($r('sys.color.comp_background_primary'))
    .borderRadius($r('sys.float.corner_radius_level8'))
  }

  // Read linked state in the builder body instead of passing a computed value.
  // This prevents a cached HdsTabs destination from retaining the first value.
  @Builder private OverviewMetric(kind: GradeMetricKind, label: string) {
    Column({ space: $r('sys.float.padding_level2') }) {
      Text(this.metricValue(kind)).fontSize($r('sys.float.Title_L')).fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.interactive_active')).maxLines(1)
      Text(label).fontSize($r('sys.float.Body_S')).fontColor($r('sys.color.font_secondary')).maxLines(1)
    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
  }

  @Builder private EmptyState() {
    Column({ space: $r('sys.float.padding_level4') }) {
      Text('暂无成绩').fontSize($r('sys.float.Title_M')).fontWeight(FontWeight.Bold)
      Text('完成校方认证后同步；失败时会保留上一次可用数据。').fontSize($r('sys.float.Body_M'))
        .fontColor($r('sys.color.font_secondary')).textAlign(TextAlign.Center)
    }.padding($r('sys.float.padding_level12')).width('100%').backgroundColor($r('sys.color.comp_background_primary'))
      .borderRadius($r('sys.float.corner_radius_level8'))
  }

  private toggleGrade(id: string): void {
    const next = this.selectedId === id ? '' : id;
    if (this.reducedMotion) {
      this.selectedId = next;
      return;
    }
    this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => this.selectedId = next);
  }

  private weighted(): string {
    const value = BusinessRules.weightedScore(this.grades);
    return value === null ? '--' : value.toFixed(2);
  }

  private metricValue(kind: GradeMetricKind): string {
    if (kind === GradeMetricKind.GPA) return this.gpa === null ? '--' : this.gpa.toFixed(3);
    return this.weighted();
  }
}
