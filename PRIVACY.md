# 隐私说明

翱翔助手 HarmonyOS 版完全在本机运行，不接入开发者服务器、云同步、遥测或崩溃上报。

- 账号凭据使用 HUKS 不可导出 AES-256-GCM 密钥加密，每次加密使用独立随机 IV。
- ArkWeb 仅允许 `uis.nwpu.edu.cn`、`jwxt.nwpu.edu.cn`、`yktapp.nwpu.edu.cn`，拒绝证书异常。
- 业务数据保存在应用私有加密 RDB；导出 JSON 不含成绩、GPA、电费、账号、Cookie 或令牌。
- 安全退出删除 HUKS 密钥、密文、Cookie、业务数据、通知和后台任务。

真实学号、姓名、Cookie、令牌、宿舍房间号和成绩不得写入日志、截图、测试夹具或仓库。
