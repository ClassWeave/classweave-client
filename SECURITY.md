# 安全策略 / Security Policy — ClassWeave Client

## 支持的版本

`classweave-client` 是课程作业级别的开源项目，**当前仅对 `main` 分支提供安全维护**。

| 版本 | 是否接收安全更新 |
| --- | --- |
| `main` | ✅ |
| 其他历史 tag / 分支 | ❌ |

## 报告漏洞

如果你发现了潜在的安全问题（例如：协议层伪造、Envelope 注入、远程任意文件读写、
本地 PDF 缓存越权、Bluetooth / Nearby 未授权连接、敏感日志泄漏等），
**请勿在公开 Issue / PR 中直接披露**。请改为通过以下任一渠道与我们私下沟通：

- 通过 GitHub [Private vulnerability reporting](https://github.com/ClassWeave/classweave-client/security/advisories/new) 提交（推荐）；
- 或通过 [@ClassWeave](https://github.com/ClassWeave) 组织主页公示的项目联系邮箱与我们联系。

报告时请尽量包含：

1. 受影响版本（commit SHA、APK / IPA 版本号、平台与系统版本）；
2. 漏洞描述与潜在影响（机密性 / 完整性 / 可用性）；
3. 复现步骤、最小复现代码或抓包；
4. 你的处置期望（披露时间、是否署名等）。

我们会在 **5 个工作日** 内确认收到，并在评估后给出修复时间表。
对负责任披露我们会在补丁发布时致谢（除非你明确希望匿名）。

## 已知的安全注意事项

由于本项目是课程实验作品，开源版本中默认存在以下安全限制，**部署前请自行评估并加固**：

1. **明文传输**：
   - **MultipeerConnectivity（iOS）** 使用 MPC 默认配置，`encryptionPreference` 取决于实现；
   - **Nearby Connections（Android）** 与 **Bluetooth RFCOMM** 通道按行明文 JSON 传输；
   - 不可信网络 / 物理环境下，请按需叠加 TLS / mTLS 或应用层签名。

2. **课件下载**：
   - `pdf_cache_service.dart` 默认按 Host 提供的 OSS URL 拉取课件；
   - 客户端不会校验 OSS URL 的可信来源（除 sessionId 之外），请确保 Host 已校验过 PDF 大小、MIME 与签名。

3. **白板 / 弹幕内容**：
   - UI 不会对来自远端的弹幕、消息文本做 HTML / 富文本渲染（默认按纯文本处理）；
   - 但若你扩展 UI 支持富文本，请注意 XSS / 注入风险。

4. **本地存储**：
   - `shared_preferences` 与 PDF 缓存均落在 App 沙箱内，未做额外加密；
   - 若将设备转交他人，请先在系统层卸载或清空 App 数据。

5. **运行时权限**：
   - Android 12+ 需要 `BLUETOOTH_*` / `ACCESS_FINE_LOCATION`；
   - iOS 需要 `NSLocalNetworkUsageDescription`；
   - 请确保你的二次开发版本如实声明权限用途，避免商店审核问题。

6. **日志**：
   - 默认会输出 sessionId、deviceId、连接事件等信息到控制台；
   - **正式发布前请关闭或调低日志等级**。

## 安全相关的提交建议

参见 [CONTRIBUTING.md §4 安全检查](CONTRIBUTING.md#4-安全检查提交前必读)。

感谢你帮助 ClassWeave Client 变得更安全！
