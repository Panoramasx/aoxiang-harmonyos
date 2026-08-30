# 校方接口适配说明

接口语义以上游 `docs/API.md` 为基准。原始响应只在 `CampusParsers` 中转换为领域类型，UI、RDB 和卡片
不得直接依赖校方字段名。

1. 前台由白名单 ArkWeb 在校方同源页面执行 `rawfile/campus_collect.js`。
2. 脚本只返回原始 JSON/HTML；字段校验、去重、计算和事务写入均在 ArkTS 完成。
3. 后台优先用 Network Kit 携带受控 Cookie 请求；风控要求网页环境时转为前台补偿。
4. HTTP 401、412 或安全验证会终止自动重试并要求重新认证。

适配入口：`CampusParsers.parseGrades`、`parseSchedule`、`parseElectricity` 与 `campus_collect.js`。
校方包装层变化时，应先添加完全脱敏的固件和 Hypium 用例；禁止提交真实响应。
