# 授权与署名

本项目是 [Lorcas-Zephyr/aoxiang-assistant](https://github.com/Lorcas-Zephyr/aoxiang-assistant) 功能语义在
HarmonyOS 上的原生重写。原项目作者与贡献者保留其原有代码、文档和品牌素材的权利。

HarmonyOS 版本不转换或复制 Android Java 实现；应用层使用 ArkTS、ArkUI 与 HarmonyOS Kit 重新实现。
公开发布前，项目所有者应将上游作者的书面授权和最终署名要求归档，并复核上游仓库当时的许可证。

本仓库自身新增代码以 MIT License 发布。西北工业大学名称、校徽、接口及校方系统不因本许可证获得授权。

## 拾光课程表设计参考

课程表领域模型、任意重叠分栏、自定义时段、ICS 展开导出和卡片快照设计参考了
[XingHeYuZhuan/shiguangschedule](https://github.com/XingHeYuZhuan/shiguangschedule)，固定评估提交为
`b137e35008169dd3d12483bd4798a2a3cb9b61a6`。该项目采用 Apache License 2.0。

本项目没有引入其 Compose Multiplatform、Room、Koin、Ktor 或 Android Widget 代码与运行时；相关能力均以
ArkTS、ArkUI、HarmonyOS RDB、DocumentPicker 和服务卡片重新实现。重点参考文件及本项目落点记录在
[`docs/SHIGUANGSCHEDULE_REUSE_ASSESSMENT.md`](docs/SHIGUANGSCHEDULE_REUSE_ASSESSMENT.md)。
