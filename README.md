# 翱翔助手 HarmonyOS

面向 HarmonyOS 6.1.0（API 23）的西工大校园助手原生重写，覆盖手机、平板和二合一设备。
应用 ID 为 `cn.nwpu.aoxiangassistant`，Target SDK 26.0.0。

## 能力

- ArkUI 五入口响应式 UI；840vp 左侧导航，600vp 起宽屏详情区。
- 加密 RDB、Preferences、HUKS AES-256-GCM 和原子数据替换。
- ArkWeb 校方域名白名单、隐私窗口、SSL 拒绝、同源采集与 ArkTS 解析。
- 三类 WorkScheduler 任务、五类通知、五类静态卡片、深链和 FilePicker JSON 导入导出。
- 重修取最高、GPA 学生画像、加权成绩、空课表、线上课过滤、友谊校区作息与电费结算规则。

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

至少真机验证 API 23 手机、平板和二合一。后台任务由系统择机调度，不保证精确时刻。
参见 [NOTICE.md](NOTICE.md)、[PRIVACY.md](PRIVACY.md) 与 [接口适配说明](docs/API_ADAPTATION.md)。
