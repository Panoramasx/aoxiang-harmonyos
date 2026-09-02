# DevEco CLI 与模拟器诊断

本机已安装 `@deveco/deveco-cli@1.3.0-stable`（命令 `devecocli`）和 DevEco Studio 6.1 工具链。按华为官方命令行指南，`devecocli` 提供项目构建、设备和模拟器封装；底层模拟器控制由 `Emulator` 完成，设备连接由 `hdc` 完成。

## 环境初始化

在项目根目录执行：

```zsh
source scripts/deveco_env.zsh
```

脚本设置 `DEVECO_SDK_HOME`、`HDC_SDK_PATH`、`HDC_HOME`，并将 Emulator、HDC 和 Command Line Tools 加入当前终端的 `PATH`。路径可通过 `AOXIANG_DEVECOSTUDIO_ROOT` 与 `AOXIANG_COMMAND_LINE_ROOT` 覆盖，不写入账号、签名或 AppGallery 配置。

## 设备和模拟器检查

```zsh
devecocli device list
devecocli emulator list --format json
Emulator -list -details
hdc list targets -v
```

本机当前实例：

- `Mate 70 Pro+`：HarmonyOS 7.0.0(26.0.0)，实例已登记，状态为 stopped。
- `MateBook Pro`：HarmonyOS 6.0.2(22)，实例已登记，状态为 stopped。

Mate 70 Pro+ 的镜像目录为 `/Users/pano/Library/Huawei/Sdk/system-image/HarmonyOS-7.0.0/phone_all_arm`，文件存在，但当前 CLI 启动仍报告镜像缺失；直接使用显式实例目录启动时又受到本机图形服务限制。因此在 DevEco Studio 的 Device Manager 中重新绑定镜像或重建实例，是当前最稳妥的恢复方式。

## 启动与部署

镜像和图形服务恢复后：

```zsh
devecocli emulator start 'Mate 70 Pro+'
devecocli run --device 'Mate 70 Pro+' --module entry --product default
devecocli ui screenshot --device 'Mate 70 Pro+' --output /tmp/aoxiang-home.png
```

也可使用底层工具显式指定路径：

```zsh
Emulator -start 'Mate 70 Pro+' \
  -instancePath '/Users/pano/.Huawei/Emulator/deployed' \
  -imageRoot '/Users/pano/Library/Huawei/Sdk'
```

`hdc list targets` 为空或连接失败时，先执行 `hdc kill -r`，再检查模拟器是否真正启动；不要通过 HDC 读取应用私有目录或校园业务数据。

## 本次诊断结果

- `devecocli --version`：`1.3.0-stable`。
- `devecocli device list`：当前无 active device。
- `devecocli emulator list`：两个实例均 stopped。
- `devecocli emulator start 'Mate 70 Pro+'`：失败，提示 system image file cannot be found。
- DevEco `Emulator -list -details`：能够读到实例、镜像根目录和镜像版本；镜像文件实际存在。
- 显式指定实例/镜像路径并追加 `-noWindow`：仍因当前会话无可用屏幕/图形服务退出（exit 134）。
- `Emulator -imageList`：当前网络/DNS 无法访问官方镜像服务。
- 本项目 debug、release、ohosTest 构建仍通过；签名继续按计划暂缓。
