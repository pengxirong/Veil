# AGENTS.md — FlClash Mod 魔改工程防火墙

本项目基于 `concord-net/FlClash v0.9.5`（Go Mihomo 内核 + Flutter + Rust `rust_api`/Helper）进行定点魔改，独立改名改包实现 Windows/Android 双端与原版共存。

## 1. 权威文档与按需读取（严禁全量盲读 `>300` 行大文件）
- 魔改规格：`docs/MOD_SPEC.md`（按章节定位读取）
- 阶段看板：`docs/MOD_ROADMAP.md`（进度、门禁与 Git 锚点）
- 原版架构与命令：`.agents/project.md`、`.agents/commands.md`、`.agents/rules.md`、`.agents/architecture.md`、`.agents/upstream-agents.md`
- 探索中大型文件前必须先用 `tokless skeleton` / `tokless slice` 或 `git grep` 定位行号再按行读取。

## 2. 不可妥协安全与隔离红线
- **宿主隔离**：严禁触碰、停止或覆写宿主机原版 `FlClash.exe` / `FlClashCore.exe` / `FlClashHelperService` / 端口 `7890` / 真实 `HKCU` 注册表 / 宿主 Wintun；本地启动必须用 `--dart-define=SAFE_MODE=true`，仅按记录 PID 清理自启进程，严禁按进程名通杀。
- **零泄密与零本机路径**：严禁将真实订阅 URL/Token、个人用户名或本机绝对路径写入仓库代码、测试、文档或提交历史（统一用 `$HOME` / `$ANDROID_HOME` / 相对路径）。
- **手机真机红线**：严禁打开、启动或点击手机内 Claude / Gemini 应用；每次 `adb install -r` 前必须先 `am force-stop com.flclash.mod` 并确认残留进程与 `tun0` 已清。
- **子模块纯净**：保持 `core/Clash.Meta` 与 `plugins/prism_ui` 子模块干净不修改；桌面 TUN 网段覆写在 `core/` 包装层完成。
- **阶段边界与 Git**：仅完成任务单指定阶段并输出四段式实测证据后即停；严禁跨阶段，严禁自行 `git push`（由总控二次复核并打锚点）。

## 3. 代码风格与强制验证门禁
- 遵守 `lint_options.yaml`、圆角统一使用 `prism_ui` superellipse（受 `test/lint/superellipse_corners_test.dart` 守护）、新增注释密度 `<= 5%`（`comment-density` 门禁）。
- 修改 model / provider / drift 表后必须运行 `dart run build_runner build --delete-conflicting-outputs`，严禁手改 `generated/`；修改 `plugins/rust_api/rust/src/api/` 后需同步绑定。
- 一律使用 `flutter test`（禁用 `dart test`）。
- 交付前必跑（截断冗长日志只留摘要与失败项）：
  - Go：`cd core && gofmt -l ./*.go ./cmd ./mobile ./platform ./timezone ./tun && CGO_ENABLED=0 go test -count=1 . && CGO_ENABLED=0 go vet . ./cmd/...`
  - Rust：`cargo fmt --check` & `cargo test`（`plugins/rust_api/rust` 与 `services/helper` 含 `--features windows-service`）
  - Flutter：`flutter pub get && flutter analyze --no-fatal-infos` + 受影响测试集与 `test/lint/`
  - Android：`./gradlew :common:testDebugUnitTest :service:testDebugUnitTest :app:testDebugUnitTest -Ptarget-platform=android-arm64 -x :app:compileFlutterBuildDebug -x :app:copyFlutterAssetsDebug`
