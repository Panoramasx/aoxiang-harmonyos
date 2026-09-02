# 校方接口适配说明

接口语义以上游 `docs/API.md` 为基准。原始响应只在 `CampusParsers` 中转换为领域类型，UI、RDB 和卡片
不得直接依赖校方字段名。

1. 前台由白名单 ArkWeb 在校方同源页面执行协议 v2。`rawfile/api_collect.js` 优先访问结构化接口，
   `rawfile/page_collect.js` 仅在接口不可用或目标错误可恢复时执行页面/Vue 回退。
2. 每个信封都包含版本、会话 ID、采集模式、稳定阶段和脱敏会话上下文。ArkTS 拒绝旧会话、错误目标、
   未知阶段及不匹配载荷；同时兼容模拟器 ArkWeb 的双重 JSON 编码。
3. 单请求超时 12 秒，成绩接口最多并发四个学期；前台会话每秒轮询，最长 180 秒。导航后分别等待
   2.5 秒和 1.5 秒，旧 generation 的结果直接丢弃。
4. 只有确认离开统一认证并进入受保护的 `/student/` 页面后才写入认证时间与学生会话。内部学生 ID、
   当前学期及成功/失败学期只进入应用私有 Preferences，不进入日志、导出或服务卡片。
5. 成绩按成功学期合并，失败学期保留旧数据；全部失败不落库。GPA 接口为空时转学生画像页面，回退
   超时仍保存成绩并保留旧 GPA。课表使用最后实际排课周次计算结束日期，电费兼容 `map.showData` 与 Vue。
6. 后台由 Network Kit 携带受控 Cookie 请求；HTTP 401、412、登录 HTML、短信验证或风控立即停止重试，
   记录待前台目标并发送通知。电费仍需 ArkWeb 时标记为前台补偿。

适配入口：`CollectorProtocol`、`CampusSyncService`、`CampusParsers.parseGrades`、`parseSchedule`、
`parseElectricity`、`api_collect.js` 与 `page_collect.js`。`campus_collect.js` 是旧版兼容资源，主流程不再加载。
校方包装层变化时，应先添加完全脱敏的夹具和 Hypium 用例；禁止提交真实响应。
