# FlClash Mod 魔改技术规格书（基于 FlClash v0.9.5）

> **目标**：以 `concord-net/FlClash v0.9.5`（Go Mihomo 内核，保留 `mixed` 栈与原生丝滑交互/UI）为底盘，实施精准定点手术：改名改包实现 Windows / Android 双端与原版 FlClash 100% 共存；彻底消灭后台无用轮询与每分钟假网络刷新；隔离 TUN 网段消除 WebRTC 误报；增强双卡片体验、代理自动定位与真实新建连接测速；保留原生 JS 覆写脚本（URL 导入 + 手动同步）管防泄露。

---

## 1. 工程边界与不可妥协红线

1. **宿主机隔离红线**：严禁触碰、停止或覆写宿主机原版 `FlClash.exe`、`FlClashCore.exe`、`FlClashHelperService`、端口 `7890`、真实 `HKCU` 系统代理注册表或宿主 Wintun。所有自动化测试与本地运行必须使用隔离环境或 `SAFE_MODE=true`。
2. **隐私与凭据红线**：严禁将任何真实订阅 URL、Token、节点密码或个人敏感路径写入仓库源码、测试、文档或提交历史。
3. **手机真机红线**：在真机调试时，**严禁打开、启动或点击手机上的 Claude / Gemini 应用**；服务探测仅通过内核内部 HTTP 探针完成。每次 `adb install -r` 前必须先 `am force-stop com.flclash.mod` 并确认旧进程与 `tun0` 已退出。
4. **子模块与原版规范红线**：
   - 保持 `core/Clash.Meta` 与 `plugins/prism_ui` 子模块干净不改（除非规格书显式批准）；桌面端 TUN 网段覆盖在 `core/` 包装层完成，绝不污染上游子模块。
   - 严格遵守仓库原有代码规范：`.agents/rules.md`、`lint_options.yaml`、`superellipse` 圆角、`comment-density <= 5%`、`flutter test`（禁止 `dart test`）、模型/Provider 变更后运行 `build_runner`（禁止手改生成文件）。
   - 严禁私自 `git push`；每个阶段仅做本阶段范围，交付实测证据后立即停手，由总控独立二次复核并打 Git 锚点。

---

## 2. 阶段 1：双端独立改名改包共存与双端首编（地基）

确保魔改版与原版 `FlClash` 在同一台 Windows 电脑和同一部 Android 手机上**同时安装、独立数据、独立服务、零资源冲突**。

### 2.1 统一新身份映射表

| 标识维度 | 原版 FlClash (`v0.9.5`) | 魔改版 (`FlClash Mod`) | 关键源码锚点 |
| :--- | :--- | :--- | :--- |
| 显示名称 (`appName`) | `FlClash` | `FlClash Mod` | `lib/common/constant.dart`、`android/common/src/main/res/values/strings.xml`、`android/app/src/debug/AndroidManifest.xml`、`windows/runner/Runner.rc`、`windows/runner/main.cpp` |
| Windows 主程序名 | `FlClash.exe` | `FlClashMod.exe` | `windows/CMakeLists.txt` (`BINARY_NAME`)、`windows/runner/Runner.rc` |
| Go 内核文件名 | `FlClashCore` / `.exe` | `FlClashModCore` / `.exe` | `build_config.yaml`、`plugins/setup/setup_hooks/lib/src/options.dart`、`lib/common/path.dart`、`windows/CMakeLists.txt` |
| Windows Helper 服务 | `FlClashHelperService` | `FlClashModHelperService` | `build_config.yaml`、`lib/common/constant.dart`、`plugins/setup/setup_hooks/lib/src/options.dart`、`services/helper/src/service/windows.rs`、`services/helper/src/service/peer.rs` (`SYSTEM\CurrentControlSet\Services\FlClashModHelperService\Runtime`)、`services/helper/src/service/hub.rs`、`windows/CMakeLists.txt` |
| Windows IPC Pipe 前缀 | `\\.\pipe\FlClashCore_` | `\\.\pipe\FlClashModCore_` | `lib/common/constant.dart`、`services/helper/src/service/hub.rs`（含单测） |
| Unix Socket 前缀 | `/tmp/FlClashSocket_` | `/tmp/FlClashModSocket_` | `lib/common/constant.dart`、`services/helper/src/service/hub.rs` |
| Windows 数据目录与锁 | `CompanyName=com.follow`, `ProductName=clash`, `FlClash.lock` | `CompanyName=com.flclashmod`, `ProductName=FlClashMod`, `FlClashMod.lock` | `windows/runner/Runner.rc`、`lib/common/path.dart` |
| Windows 托盘/代理/单实例类名 | `FlClashTray`, `FlClashSystemProxySession`, `instance.rs` mutex | `FlClashModTray`, `FlClashModSystemProxySession`, 独立单实例 mutex/message 名称 | `plugins/rust_api/rust/src/tray/windows.rs`、`plugins/rust_api/rust/src/proxy/windows.rs`、`plugins/rust_api/rust/src/window/windows/instance.rs` |
| Android `applicationId` | `com.follow.clash` (无 keystore 时 `.dev`) | `com.flclash.mod`（`debug` 为 `com.flclash.mod.dev`，`release` 无论是否本地签名均固定 `com.flclash.mod`） | `android/app/build.gradle.kts` |
| Android `namespace` & Java 类包 | `com.follow.clash` | **保持 `com.follow.clash` 不变**（防破坏 gobind/JNI/Proguard），但核验全部 Manifest / Broadcast / Permission / Notification Channel / `MethodChannel` 一致性 | `android/app/build.gradle.kts`、`android/common/.../Components.kt`、`android/app/src/main/AndroidManifest.xml`、`android/common/.../GlobalState.kt`、`android/service/.../Notification*.kt` |
| Android 通知与 VPN 标识 | `FlClash` / `FlClash Service` | `FlClash Mod` / `FlClash Mod Service` / `FlClashMod` | `android/common/src/main/res/values/strings.xml`、`android/common/.../GlobalState.kt`、`android/service/.../NotificationParams.kt`、`NotificationModule.kt`、`core/tun/tun.go` (`Device: "FlClashMod"`) |
| Android DeepLink Scheme | `clash` / `clashmeta` / `flclash` | 保留 `clash` / `clashmeta`，并增配 `flclashmod`（可按需保留或替换 `flclash` 防抢原版唤起） | `android/app/src/main/AndroidManifest.xml` |

### 2.2 阶段 1 特别约束
- 同步更新因改名直接受影响的单元测试（如 `services/helper` 单测、`plugins/setup/setup_hooks/test/`、`test/common/path_test.dart`、`test/tool/` 相关断言），确保不留悬空红测。
- 核实 `android/gradle/libs.versions.toml` 的 `compileSdk`/`targetSdk` 与本机已装 Android SDK 平台版本匹配（若本机无 37 而仅有已装最新稳定 API，先评估自动安装还是同步适配，禁止破坏编译）。
- 阶段 1 **不改业务逻辑**，只验证：改名改包 100% 干净隔离 + Go/Rust/Flutter/Android Gradle 单测与静态检查全绿 + 成功编出 `FlClashMod.exe`（Windows Release）与 `app-arm64-v8a-release.apk`（Android Release）。

---

## 3. 阶段 2：6 大痛点定点手术与防泄露增强

在阶段 1 稳定编译基线上，逐项精准手术（每项必须附带可复现单元测试与对抗边界测试）：

### 手术 1：移植 `v0.9.6` Windows 原生网络事件去噪（根治每分钟 `:55` 假刷新）
- **参考源**：本仓库 git 已缓存 `v0.9.6` 标签对象（可执行 `git show v0.9.6:plugins/rust_api/rust/src/network/facts.rs`、`git diff v0.9.5..v0.9.6 -- plugins/rust_api/rust/src/network/`）。
- **改动**：
  - 将 `v0.9.6` 的 `facts.rs` 与 `windows.rs`、`mod.rs` 完整移植到当前分支；
  - 基于活跃连接网卡 + 默认路由 + 有效可路由地址快照比对（`Reading` / `moved()`），过滤掉 Windows 每分钟 DHCP/路由抖动/随机临时 IPv6 续期产生的假通知；
  - 补齐 `cargo test --manifest-path plugins/rust_api/rust/Cargo.toml` 全部单测（包含假通知不触发 `moved()`、真实切换网卡/默认路由必触发 `moved()` 的正反用例）。

### 手术 2：彻底封死后台瞎刷、自动更新与未启动直连偷跑
- **关闭自动更新检查**：
  - `AppSettingProps.autoCheckUpdate` 默认值改为 `false`（重新生成 `config.g.dart` / `config.freezed.dart`）；
  - `lib/bootstrap.dart` 启动流程及设置中彻底禁止向官方仓库 `chen08209/FlClash` 发起静默自动更新请求（杜绝后台联网与官版覆盖弹窗）；
- **关闭订阅默认后台自动刷新**：
  - `Profile.autoUpdate` 默认值改为 `false`（用户仅在需要时手动点击更新订阅或主动开启开关），严禁导入订阅后自动后台定时拉取；
- **未启动核心时禁止自动 `DIRECT` 偷跑探测**：
  - 修复 `lib/providers/outbound_ip.dart`、`lib/providers/service_status.dart` 与 `lib/providers/routed_probe.dart`：当 `!route.proxied`（核心未运行/已停止）时，仪表盘卡片**严禁自动发起 `DIRECT` 直连请求去查本机真实公网 IP 或直连敲 Claude/Gemini 等海外服务**（既防暴露真实国内宽带 IP 访问海外服务，又避免无意义的直连超时红字）；仅保留安静的待机/已停止状态，用户显式点击卡片手动刷新或启动核心后才发起探测；
- **后台/隐藏/最小化严格 0 自动探测**：
  - 核查 `route_state.dart`、`routed_probe.dart`、`core/route.go` 与窗口/生命周期回调：当桌面窗口最小化/隐藏至托盘或 Android App 切后台时，立即释放 `watchRoute(false)`，确保后台静置期间 **0 出口 IP / 0 服务状态 / 0 自动轮询请求**。

### 手术 3：双端 TUN 网段 `172.19.0.1/30` 隔离（根治 WebRTC 误报 `198.18.0.1`）
- **Android 端**：
  - 修改 `android/service/src/main/java/com/follow/clash/service/VpnService.kt`：将 `IPV4_ADDRESS` 由 `198.18.0.1/30` 改为 `172.19.0.1/30`，`DNS` 由 `198.18.0.2` 改为 `172.19.0.2`，与 `fake-ip-range: 198.18.0.1/16` 彻底隔离；同步检查关联测试与路由排除计算逻辑，确保私网放行不会误排除 `172.19.0.1/30` 自身 DNS 劫持。
- **桌面端（Go 包装层，不改 `core/Clash.Meta` 子模块）**：
  - 因 `core/Clash.Meta/config/config.go` 的 `parseTun` 会用 `dns.FakeIPRange/30` 覆写 `Inet4Address`，在 `core/config.go` 解析出 `cfg` 后、正式生效前，若 `cfg.General.Tun.Enable == true`，显式将 `cfg.General.Tun.Inet4Address` 设为 `172.19.0.1/30`（除非与用户显式配置的 Fake-IP 冲突则动态避让），并补 Go 单元测试验证桌面 TUN 网段始终与 `198.18.0.1/16` 隔离，且完整保留 `mixed` 栈配置能力。

### 手术 4：仪表盘双卡片强化、断连感知、代理自动定位与脚本体验
- **双卡片保留与自由管理**：
  - 保留原生高颜值 `CurrentOutboundCard`（出口 IP 质量）与 `ServiceStatusCard`（服务状态，默认可自由增删排序与选择仅检测 Claude / Gemini 等）；
  - 当核心运行中且用户切换有效出站节点或出站模式后，自动清理过期探测并刷新出口 IP 与服务状态（无需手动狂点刷新）；
  - 当核心运行中出现节点不可达/探针超时失败时，在主控卡与服务状态卡给出明确的异常红态提示与一键重试/切节点引导，避免“界面看着连着其实早就断了”；
  - 检查并确保仪表盘编辑模式允许用户自由移除任意非主控卡片，并为出口 IP 卡片提供清晰的“仅手动刷新 / 跟随切节点自动刷新”控制（若默认跟随切节点+真实切网，确保无多余定时刷新）。
- **代理页自动定位当前选中节点**：
  - 增强 `lib/views/proxies/tab.dart` 与 `list.dart`：每次切入代理页或切换顶部策略组 Tab 时，在首帧布局完成后自动触发一次平滑滚动定位到当前选中节点（用户已手动滚动或搜索过滤时不强抢滚动位置）。
- **原生 JS 覆写脚本体验守恒**：
  - 完整保留 FlClash 原生「脚本管理（URL 导入 + 手动同步 + 绑定订阅）」能力，验证导入与执行符合防泄露脚本要求且无后台静默自动轮询。

### 手术 5：新增「新建连接真实延迟/丢包质量测速」选项
- **核心问题**：Mihomo 默认 `URLTest` 单次探测在部分协议/复用链路下无法识破高丢包家宽或首包卡顿节点。
- **实现**：
  - Go 侧 (`core/delay.go` & `core/protocol.go`) 新增独立质量探测方法（如 `proxy.qualityTest`），在独立上下文中对目标节点执行 3 次串行/受控并发的**强制禁用连接复用（`DisableKeepAlives: true`）** 新建连接 HTTPS 204 探测，返回结构化结果：`firstHandshakeMs`（首包握手延迟）、`avgRttMs`（成功平均延迟）、`successCount / totalCount`（3 次成功率）、`failedReason`；
  - Dart 侧 (`lib/core/` + 代理节点长按/更多操作菜单) 挂载「真实质量测速」入口，不改变原生默认闪电点击测速的手感与速度，按需对单个节点或当前选中节点一键深测并直观展示结果；
  - 必须补齐 `test/core/protocol_contract_test.dart` 与 Go/Dart 单元测试确保协议契约 100% 同步。

### 手术 6：Android 切网/重装/重启健壮性核验
- 核查 `android/service` 与 `VpnService.kt` 在核心重启、覆盖安装后首次冷启动及快速启停下的状态收敛，确认无残留旧 TUN fd / 旧监听器冲突，并保证 JVM 单测全绿。

---

## 4. 验收与红队复核标准

1. **Go 侧**：`gofmt` 无输出、`CGO_ENABLED=0 go test -count=1 .`、`go vet`（含 Android tags vet）100% 通过。
2. **Rust 侧**：`plugins/rust_api/rust` 与 `services/helper`（含 `--features windows-service`）的 `cargo fmt --check` 与 `cargo test` 100% 通过。
3. **Flutter & Dart 侧**：`flutter pub get`、`flutter analyze --no-fatal-infos`（0 error / 0 warning）、全量受影响测试（含 `test/lint/`、`test/core/`、`test/providers/`、`test/views/`、`plugins/setup/setup_hooks`）通过。
4. **Android Gradle 侧**：`:common`/`:service`/`:app` JVM 单测通过；成功构建 arm64 Release APK（包名验证为 `com.flclash.mod`）。
5. **Windows Release 侧**：成功构建 `FlClashMod.exe` + `FlClashModCore.exe` + `FlClashModHelperService.exe`，且宿主机原版 `FlClash` 全程零干扰。
6. **真机与独立红队复核**：阶段 2 完成须拉起零历史包袱红队子智能体复查并修毕全部高/中危项；最终由总控在黑鲨真机上完成与原版 FlClash 双开共存、导入外挂防泄露脚本、切点、双卡片联动、离线/重启选点记忆、真实质量测速与零泄露验证。
