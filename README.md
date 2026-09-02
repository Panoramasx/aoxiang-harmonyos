# 翱翔助手 HarmonyOS

面向 HarmonyOS 6.1.0（API 23）的西工大校园助手原生重写，覆盖手机、平板和二合一设备。
应用 ID 为 `cn.nwpu.aoxiangassistant`，Target SDK 26.0.0。

## 能力

- ArkUI/HDS 四入口响应式 UI；课表管理归入课表二级页；840vp 以下使用沉浸式悬浮底部 `HdsTabs`，840vp 起切换左侧标签栏、双栏与多栏。
- 加密 RDB、Preferences、HUKS AES-256-GCM 和原子数据替换。
- ArkWeb 校方域名白名单、隐私窗口、SSL 拒绝，以及“结构化接口优先、页面/Vue 回退”的采集协议 v2。
- 三类 WorkScheduler 任务、差异通知、五类动态数据卡片、参数校验深链和 FilePicker JSON 导入导出。
- 重修取最高、GPA 学生画像、加权成绩、空课表、线上课过滤、友谊校区作息与电费结算规则。
- RDB v3 多课表与独立作息方案；校方表只读、自定义表隔离编辑，支持节次/时钟混排和任意重叠分栏。
- 当前课表 ICS 实际课次导出，以及只含未来七日课程和概览指标的脱敏服务卡片快照。

## 构建

使用 DevEco Studio 与 HarmonyOS SDK 26，Compatible SDK 保持 6.1.0(23)，执行 `assembleHap`。
发布前在 `build-profile.json5` 配置项目所有者提供的正式签名；签名密钥不得进入仓库。
命令行可用 `deveco` / `devecocli` 做 ArkTS、API 与工程检查。

### 在 macOS 上接续开发

1. 安装适用于 Apple Silicon 的 DevEco Studio，并通过 SDK Manager 安装 HarmonyOS SDK 6.1.0（API 23）与 SDK 26 工具链。
2. 克隆仓库后直接在 DevEco Studio 中打开项目根目录，等待 OHPM/Hvigor 同步依赖。
3. 在本机重新创建自动调试签名。仓库不会包含 `.p12`、`.p7b`、证书、签名密码或设备 UDID。
4. 如需 AppGallery Connect 能力，从项目所有者账户重新下载 `agconnect-services.json` 放入根目录；该文件不会提交。
5. 连接已登记到调试 Profile 的设备后，通过 DevEco Studio Run，或执行 `assembleHap` 构建未签名 HAP。

Windows 与 macOS 应各自维护本机签名配置，不要提交生成后的签名字段或绝对路径。

至少真机验证 API 23 手机和平板；二合一按计划使用 Previewer/模拟器验收。后台任务由系统择机调度，不保证精确时刻。
参见 [NOTICE.md](NOTICE.md)、[PRIVACY.md](PRIVACY.md)、[拾光课程表复用记录](docs/SHIGUANGSCHEDULE_REUSE_ASSESSMENT.md)
与 [接口适配说明](docs/API_ADAPTATION.md)。
