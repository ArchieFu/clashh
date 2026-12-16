# 审核修复与后续迭代（2026-12-14）

本文记录一次全量代码审核后**已修复的问题**、**需要真机复验的场景**，以及尚未进入本轮修复的迭代项。它面向后续维护者，不是发布说明；文中结论只覆盖代码与构建层，除特别注明外均未在真机运行 VPN。

相关文档：[验收范围与已知边界](../guide/verification-status.md)、[架构总览](../architecture/overview.md)、[内核来源](kernel-provenance.md)、[签名材料轮换清单](../security/signing-credential-rotation.md)。

## 1. 结论摘要

| 议题 | 审核结论 | 本轮处置 |
| --- | --- | --- |
| 订阅可控制监听面 | 代码层确认：订阅可自带 `allow-lan`、`port`/`mixed-port`、`listeners`、`ss-config`/`vmess-config`/`tuic-server` 等入站字段 | 已在 ArkTS 与 Go 两层无条件清洗，见 §2.4 |
| 断开失败路径 | 确认缺陷：会话意图写盘失败会阻断 `StopClash`；UI 不会误显示“已断开”，但 VPN 可能继续运行 | 已改为 best-effort，并增加强制停止扩展的兜底，见 §2.5 |
| 签名材料历史暴露 | 当前树无密钥库/证书；初始提交曾包含 `build-profile.json5` 的签名配置字段（非空加密口令字段），私钥本体泄露未证实 | 文档已按事实改写，处置步骤见签名轮换清单，见 §2.11 |
| ClashBox 许可 | 上游 LICENSE 为 GPL-3.0，不存在许可证不兼容；历史预编译 core 的对应源码仍未确认 | NOTICE 与内核来源文档已区分“上游许可”与“二进制对应源码”，见 §2.11 |
| 维护性与可观测性（P1） | 大文件越线、`startListener` 恒成功、RPC 帧上限、断开无总超时、CI 覆盖不足 | 已拆分文件、返回结构化监听状态、提高帧上限、加入单步超时与强制停止、扩展 CI，见 §2.12 |

## 2. 本轮已修复

### 2.1 YAML 语义与 mihomo 对齐

`entry/src/main/ets/utils/YamlParser.ts` 改用 `parseAllDocuments(source, { merge: true })`：

- 展开 `<<` merge key，与 mihomo 的 go-yaml 行为一致；
- 多文档取第一份，不再因第二份文档报错或覆盖；
- 空文档、非对象顶层提前报错，错误不再以 `undefined` 传入后续逻辑。

### 2.2 节点/策略组重名

`entry/src/main/ets/service/ShareLinkParser.ets` 的 `NameRegistry`：

- 预占 `DIRECT`、`REJECT`、`REJECT-DROP`、`PASS`、`COMPATIBLE`、`GLOBAL` 与策略组名；
- 生成的 `-01`、`-02` 候选名也登记为已用，避免与后续同名节点再次撞车；重名导致 mihomo 拒绝整份配置的问题由此关闭。

### 2.3 RPC 错误与空成功

`proxy_core/src/main/ets/core/ClashClient.ets` 的响应分发改为：

- `error !== undefined` 才 reject（空字符串错误不再当成功）；
- 没有 `result` 也没有 `error` 的帧按协议错误拒绝，避免原生侧字符串 reject 被静默吞掉；
- 正常空串结果仍可返回。

### 2.4 订阅配置边界

新增 `entry/src/main/ets/utils/ConfigSanitizer.ts`，`ClashVpnAbility.loadProfile` 在解析后调用；Go 侧 `proxy_core/src/flclash/hub.go` 的 `handleUpdateConfig` 再执行一次 `sanitizeRuntimeRawConfig`：

- 清空 `allow-lan`、`bind-address`、`lan-allowed-ips`、`lan-disallowed-ips`、`port`、`socks-port`、`redir-port`、`tproxy-port`、`listeners`、`tunnels`、`ss-config`、`vmess-config`、`tuic-server`、`authentication`、`skip-auth-prefixes`；
- `mixed-port` 只接受本机设置的 1024–65535，否则回落 `7890`；
- TUN 的 `enable`、`stack`、`dns-hijack`、`auto-route`、`auto-detect-interface` 每次都强制下发；
- `dns.listen` 置空。TUN 的 53 端口由内核在进程内劫持（`sing_tun` 的 `NewConnection`/`NewPacket` 直接调用 `resolver.ServeMsg`），不需要额外监听端口；留空同时避免在本机或 Wi-Fi 上多开一个无鉴权解析器；
- `geox-url` 一律覆盖为内置 HTTPS 源，不再接受订阅自带的 http 或自定义地址。

### 2.5 断开与停止

`entry/src/main/ets/service/VpnControlService.ets` 的 `stop()`：

- 会话意图写盘失败只产生 warning，不再阻断 `StopClash`/`disconnect`；
- `client.disconnect()`、`backgroundKeeper.stop()` 的异常分别收集，不互相阻断；
- `StopClash` 失败或系统未确认 teardown 时，调用 `stopVpnExtensionAbility` 强制销毁扩展，然后重新等待网络状态；
- 强制停止后取消预热释放定时器，避免对已销毁的扩展继续计时。

`entry/src/main/ets/pages/ConfigurationPage.ets` 删除当前配置前先停止 VPN，未确认断开则不删除，避免内核继续使用已删除的 YAML。

### 2.6 配置正文原子写入

`entry/src/main/ets/service/ProfileRepository.ets` 新增 `writeProfileContent`：

- 临时文件写入后 `fsync`；
- 覆盖前复制 `.bak`，rename 失败（错误码 `13900015`，文件系统不支持覆盖式 rename）时退回“先 unlink 再 rename”；
- 若退回路径已删除旧文件且最终 rename 仍失败，从本次备份恢复；
- 订阅更新失败时保留旧 YAML，不再留下被 TRUNC 截断的半份配置。

### 2.7 账本与会话写入

`VpnSessionStore.ets` 与 `MonthlyTrafficRecorder.ets`：

- 写入后 `fsync`；
- rename 增加 `13900015` 的 unlink+rename 回退，减少个别文件系统上的持久化失败。

### 2.8 订阅重定向

`ProfileRepository.download` 设置 `maxRedirects: 0`，3xx 直接报错“请填写最终地址”。避免 HTTPS 订阅被重定向到 http 或其他主机而不提示。

### 2.9 YAML 解析错误不再泄露配置内容

`ClashVpnAbility.loadProfile` 的解析 catch 改为固定文案 `YAML 解析失败（配置内容已隐藏）`。原先把解析器原文拼进错误，出错行可能包含节点 `password`/`uuid`/`server`。

### 2.10 RPC 异常类型

`ClashVpnAbility` 的 `handleFrame` catch 使用 `error instanceof Error ? error.message : String(error)`，原生侧抛出的非 Error 值不再变成 `undefined` 文案。

### 2.11 文档校正

- `NOTICE.md`：ClashBox 上游 GPL-3.0 已确认；历史预编译 core 与具体资源文件仍需逐项核对；补充 `meta-rules-dat` 与 MaxMind GeoLite2 的 Geo 数据来源；签名章节按“历史提交存在配置字段、私钥泄露未证实”表述。
- `docs/security/signing-credential-rotation.md`：区分当前树干净与历史 `build-profile.json5` 暴露；补充全历史扫描未内置的现状。
- `docs/notes/kernel-provenance.md`：同步“上游许可已确认、历史 core 对应源码未确认”，不再使用“后端暂不开源”的强表述。
- `docs/architecture/overview.md`：配置加载链路加入 `sanitizeSubscriptionConfig`，补充入站字段清洗与 `dns.listen` 置空的理由。

### 2.12 P1 维护性与可观测性

- **大文件拆分**：`ClashVpnAbility.ets` 的默认配置函数移到 `entry/src/main/ets/utils/ConfigDefaults.ts`（`defaultTunConfig`、`defaultDnsConfig`、`defaultSnifferConfig`、`withDefaults`）；`ShareLinkParser.ets` 的协议模型层移到 `entry/src/main/ets/service/ShareLinkModel.ets`（`ShareLink`、`NameRegistry`、解码/查询串工具）。拆分只移动代码，行为不变；两个入口文件均回到 1000 行以内。
- **`startListener` 结构化状态**：`proxy_core/src/flclash/listeners.go` 的 `handleStartListener()` 改为返回 JSON `{ok, reason, mixedPort}`：配置未加载、监听器关闭失败或 mixed 端口在 2 秒内未监听时返回 `ok:false` 与原因。ArkTS 侧兼容旧预编译内核的 `boolean` 返回值；失败时抛出“内核代理监听器没有启动: 原因”，不再把启动失败当成功。`libflclash/Index.d.ts` 与协议文档同步为 `() => boolean | string`。
- **RPC 帧上限**：`proxy_core/src/main/ets/core/RpcFraming.ets` 的单帧上限由 1 MiB 提到 8 MiB，缓冲区由 2 MiB 提到 16 MiB，覆盖大订阅的 `getProxies`、多连接的 `getConnections` 与接近 1000 条的 `getRequestList`；socket 仍只监听本机。
- **断开 watchdog**：`VpnControlService.stop()` 的每一步（写意图、`StopClash`、断开 RPC、停止后台任务、强制销毁）都有 5 秒超时，超时或异常只记 warning，不阻断后续步骤；内核未确认停止时强制销毁扩展并在结果中返回 `forced:true`，同时取消预热释放定时器，避免继续对已销毁扩展计时。整个 stop 流程有界，不会再无限等待。
- **全历史密钥扫描**：`scripts/check-no-secrets.sh --history` 遍历所有提交检查禁止路径与内容模式，只输出路径与规则编号。当前结果只有初始提交中的 `build-profile.json5`（已记录为已知暴露），未发现 PEM 私钥块或其他口令赋值。
- **CI 覆盖**：`.github/workflows/repo-checks.yml` 增加 `history-secrets`（`fetch-depth: 0` + `--history`）、`node-tests`（Node 20，`node --test tools/*.test.mjs`）与 `go-tests`（Go 1.24，先跑 `init_core.sh`，再 `go test -count=1 . ./tunprobe`）。

## 3. 需要真机复验

以下改动在代码与构建层已验证，但没有在 HarmonyOS 真机上运行 VPN。发布前至少覆盖：

| 场景 | 为什么需要复验 | 判定标准 |
| --- | --- | --- |
| TUN 下 DNS 解析 | `dns.listen` 置空，依赖 `dns-hijack` 的进程内转发 | 直连域名、代理域名、节点域名都能解析；fake-ip 生效；无整页节点超时 |
| 订阅清洗后的监听面 | 清洗了端口与监听器，`mixed-port` 仍供系统代理/调试使用 | 设置页配置的 mixed 端口可用；局域网其他设备无法访问该端口；Wi-Fi 下无 DNS 监听 |
| 删除当前配置 | 先停 VPN 再删文件 | 已连接时删除当前配置：VPN 确认断开后才删除；不残留旧配置运行 |
| 断开失败兜底 | 会话写盘失败、`StopClash` 超时、系统未确认 teardown | 三种情况下 UI 都不显示“已断开”直到系统确认；VPN 扩展最终被销毁 |
| 大配置加载 | 订阅文件上限 10 MiB，YAML 展开后可能更大 | 接近上限的配置能加载或给出明确错误；连接耗时在可接受范围 |
| 大 RPC 响应 | 帧上限已提高，需确认内存与解析耗时 | 大订阅的节点页、连接页、请求记录能完整加载，无截断或协议错误 |
| 监听器启动失败 | `startListener` 现在会上报失败原因 | mixed 端口被占用/绑定失败时，连接流程给出明确错误，不显示“已连接” |
| 订阅更新失败 | 原子写入与备份恢复 | 断网/磁盘满时旧配置仍可启动；不出现半份 YAML |
| 卡片与后台 | stop 路径与预热状态改变 | 卡片断开、后台保活停止、再次连接都正常 |

## 4. 后续迭代

优先级按“影响发布/安全/可维护性”排序。原 P1 项已在本轮全部完成，见 §2.12；下表只保留 P2，排入常规迭代。

| 优先级 | 事项 | 现状与目标 | 相关位置 |
| --- | --- | --- | --- |
| P2 | 配置索引并发 | `ProfileRepository.saveIndex` 调用点较多，缺少进程内串行化；并发导入/删除可能互相覆盖 | `entry/src/main/ets/service/ProfileRepository.ets` |
| P2 | 轮询与耗电 | `ProxyViewModel` 1200ms、`ConnectionsPage` 1000ms、首页与流量服务各自定时器；页面不可见/应用后台时应暂停 | `entry/src/main/ets/viewmodel/`、`pages/ConnectionsPage.ets` |
| P2 | 请求记录 | 仅内存、上限 1000 条，重启即丢；如需审计/导出需评估持久化与分页 | `proxy_core/src/flclash/hub.go` |
| P2 | 运行时文案 i18n | 部分 toast/错误仍为硬编码中文，未走 `zh_CN`/`en_US` 资源 | `pages/`、`service/` |
| P2 | 无障碍 | 图标按钮、状态标签缺少统一的 `accessibilityText`/焦点顺序检查 | `pages/`、`widget/` |
| P2 | CAMERA 权限 | 二维码扫描使用 ScanKit；确认系统扫码是否需要该权限，能由系统组件承担则从清单移除 | `entry/src/main/module.json5` |
| P2 | 版本一致性 | 应用 `0.2.0`/`1000009`，模块 `oh-package.json5` 仍为 `1.0.0`；发布脚本只校验标签 | `AppScope/app.json5`、`*/oh-package.json5` |
| P2 | Geo 数据来源 | `GeoIP.dat`、`GeoSite.dat`、`geoip.metadb`、`ASN.mmdb` 的版本、校验和、许可证未逐项登记 | `entry/src/main/resources/resfile/`、`NOTICE.md` |
| P2 | IPv6 | 当前不在验收范围；确认 TUN IPv6 关闭时的直连行为并写入已知边界 | `proxy_core/src/flclash/state/state.go`、文档 |
| P2 | 卡片模式 | 刷新频率、后台限制与断开状态一致性需单独验收；卡片不参与本轮 stop 改动验证 | `entry/src/main/ets/widget/` |
| P2 | 日志脱敏 | 检查 hilog 全链路不打印订阅 URL、节点凭据与配置正文；解析错误已处理，其余路径待审 | `entry/src/main/ets/`、`proxy_core/src/flclash/` |
| P2 | 连接数/fd 压测 | 大量连接与快速重连下的 NAPI 线程、fd 与内存上限没有基线 | 真机压测脚本 |
| P2 | 文件行数检查 | 把“单文件不超过 1000 行”做成 CI 静态检查，防止再次越线 | `scripts/`、`.github/workflows/repo-checks.yml` |

## 5. 发布前检查清单

1. 完成 §3 的真机复验，并在[验收范围与已知边界](../guide/verification-status.md)记录日期与结论。
2. 运行 `node --test tools/*.test.mjs` 与 Go 主机测试，确认全绿。
3. 运行 HAP 构建与内核构建；确认 HAP 内 `libflclash.so` 的 BuildID 与本次内核产物一致。
4. 确认不发布预编译的 ClashBox core；如发布 HAP，同时上传 `package-kernel-source.sh` 生成的对应源码包。
5. 运行当前树与全历史密钥检查（`bash scripts/check-no-secrets.sh`、`bash scripts/check-no-secrets.sh --history`）；按轮换清单完成历史签名材料处置后再声称“已轮换”。
6. 更新 `NOTICE.md` 中 ClashBox 资源、Geo 数据与传递依赖的署名/许可状态。
7. 核对标签、`versionCode`、`versionName` 与发布说明一致；`release-tag-check` 通过。

## 6. 本轮验证记录

| 检查 | 结果 | 说明 |
| --- | --- | --- |
| Node 工具测试 | 24/24 通过 | `node --test tools/*.test.mjs`；生命周期测试已适配 `stopStep` |
| Go 主机测试 | `clashh/core`、`clashh/core/tunprobe` 通过 | `go test -count=1 . ./tunprobe` |
| HAP 构建 | `assembleHap` 成功 | P1 改动后重新构建；仅有既有 NAPI 模块校验与 ArkTS “可能抛异常”告警；未安装到设备 |
| 内核交叉编译 | 按 `proxy_core/src/flclash/build.sh` 的 GOOS/tags/overlay 编译成功 | 输出到临时目录，未覆盖仓库内 `libflclash.so` |
| 全历史密钥扫描 | 通过 | 仅初始提交的 `build-profile.json5` 已知暴露；未发现私钥块或其他口令赋值 |
| CI 工作流 | YAML 解析通过 | 新增历史扫描、Node 测试、Go 测试三个 job；未在远端实际运行 |
| YAML 语义 | merge key、多文档、坏 YAML 三项手工验证 | 使用仓库锁定的 `yaml@2.8.0` |
| 真机 VPN / DNS / 断开 | 未执行 | 见 §3 |
