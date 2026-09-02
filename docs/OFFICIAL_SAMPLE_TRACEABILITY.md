# 官方样例追溯

本项目仅借鉴 HarmonyOS 官方样例的架构与 API 用法，业务逻辑均为本项目的 ArkTS 原生实现。
参考实现必须先核对 Compatible SDK 23，再进入产品代码。

| 能力 | 官方来源与源码位置 | 固定版本 | 许可证 | 本项目适配 |
| --- | --- | --- | --- | --- |
| 多设备响应式布局 | [`ResponsiveLayout`](https://gitcode.com/HarmonyOS_Samples/ResponsiveLayout)，`entry/src/main/ets/pages` | `765c59c9` | Apache-2.0（仓库 `LICENSE`） | `WindowInfo.ets` 监听窗口和避让区；`AppTheme.ets` 固定 600/840vp 断点，840vp 起切换左侧导航与双栏 |
| HDS 主导航与悬浮标签栏 | `sample_in_harmonyos/features/abilitycommon/src/main/ets/view/HomeView.ets` | `bcc6b03e` | Apache-2.0 | `Index.ets` 使用 `HdsNavigation/HdsNavDestination/HdsTabs`、系统 `SymbolGlyph`、`BottomTabBarStyle`、沉浸式自适应材质、`barOverlap` 与 `DividerMode.FOLLOW_SCROLL`；紧凑/中等窗口的标签内容固定为 56vp |
| 窗口及安全区 | `sample_in_harmonyos/common/src/main/ets/util/WindowUtil.ets` | `bcc6b03e` | Apache-2.0 | `WindowInfo.ets` 使用 `windowSizeChange`、`avoidAreaChange` 和系统窗口宽度断点；根目的页进入顶部/底部沉浸区，`rootContentBottom/secondaryContentBottom` 分别处理悬浮标签页与二级页避让，隐藏导航时不改变正文高度 |
| 顶部导航与列表卡片 | `sample_in_harmonyos/common/src/main/ets/component/TopNavigationView.ets`、`HmosListItem.ets` | `bcc6b03e` | Apache-2.0 | `AppTopNavigation.ets` 统一 56vp 标题栏、状态省略和 48vp 主操作；页面使用系统语义色、字号、间距及 level4/8/12 圆角，成绩页采用 `HdsListItemCard`，认证页使用全屏 `HdsNavDestination` |
| 滚动导航动效 | `sample_in_harmonyos/features/commonbusiness/src/main/ets/viewmodel/BaseHomeViewModel.ets`、`features/devpractices/src/main/ets/view/PracticesView.ets` | `bcc6b03e` | Apache-2.0 | 四个顶级页各自绑定 `HdsTabsController.bindScroller`；按官方 `handleTabBarAnimation` 语义在用户滚动回调中调用 `applyHideAnimation/applyShowAnimation`，切换标签时强制恢复，减少动画开启时保持可见 |
| 代码工坊应用结构 | [`sample_in_harmonyos`](https://gitcode.com/HarmonyOS_Samples/sample_in_harmonyos)，各样例的 `AppScope`、`entry/src/main` | `bcc6b03e` | Apache-2.0（仓库 `LICENSE`） | Stage 模型、资源限定目录、手机/平板/2in1 工程声明与模块化页面 |
| ArkUI 与 ArkData | [`guide-snippets`](https://gitcode.com/HarmonyOS_Samples/guide-snippets)，`ArkUI`、`ArkData`、`ArkWeb` 指南对应工程 | `4dab9637` | Apache-2.0（仓库 `LICENSE`） | 语义资源、RDB 事务、Preferences、ArkWeb URL/SSL 拦截和窗口宽度响应 |
| HUKS | [`applications_app_samples`](https://gitcode.com/openharmony/applications_app_samples)，`code/DocsSample/Security/UniversalKeystoreKit` | `8f2a03a8` | Apache-2.0（仓库 `LICENSE`） | `CredentialVault.ets` 使用不可导出 AES-256-GCM 密钥与独立随机 Nonce |
| WorkScheduler 与通知 | 同上，`code/BasicFeature/TaskManagement/WorkScheduler`、`code/SystemFeature/Notification` | `8f2a03a8` | Apache-2.0 | 三个幂等周期任务、系统延迟语义、WantAgent 参数化深链 |
| 服务卡片 | 同上，`code/SystemFeature/Widget` | `8f2a03a8` | Apache-2.0 | `FormExtensionAbility`、`@Entry(LocalStorage)`、五类无敏感信息动态 DTO |

## 实施约束

- 不复制 Android Java UI 或生命周期代码；Android v2.2.2 只作为功能语义和脱敏接口协议基线。
- 不从非白名单域名加载网页，不忽略 SSL 错误，不记录账号、Cookie、令牌、验证码或真实业务响应。
- 所有触控目标不小于 48vp；主导航固定为首页、课表、成绩、设置四项并同时展示图标与文字。
- 组件背景、正文、分割线使用 `sys.color.*`，间距与圆角优先使用 `sys.float.*`；西工大蓝仅作品牌强调色和课程色。
- 手机真机和平板真机作为发布门槛；2in1 使用 Previewer/模拟器覆盖窗口缩放、键鼠与宽屏布局。

固定版本通过 `git ls-remote` 核对；本项目未复制官方样例文件，仅依据对应 API 用法重新实现，因此不把官方源码版权头混入本项目文件。若未来直接复制片段，必须在文件头和 `NOTICE.md` 中补充来源路径、固定提交和许可证声明。

## 本地参考仓库

为便于检索和后续更新，参考仓库以独立同级目录存放，不作为本项目依赖或 Git 子模块：

- Android 功能基线：`../aoxiang-assistant`，当前 `main@6d3b2277`。
- HarmonyOS 代码工坊：`../sample_in_harmonyos`，当前 `master@bcc6b03e`。

需要同步上游时，进入对应目录执行 `git pull --ff-only`；开发中引用实现前仍应记录具体提交和源码路径。
