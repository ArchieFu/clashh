# ClashH

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)

> HarmonyOS 原生的 Clash / mihomo 图形客户端

ClashH 使用 ArkTS / ArkUI 构建界面，mihomo 内核以 `libflclash.so` 同进程运行，通过系统 VPN（`VpnExtensionAbility`）接管设备流量。

本项目只发布源码，不提供代理服务、订阅或预编译安装包。使用需自备 Clash / mihomo 配置或订阅，并自行编译、签名和安装。请遵守所在地区的法律法规。

## 界面预览

以下为开发/调试构建的已脱敏截图，仅用于展示界面布局，**不代表真机连通性、VPN 行为或性能结论**。

<p align="center">
  <img src="docs/screenshots/01-home.png" width="45%" alt="首页：连接、流量和代理操作">
  <img src="docs/screenshots/03-config.png" width="45%" alt="配置：链接、文件和扫码导入">
</p>
<p align="center">
  <img src="docs/screenshots/04-tools.png" width="45%" alt="工具：诊断和设置">
  <img src="docs/screenshots/05-config-detail.png" width="45%" alt="配置详情：编辑配置并保存">
</p>

<details>
<summary>冷启动画面</summary>

<img src="docs/screenshots/06-startup.png" width="45%" alt="ClashH 冷启动：蓝猫标志">
</details>

## 功能

- **配置导入**：订阅链接、Clash / mihomo YAML 文件与二维码导入，多份配置切换。
- **分流与节点**：规则 / 全局 / 直连三种模式，代理组与节点选择、延迟测试。
- **流量统计**：实时上下行速率、本次连接流量，以及按配置统计的本机月度累计。
- **诊断工具**：连接详情、请求记录、内核日志与 Geo 资源状态。
- **原生界面**：ArkUI 原生导航、深色模式与平板断点适配；支持的设备上使用系统沉浸材质，不支持时自动回退。
- **桌面卡片**：通过系统卡片入口添加，显示连接状态与当前节点。

## 兼容性

- HarmonyOS 6.1（API 23）及以上，targetSdk 26.0.0。
- ARM64 HarmonyOS 真机。
- VPN / TUN 需要真机调试签名与系统授权；模拟器不能验证 VPN 行为。

## 从源码运行

需要 DevEco Studio（API 26 / 26.0.0 SDK 与 NDK）、go-ohos 工具链和一台 ARM64 HarmonyOS 设备。

1. 克隆仓库并初始化锁定版本的内核源码（需要访问 GitHub）：

   ```bash
   git clone https://github.com/LanceC417/clashh.git
   cd clashh/proxy_core/src/flclash
   ./init_core.sh
   ```

2. 构建内核，输出 `proxy_core/libs/arm64-v8a/libflclash.so`：

   ```bash
   export OHOS_NATIVE_HOME=/path/to/DevEco-Studio/sdk/default/openharmony/native
   export GO_OHOS=/path/to/go-ohos
   ./build.sh arm64
   ```

3. 在 DevEco Studio 打开项目根目录，将 `build-profile.example.json5` 复制为 `build-profile.json5`，配置本机签名并同步依赖。仓库不包含任何签名材料，不要提交真实签名配置。
4. 连接测试设备，选择 `entry` 并点击 **Run**；在「配置」导入并启用配置，回到「首页」点击连接并完成系统 VPN 授权。

完整环境要求、产物校验、签名与排错见[构建指南](docs/build.md)。

## 技术架构

```mermaid
flowchart LR
  subgraph ENTRY["entry（UI 模块，HAP）"]
    A["ArkTS / ArkUI 页面"]
    V["ClashVpnAbility（VpnExtensionAbility）"]
  end
  subgraph CORE["proxy_core（HAR）"]
    B["ClashClient"]
    S["SocketProxyService"]
    W["ClashVpnService（VPN 抽象）"]
  end
  K["libflclash.so（mihomo 内核）"]
  SYS["系统 VPN"]

  A --> B
  B -->|"LocalSocket + RPC"| S
  V -.->|"实现"| W
  V -->|"NAPI：init / startTun"| K
  SYS -->|"TUN fd"| V
```

- UI 与 VPN 服务通过 LocalSocket + RPC（NDJSON 分帧）通信。
- `ClashVpnAbility` 位于 `entry` 模块，是唯一通过 NAPI 调用 `libflclash.so` 的模块；系统 VPN 创建的 TUN fd 由它交给内核。

架构与接口细节见[架构概览](docs/architecture/overview.md)与 [docs/api/](docs/api/)。

## 目录结构

```text
ClashH/
├── AppScope/       # 应用级配置（图标 / 名称）
├── entry/          # UI 主模块（HAP）
├── proxy_core/     # 原生核心模块（HAR）与 Go 内核封装
├── kernel/         # 内核版本锁定、补丁与源码包说明
├── docs/           # 指南 / 架构 / API / 构建 / 发布说明
├── scripts/        # 内核源码打包与只读检查脚本
├── tools/          # 前端脚本回归测试
└── config/         # 示例配置
```

## 文档

- [功能与操作指南](docs/guide/user-guide.md)
- [构建与签名](docs/build.md)
- [架构概览](docs/architecture/overview.md) · [API 与协议](docs/api/)
- [验收范围与已知边界](docs/guide/verification-status.md)
- [更新说明](docs/release-notes/) · [发布标签说明](docs/notes/release-tags.md)
- [内核版本与补丁](kernel/README.md)
- [许可证与第三方组件](NOTICE.md)

## 项目状态

- main 源码：versionName `0.2.0`，versionCode `1000009`，没有对应的发布标签。
- `v0.2.0` 标签指向较早的构建 `1000004`；历史标签保持不动。
- 内核：mihomo `Alpha` @ `f295ba6` + `kernel/patches`，由公开源码构建。
- 历史测试包的内核来源与构建证据见[内核来源说明](docs/notes/kernel-provenance.md)；验收范围见[验证状态](docs/guide/verification-status.md)。

## 参与贡献

欢迎通过 Issue 反馈问题或提交 Pull Request。提交前请运行只读检查：

```bash
./scripts/check-no-secrets.sh
```

该脚本只按路径与模式检查，不读取、不输出任何凭据值。

## 许可证

ClashH 以 **GNU General Public License v3.0**（SPDX：`GPL-3.0-only`）开源，Copyright (C) 2026 ClashH contributors。完整协议见 [LICENSE](LICENSE)，版权、第三方组件与修改说明见 [NOTICE.md](NOTICE.md)。

本软件不提供任何担保，作者不对使用本项目产生的后果承担责任。
