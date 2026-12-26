# FlClash Mod 分阶段实施与验收看板（ROADMAP）

- **代码仓库**：当前工作区根目录（分支 `mod-main`，基于 `concord-net/FlClash v0.9.5` commit `deba70d`）
- **开发模式**：单对话总控 + 干净阶段执行对话 + 总控独立二次复测 + Git 原子锚点

---

## 阶段进度总览

| 阶段 | 目标与交付范围 | 状态 | Git 锚点 | 执行对话 |
| :--- | :--- | :--- | :--- | :--- |
| **阶段 0** | 拉取 `v0.9.5` + 子模块、安装 Rust 工具链、冻结三文规范与基准锚点 | **已完成** | `65e027a` | 总控对话 |
| **阶段 1** | 双端改名改包共存（`FlClash Mod` / `com.flclash.mod` / `FlClashModHelperService` / 独立目录与 IPC）+ Windows/Android 双端首编跑通 | **已验收（`FlClashMod.exe` 待开开发者模式补编）** | `37e2d44` | `d2707828` |
| **阶段 2** | 6 大痛点定点手术（`v0.9.6` Windows 网络去噪、封死后台偷跑与自动更新、双端 `172.19.0.1/30` TUN 隔离、双卡片与断连强化、代理自动定位、新建连接真实质量测速）+ 对抗单测 + 独立红队审查 + 双端 Release 重编 | **已验收** | `f9e76ca` | `ba727732` |
| **阶段 3** | 总控独立二次全量复测 + 黑鲨真机（`7eb7fe1e`）双开共存、防泄露与仪表盘微调实测（3A 已验收）+ Windows `FlClashMod.exe` 补编（3B 待开开发者模式） | **3A 已验收 / 3B 待开开发者模式** | *(本提交)* | `cecdb1df` |

---

## 各阶段硬门禁

### 阶段 1 门禁（必须 100% 达标）
- [x] Windows 全套身份隔离：`FlClashMod.exe`、`FlClashModCore.exe`、`FlClashModHelperService.exe`、`\\.\pipe\FlClashModCore_`、`%APPDATA%\com.flclashmod\FlClashMod`、`FlClashMod.lock`、独立托盘/代理/单实例类名。
- [x] Android 全套身份隔离：`applicationId = "com.flclash.mod"`（Release 无 keystore 亦固定为 `com.flclash.mod`）、通知与 VPN 名称 `FlClash Mod`、`MethodChannel`/Broadcast/Permission 100% 对齐无断链。
- [x] `go vet`（含 Android tags）+ `cargo fmt --check` + `cargo test`（`rust_api` 118/118 & `helper` 40/40 + `windows-service` 43/43）+ `flutter analyze --no-fatal-infos` + `setup_hooks` 46/46 + Android JVM 单测全绿。
- [x] 成功产出 Android arm64 Release APK（`com.flclash.mod`、`60.4 MB`）与 Windows `FlClashModCore.exe` / `FlClashModHelperService.exe`（`FlClashMod.exe` 暂受本机未开启 Windows 开发者模式 symlink 拦截，待开开关补编）；宿主机原版 FlClash 零干扰。

### 阶段 2 门禁（必须 100% 达标）
- [x] 手术 1：`v0.9.6` `facts.rs + windows.rs + mod.rs` 网络去噪移植完成，`cargo test` 131/131（含 13 条假事件静默与真切网触发正反单测）全绿。
- [x] 手术 2：`autoCheckUpdate` 与 `Profile.autoUpdate` 默认 `false`；彻底禁止自动访问官方仓库查更新；未运行核心时禁止自动 `DIRECT` 探测出口 IP 与服务状态；后台/最小化 0 自动轮询探测。
- [x] 手术 3：Android `VpnService.kt` 使用 `172.19.0.1/30` + `172.19.0.2`（含 `ensuringTunSubnet` 防 `172.16.0.0/12` 私网绕过误排）；桌面 Go `core/config.go` 覆写 `Inet4Address` 为 `172.19.0.1/30` 并动态避让 `FakeIPRange`（`core/Clash.Meta` 子模块保持干净）；保留 `mixed` 栈。
- [x] 手术 4：切有效节点/出站模式自动刷新双卡片；运行期节点断连清晰红标提示；代理页进入/切组自动平滑滚动到当前选中节点；原生 JS 覆写脚本 URL 导入与手动同步完好。
- [x] 手术 5：Go + Dart 协议契约新增 `proxy.qualityTest` 新建连接真实质量测速（3 次无复用 HTTPS 204 测首包/平均延迟/成功率），`protocol_contract_test.dart` 与 Go/Dart 单测全绿。
- [x] 独立零历史包袱红队子智能体复核并修毕全部高/中危问题（1 高危 + 5 中危 + 低危），全量独立复测 + Windows Core/Helper 与 Android `com.flclash.mod` arm64 Release APK（`60.9 MB`）重编通过。

### 阶段 3 门禁（总控终验）
- [x] 总控独立复跑构建/静态检查/单测 + 0 真实订阅泄露扫描 + 宿主机原版 FlClash 完好核验。
- [x] 黑鲨真机与原版 FlClash 共存安装（先 `am force-stop com.flclash.mod`）、导入外挂防泄露脚本、切点自动刷新、双卡片联动（含未运行自动检测本地 IP + 主控卡标题行选中节点胶囊）、代理定位、新建连接测速、TUN `172.19.0.1` 与零泄露核验通过（全程严禁打开手机 Claude/Gemini App）。
- [ ] Windows 开发者模式开启后补编 `FlClashMod.exe` Release 并完成安全模式核验。
