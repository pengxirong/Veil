<div align="center">

<img src="assets/images/icon.png" alt="Veil" width="88">

# Veil v1.0.0

基于 ClashMeta（mihomo）内核定制的多平台防泄露代理客户端，纯净克制、零后台轮询。

*A clean, privacy-focused multi-platform proxy client based on ClashMeta (mihomo).*

[![License](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square)](LICENSE)

[核心特性](#核心特性--features) · [下载](#下载--download) · [构建方式](#构建方式--build-from-source) · [开源致谢](#开源致谢--acknowledgements)

</div>

---

## 核心特性 / Features

- **纯净克制，零后台轮询**：默认关闭自动检查更新且禁止后台偷跑，仅保留「关于」页手动触发更新检查；无广告、无遥测。
- **防泄露与共存隔离**：面向 Android / Windows 双端定制独立包名与应用标识，支持与原版 FlClash 同机共存，保留规则分流、代理组、延迟测试、系统代理与 TUN 模式。
- **多平台与内核能力**：基于 `mihomo (Clash.Meta)` 内核，支持订阅链接与本地配置导入、覆写脚本、自定义规则/节点/策略组以及连接/请求/DNS/日志实时视图。
- **简洁界面**：延续 Material You 与连续圆角交互体系，适配浅色/深色主题及手机/桌面多尺寸布局。

> 本项目为 [pengxirong](https://github.com/pengxirong) 自用定制分支，版本号自 `v1.0.0` 起算。

## 下载 / Download

请前往 [GitHub Releases（最新版本）](https://github.com/pengxirong/Veil/releases/latest) 获取对应安装包，目前仅维护以下两个发行目标：

| 平台 | 安装包 | 说明 |
| --- | --- | --- |
| Android | `APK ARMv8` (`arm64-v8a`) | `Veil-<version>-android-arm64.apk` |
| Windows | `Setup x64` | `Veil-<version>-windows-amd64-setup.exe`（待实测后上传） |

## 构建方式 / Build from source

需要 Flutter、Go 与 Rust 工具链（Android 需额外配置 `$ANDROID_HOME` 与 NDK）。请确保本地环境已就绪，克隆仓库并拉取子模块：

```bash
git clone --recursive https://github.com/pengxirong/Veil.git
cd Veil
flutter pub get
```

常用验证与构建命令：

```bash
# 静态分析与单元测试（禁用 dart test）
flutter analyze --no-pub --no-fatal-infos
flutter test --no-pub

# 构建 Android arm64 Release APK
flutter build apk --release --target-platform android-arm64 --split-per-abi
```

## 兼容性说明 / Compatibility

为确保既有安装可无缝覆盖升级并与原版共存，Android `applicationId`（`com.flclash.mod`）、内部命名空间（`com.follow.clash`）以及 Windows 服务/命名管道/目录标识（`FlClashModCore.exe`、`FlClashModHelperService`、`com.flclashmod`、`FlClashMod`）均保持不变。

## 开源致谢 / Acknowledgements

- [concord-net/FlClash](https://github.com/concord-net/FlClash)（上游基准 `v0.9.5`）
- [MetaCubeX/mihomo](https://github.com/MetaCubeX/mihomo)（Clash.Meta 代理内核）

## 许可协议 / License

本项目依据 [GPL-3.0](LICENSE) 许可协议开源。上游第三方组件（包括 mihomo 内核）各自遵循其原始许可协议。
