# 拾光课程表可复用能力落地记录

## 固定基线与边界

- 只读参考仓库：`/Users/pano/Documents/aoxiangassistant/shiguangschedule`
- 上游：`XingHeYuZhuan/shiguangschedule`
- 固定提交：`b137e35008169dd3d12483bd4798a2a3cb9b61a6`
- 许可证：Apache License 2.0
- 采用方式：理解领域语义后使用 ArkTS/HarmonyOS Kit 原生重写，不将参考仓库作为依赖或子模块。

明确不采用 Compose Multiplatform、Room、Koin、Ktor、Android RemoteViews/Widget、WebDAV、学校适配市场、
日历账户、勿扰自动化、节假日服务和自由背景系统。

## 源码追溯

| 可复用设计 | 拾光参考路径 | HarmonyOS 原生落点 |
| --- | --- | --- |
| 课程、周次与独立节次 | `shared/.../data/db/main/Course.kt`、`CourseWeek.kt`、`TimeSlot.kt` | `domain/Models.ets`、`data/CampusDatabase.ets` |
| 时间网格与重叠呈现 | `shared/.../ui/schedule/components/ScheduleGrid.kt`、`ScheduleGridComponents.kt` | `domain/BusinessRules.ets`、`pages/SchedulePage.ets` |
| 作息方案管理 | `shared/.../ui/settings/time/TimeSlotManagementScreen.kt` | `pages/ManagePage.ets`、`time_scheme*` RDB 表 |
| ICS 实际课次展开 | `shared/.../tool/IcsExportTool.kt` | `data/IcsExportService.ets`（DocumentPicker、Asia/Shanghai、稳定 UID） |
| 桌面卡片快照 | `shared/src/commonMain/proto/widget_snapshot.proto`、`androidApp/.../widget/WidgetUpdateHelper.kt` | `widgets/CardDataService.ets`、`card_snapshot` RDB 表 |

## 已落地语义

- RDB schema v3：多课表、独立作息方案、课程所属课表、自定义时钟时段和脱敏卡片快照。
- 校方课表只读且按成功学期原子替换；自定义/导入课表不会被同步覆盖。
- 校方课表可复制为自定义课表，课表、学期、课程、时段和作息方案 ID 全部重新生成。
- 节次与 `HH:mm` 时段统一解析为时间区间；任意数量重叠课程采用连通组与稳定贪心分栏。
- 当前课表驱动首页、课表页、课程变更通知、未来七日卡片快照与 ICS 导出。
- JSON schema v3 支持课表、作息方案、当前课表和自定义时段；v1/v2 自动生成默认结构。

## 安全与数据边界

卡片快照和 ICS 不包含账号、Cookie、验证码、学生 ID、成绩明细或完整业务响应。参考仓库内不写入本项目
数据；测试只使用完全虚构的课程、学期和时间。
