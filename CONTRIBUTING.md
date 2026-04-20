# 贡献指南 / Contributing — ClassWeave Client

感谢你愿意为 `classweave-client` 提交补丁、Issue 或新特性。

> 本项目源自《移动互联网前沿技术》课程作业，倾向于 **保持代码简洁、契合协议契约**。
> 重大架构变更建议先开 Issue 讨论。

## 1. 开发流程

1. **Fork** 本仓库并基于 `main` 切出特性分支：
   ```bash
   git checkout -b feat/your-feature
   ```
2. 拉起本地开发环境：
   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   flutter analyze
   flutter test
   flutter run
   ```
3. 提交 PR 前请确认：
   - `flutter analyze` 无新增 warning / error；
   - `flutter test` 通过（如改动涉及业务逻辑）；
   - 没有提交任何敏感信息（参见下文「安全检查」）。

## 2. 提交信息约定

建议遵循 [Conventional Commits](https://www.conventionalcommits.org/)：

```
feat(transport): 增加 Nearby 单播下行 ack
fix(whiteboard): 修复 iOS 横屏下 stroke 坐标偏移
docs(readme): 补充 freezed 代码生成命令
refactor(session): 拆分 reconnect_manager 为独立 service
```

## 3. 代码风格

- 强制 `dart format`，遵循根 `analysis_options.yaml`；
- 状态管理统一使用 **Riverpod**（`flutter_riverpod` + `riverpod_generator`），避免直接 `setState`；
- 数据模型使用 **freezed + json_serializable**，序列化字段统一 `camelCase`；
- 异步任务使用 `async / await`，禁止裸 `Future`、未捕获的 `unawaited`；
- 平台通道（MPC / Nearby / RFCOMM）必须经过 `TransportInterface` 抽象；
- 业务层禁止直接持有 `BuildContext`，UI 与状态严格分层。

## 4. 安全检查（提交前必读）

在 `git push` 之前请自查：

- [ ] 没有提交 `android/local.properties`、`*.keystore`、`*.jks`、`*.p12`、`*.mobileprovision`；
- [ ] 没有把 OSS / API Key / Token 硬编码到源码、`pubspec.yaml`、`Info.plist`、`AndroidManifest.xml`；
- [ ] 没有引入 `/Users/<your-name>` 这类绝对路径；
- [ ] 没有把 IDE 个人配置（`.idea/workspace.xml`、`.dart_tool/`、`xcuserdata/`）误加入提交；
- [ ] 没有把 Flutter 自动生成的 `*.g.dart`、`*.freezed.dart` 提交（运行 `build_runner` 重新生成即可）；
- [ ] 没有把内部过程文档、AI 协作日志（`CLAUDE.md`、`.claude/`、`.specstory/`）上传。

最简扫描命令：

```bash
git diff --staged | rg -i 'AKID|LTAI|secret|password|token|/Users/'
```

## 5. 报告漏洞

请勿在公开 Issue 中讨论安全漏洞，参考 [SECURITY.md](SECURITY.md) 中的私下披露流程。

## 6. 许可

提交到本仓库的所有代码均默认以 **Apache License 2.0** 授权，详见 [LICENSE](LICENSE)。

感谢你的贡献！
