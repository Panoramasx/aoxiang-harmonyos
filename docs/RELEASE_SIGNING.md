# 发布签名

仓库不保存签名证书、私钥、密码、设备 UDID 或 `agconnect-services.json`。

1. 在 DevEco Studio 中登录项目所有者的华为开发者账号。
2. 为 `cn.nwpu.aoxiangassistant` 创建或选择正式签名，并将签名配置保存在本机。
3. 如需 AppGallery 更新能力，将项目所有者下载的 `agconnect-services.json` 放到项目根目录；该文件已被忽略。
4. 运行 release 构建并检查输出 HAP 的包名、版本号、权限和签名证书。
5. 发布前执行 `docs/TEST_MATRIX.md` 的真机检查，禁止把包含个人信息的日志或截图提交到仓库。

字段结构可参考 `docs/signing-config.template.json5`。模板中的占位符不得替换为真实值后提交；正式配置应只存在于发布机的工作副本或安全 CI Secret 中。

命令行验证可使用：

```text
devecocli check compat --source-version "HarmonyOS_6.1.0(23)_Release" --target-version "HarmonyOS_26.0.0(26)_Release" --modules entry
devecocli build --product default --modules entry@default --build-mode release
```
