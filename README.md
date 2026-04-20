<div align="center">
  <h1>ClassWeave Client</h1>
  <p><strong>课堂多端协同系统的学生侧客户端（Flutter / iOS &amp; Android）</strong></p>
  <p>
    <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-Apache%202.0-blue.svg"></a>
    <img alt="Platform" src="https://img.shields.io/badge/platform-iOS%20%7C%20Android-blue.svg">
    <img alt="Framework" src="https://img.shields.io/badge/framework-Flutter%203.19%2B-02569B.svg">
  </p>
  <p>
    官方网站：<a href="https://classweave.mem.report/">classweave.mem.report</a>　·　仓库地址：<a href="https://github.com/ClassWeave/classweave-client">github.com/ClassWeave/classweave-client</a>
  </p>
  <p>
    <a href="https://apps.apple.com/cn/app/classweave/id6761185109"><img alt="Download on the App Store" src="https://img.shields.io/badge/Download-App%20Store-0D96F6.svg?logo=apple&logoColor=white"></a>
    <img alt="Android: build from source" src="https://img.shields.io/badge/Android-build%20from%20source-3DDC84.svg?logo=android&logoColor=white">
  </p>
</div>

`ClassWeave Client` 是 ClassWeave 课堂协同系统中的 **学生终端 App**，
基于 **Flutter** 构建，同时面向 **iOS（MultipeerConnectivity）** 和
**Android（Nearby Connections / Bluetooth RFCOMM）**。

它会：

- 通过 **MPC / Nearby / RFCOMM** 自动发现并连接教师端（Host）或中继桥接（Bridge）；
- 接收并渲染 **PPT 课件**（PDF 化展示，本地缓存与 OSS 拉取）；
- 接收并渲染 **教师端全屏白板**（Host 的 `wb.delta` / `wb.full` 实时回放：画笔 / 文本 / 便签 / 形状 / 橡皮），手机端以竖屏适配显示，平板端可与 Host 同比例呈现；
- 收集**本地手写笔迹**并按 `wb.delta` 增量上行汇聚到 Host，由 Host 统一持久化与广播给其他客户端；
- 提供 **弹幕 / 房间状态** 等课堂互动能力；
- 维护一份与 Host 对齐的 **会话状态（Riverpod + Freezed）**。

## 下载体验

可访问 [官方网站](https://classweave.mem.report/) 查看完整介绍：

- **iOS**：[App Store · ClassWeave](https://apps.apple.com/cn/app/classweave/id6761185109)（已签名发布版本，直接安装即可）
- **Android**：未提供预编译 APK，请按下文 [快速开始](#快速开始) 自行 `flutter build apk` 后安装。

> 本仓库为 ClassWeave 学生端的 **源码仓库**；iOS 用户可直接走 App Store，Android 用户/开发者请基于源码构建。

## 特性

- **统一传输抽象**：`TransportInterface` 屏蔽 MPC / Nearby / RFCOMM 差异，业务层只面向 Envelope 编程。
- **完整的 Envelope 协议栈**：`envelope.dart` / `envelope_codec.dart` / `message_factory.dart`，与 Host、Bridge 字段对齐。
- **会话健壮性**：心跳、去重缓存、断线重连、状态 full / delta 自动应用。
- **手机 / 平板双形态**：`phone_shell.dart` 与 `tablet_shell.dart` 提供差异化布局。
- **白板**：双向同步——接收 Host 全屏白板（画笔 / 文本 / 便签 / 形状 / 橡皮）的 `wb.full` 与 `wb.delta` 实时回放；本地手写笔迹按 `wb.delta` 增量上送到 Host 汇聚。
- **弹幕**：消息列表 + 浮层叠加，与会话生命周期对齐。
- **PDF 课件缓存**：`pdf_cache_service.dart` 命中本地缓存优先，失败则按 OSS URL 拉取。

## 系统要求

- **Flutter 3.19+ / Dart 3.11+**（参见 `pubspec.yaml` 中的 `environment.sdk`）
- **iOS 14.0+**：Xcode 15+，CocoaPods，物理设备（MPC 不支持模拟器互联）
- **Android 8.0+（API 26）**：JDK 17、Android SDK 35，建议 Android 12+ 以使用 Nearby Connections 完整能力

## 快速开始

```bash
# 1. 安装依赖
flutter pub get

# 2. 生成代码（freezed / json_serializable / riverpod_generator）
dart run build_runner build --delete-conflicting-outputs

# 3. 运行（自动选择已连接设备）
flutter run

# 4. 构建产物
flutter build apk --release        # Android
flutter build ipa --release        # iOS
```

> **本地配置文件**：`android/local.properties` 已被排除在仓库之外。
> 请复制 `android/local.properties.example` → `android/local.properties` 并填入本机 SDK 路径。

> **iOS 签名**：`ios/Runner.xcodeproj/project.pbxproj` 中的 `DEVELOPMENT_TEAM` 已置空，
> 请在 Xcode → Signing &amp; Capabilities 中绑定你自己的 Apple Developer Team。

## 目录结构

```
lib/
├── main.dart                    入口
├── app/                         App Shell / Router / Theme
├── core/
│   ├── models/                  freezed 数据模型（scene / deck / wb / device …）
│   ├── protocol/                Envelope 协议层
│   └── services/                心跳 / 重连 / 去重 / state.full↔delta 应用 / PDF 缓存
├── transport/                   MPC / Nearby / 接口抽象
├── features/
│   ├── session/                 会话状态 Provider
│   ├── deck/                    课件 / 弹幕
│   ├── whiteboard/              白板工具与 stroke 收集
│   └── scene/                   场景编排
└── ui/
    ├── pairing/                 配对 / 雷达扫描动画
    ├── phone/                   手机端 Shell
    ├── tablet/                  平板端 Shell
    └── shared/                  设计令牌、白板画布、弹幕、消息列表等
```

## 协议概览（摘录）

所有跨端消息使用统一的 JSON **Envelope**：

```json
{
  "v": 1,
  "msgId": "<全局唯一>",
  "ts": 1773982800123,
  "sessionId": "sess_xxx",
  "kind": "cmd | state.full | state.delta | ack | error | event",
  "domain": "system | scene | deck | wb",
  "action": "<具体操作>",
  "sender": { "role": "ios|android", "deviceId": "...", "platform": "..." },
  "origin": { "role": "ios|android", "deviceId": "...", "platform": "..." },
  "target": { "type": "host | device | all_clients | ios_clients | android_clients" },
  "payload": { /* 业务自定义 */ }
}
```

## 安全与脱敏说明

本项目为 **课程实验作品**，开源版本中：

- 不携带任何长效凭据、签名 keystore、个人 IDE 配置；
- 通信通道（MPC / Nearby / RFCOMM）默认按行明文 JSON 传输；
- 默认会在 stdout / 浮层调试栏打印较多调试日志，**正式部署前请关闭或调低日志等级**。

详见 [SECURITY.md](SECURITY.md) 与 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 相关项目

ClassWeave 由多个独立子项目组成，可单独使用，也可组合成完整的课堂协同系统。
所有仓库均托管在 GitHub 组织 [@ClassWeave](https://github.com/ClassWeave)：

- **[classweave-client](https://github.com/ClassWeave/classweave-client)**（本项目）— Flutter 学生客户端
- **[classweave-host](https://github.com/ClassWeave/classweave-host)** — macOS 主控端
- **[classweave-bridge](https://github.com/ClassWeave/classweave-bridge)** — Android 中继桥接（OrangePI）
- **[classweave-prompts](https://github.com/ClassWeave/classweave-prompts)** — Vibe coding 提示词与方法论沉淀

## 许可证

本项目以 **Apache License 2.0** 协议开源，详见 [LICENSE](LICENSE) 与 [NOTICE](NOTICE)。
