# 从 0 到真机安装：自动构建、签名与安装指南（模型执行参考）

> 面向需要在本机完成「克隆源码 → 准备工具链 → 编译内核 → 构建 HAP → 自动签名 → 安装到 HarmonyOS 真机」的模型与自动化脚本。
> 本文记录已实际验证的流程与踩坑点；命令以 macOS + DevEco Studio 26.0.1（SDK 26.0.1 / hvigor 6.26.22）为基准，其他版本按实际路径调整。
> 不要把任何签名材料、口令、华为账号 token、订阅链接写入 Git 或日志。

## 0. 快速决策

1. **优先复用已打开且已登录的 DevEco Studio**：人在场时，用 GUI 的
   **File → Project Structure → Signing Configs → Automatically generate signature** 最省事。
2. **无人值守 / 模型自动执行**：按本文第 1～8 节顺序执行；签名部分需要复用本机已登录的
   DevEco 华为账号会话（macOS 钥匙串 `LoginPlugin`），或提前让用户在 DevEco 登录。
3. **签名是必须的**：HarmonyOS 商用真机会拒绝未签名 HAP（`code:9568320 error: no signature file`）。
   本地自签名 / OpenHarmony 自带测试证书不能直接替代华为自动签名。
4. **最终产物**：`entry/build/default/outputs/default/entry-default-signed.hap`，用 `hdc install -r` 安装。

## 1. 环境探测（先查再做，避免装重复工具）

```bash
# 机器与设备
uname -m
hdc version
hdc list targets -v                 # 看到设备回显且为 Connected 才继续
hdc shell param get const.product.model
hdc shell param get const.ohos.apiversion

# DevEco / SDK / 工具
ls -d /Applications/DevEco-Studio*.app
DEVECO=/Applications/DevEco-Studio.app/Contents
ls "$DEVECO/sdk/default/openharmony/native/llvm/bin/clang" \
   "$DEVECO/sdk/default/openharmony/native/sysroot/usr/lib/aarch64-linux-ohos/libc.so"
"$DEVECO/sdk/default/openharmony/toolchains/hdc" version
"$DEVECO/tools/node/bin/node" --version           # 构建必须用 Node 24（DevEco 自带即可）
"$DEVECO/tools/hvigor/bin/hvigorw" --version      # 期望 6.26.x
"$DEVECO/tools/ohpm/bin/ohpm" --version
"$DEVECO/jbr/Contents/Home/bin/keytool" -help | head -2
```

常见情况：

- `hdc` 已在 PATH（来自 DevEco toolchains）；多设备时需要 `-t <serial>`。
- 系统自带 Go 可能是旧版本（如 `go1.21`），**不能**用来引导 Go 1.24 工具链；不要直接拿它编译。
- `go-ohos` 通常不在 PATH 中，需要按第 2 节准备并显式设置 `GO_OHOS`。
- 仓库根目录必须是 **ASCII 路径**，含中文路径时 hvigor 会报 `00306003 INVALID_PROJECT_PATH`。

## 2. 准备 go-ohos 工具链（若本机没有）

`docs/build.md` 要求 go-ohos（Go 1.24.5，含 `openharmony/arm64` 支持，且以 `GOOS=linux`
交叉编译 `c-shared`）。下面是一种已验证可用的从源码构建方式：

```bash
# 2.1 获取 Go 1.24.5 官方工具链作为 bootstrap（Go 1.24 要求 bootstrap >= Go 1.22.6）
mkdir -p /tmp/ohos-bootstrap && cd /tmp/ohos-bootstrap
curl -fSL -o go1.24.5.darwin-arm64.tar.gz \
  https://dl.google.com/go/go1.24.5.darwin-arm64.tar.gz
tar -xzf go1.24.5.darwin-arm64.tar.gz
./go/bin/go version                            # go1.24.5 darwin/arm64

# 2.2 获取支持 openharmony/arm64 的 Go 1.24.5 fork 并引导构建
# （也可以按 docs/build.md 使用 OpenHarmony SIG 发布说明中的工具链；关键是含 openharmony/arm64）
rm -rf /tmp/ohos-go-src
git clone --depth 1 --branch v1.24.5 https://github.com/star4277/ohos-go.git /tmp/ohos-go-src
cd /tmp/ohos-go-src/src
GOROOT_BOOTSTRAP=/tmp/ohos-bootstrap/go bash ./make.bash

# 2.3 校验
/tmp/ohos-go-src/bin/go version
/tmp/ohos-go-src/bin/go tool dist list | grep openharmony   # 应出现 openharmony/arm64
```

要点：

- `make.bash` 可能没有可执行位，使用 `bash ./make.bash`，并确保当前目录是 `src/`。
- 后续 `GO_OHOS=/tmp/ohos-go-src/bin/go`；`/tmp` 重启可能清理，需要长期复用时把整棵树（不要只拷
  `bin/go`）移到持久目录。
- 工具链版本/构建元数据将进入最终 `libflclash.so` 的 `go version -m`，应显示 `go1.24.5`。

## 3. 初始化并编译 mihomo 内核

```bash
cd <仓库根>/proxy_core/src/flclash

# 3.1 拉取锁定提交 + 应用 kernel/patches 补丁（core/ 已就绪会自动跳过）
./init_core.sh
# 校验
grep -q DefaultRequestNotify core/tunnel/statistic/request_notify.go && echo core-ok

# 3.2 预先下载 Go 模块（重要陷阱，见下）
export GOTOOLCHAIN=local
export GOPROXY=https://goproxy.cn,https://proxy.golang.org,direct
/tmp/ohos-go-src/bin/go mod download

# 3.3 编译 libflclash.so
export OHOS_NATIVE_HOME=/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/native
export GO_OHOS=/tmp/ohos-go-src/bin/go
./build.sh arm64
```

**踩坑：必须先 `go mod download`。** `build.sh` 会用 `go list -m -f '{{.Dir}}'` 找
`gvisor` / `sing-tun` / `mihomo` 源码目录；模块未下载时返回空路径，Python overlay 会报：

```text
ValueError: dependency source not found: pkg/tcpip/link/fdbased/endpoint.go
```

校验产物：

```bash
SO=../../libs/arm64-v8a/libflclash.so
file "$SO"                               # ELF 64-bit LSB shared object, ARM aarch64
/tmp/ohos-go-src/bin/go version -m "$SO" | head -20
# 应看到：go1.24.5、path clashh/core、-buildmode=c-shared、-tags=ohos,with_gvisor、GOOS=linux、GOARCH=arm64
nm -D --defined-only "$SO" | grep InitializeModule
```

## 4. 准备 HAP 工程配置与依赖

仓库只提交模板；以下本地文件均被 `.gitignore` 忽略：

```bash
cd <仓库根>

# 4.1 创建 hvigor 配置（缺失会报 Hvigor config file .../hvigor/hvigor-config.json5 does not exist）
mkdir -p hvigor
cat > hvigor/hvigor-config.json5 <<'EOF'
{
  "modelVersion": "5.1.0",
  "dependencies": {
  }
}
EOF

# 4.2 复制本地构建模板（签名配置稍后写入）
cp build-profile.example.json5 build-profile.json5

# 4.3 安装 ArkTS 依赖（使用 DevEco 自带 Node 24 / ohpm）
export PATH="/Applications/DevEco-Studio.app/Contents/tools/node/bin:/Applications/DevEco-Studio.app/Contents/tools/ohpm/bin:$PATH"
ohpm install --all
```

`hvigor-config.json5` 的 `modelVersion` 应与根 `oh-package.json5` 一致（当前为 `5.1.0`）；
如 hvigor 提示 API 26 要求升级 modelVersion，再按错误提示同步调整。
`core/`、`proxy_core/libs/`、`hvigor/`、`build-profile.json5` 已配置忽略，不要提交。

## 5. 先构建一次（未签名）确认工程可编译

```bash
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export PATH="/Applications/DevEco-Studio.app/Contents/tools/node/bin:/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin:$PATH"
hvigorw --no-daemon --mode module -p product=default -p buildMode=release assembleHap
```

- 成功时生成 `entry/build/default/outputs/default/entry-default-unsigned.hap`，日志有
  `WARN: No signingConfig found for product default`；这是正常现象，说明工程编译/打包已通过。
- 未签名包直接 `hdc install` 会失败：`code:9568320 error: no signature file`。
- `-p buildMode=release` 编译出的 `module.json` 中 `debug` 为 `false`（Release 构建模式）。
- 如果此前已配置签名，重建会直接生成 `entry-default-signed.hap`。

## 6. 签名：DevEco 自动签名（HarmonyOS 真机必需）

### 6.1 方案 A：有 DevEco GUI 时（推荐）

1. 用 DevEco Studio 打开仓库根目录；
2. 确认已登录华为账号；
3. **File → Project Structure → Signing Configs**，勾选 **Automatically generate signature**；
4. DevEco 会把 `signingConfigs` 和产品 `signingConfig` 写入本机 `build-profile.json5`；
5. 回到第 7 节构建/安装。

### 6.2 方案 B：无 GUI/模型自动执行（复现 DevEco 自动签名流程）

原理：DevEco 登录会话保存在 macOS 钥匙串（service `LoginPlugin`，其中为 JWT），用其换取
短期 `accessToken`，调用华为云端签名接口生成调试证书与仅绑定当前账号设备的 **debug Profile**。
**全程只在本机内存/临时文件处理 token，不打印、不提交、结束后删除临时文件。**

前提：

- DevEco Studio 已登录且最近成功自动登录（日志：`~/Library/Logs/Huawei/DevEcoStudio<版本>/idea.log`
  中的 `Auto Login] Login successful`）；
- 本机 `~/.ohos/config/material/` 已存在（首次自动签名时 DevEco 会生成签名材料加密密钥；本机曾自动
  签名过其他项目时已有；**不要删除或覆盖它**）；
- 设备已连接并授权（第 1 节）。

#### 6.2.1 获取会话

```text
GET https://cn.devecostudio.huawei.com/authrouter/auth/api/jwToken/check
Headers: jwtToken: <钥匙串 LoginPlugin 密码>
         refresh: true
         source: ide
         lang: EN_GB
```

- 读取方式（macOS）：`security find-generic-password -s LoginPlugin -w`（仅交给脚本使用，禁止 echo）。
- 响应 `status=true` 时取 `userInfo.userId`、`userInfo.accessToken`、`userInfo.realName`。
- 服务域名可核对 `~/Library/Caches/Huawei/DevEcoStudio<版本>/caches/grs.json`：
  `spaceintroduce=cn.devecostudio.huawei.com`，`agcsign`/`agcups=connect-api.cloud.huawei.com`。
- 若钥匙串无 `LoginPlugin`：说明 DevEco 未登录，请用户先在 DevEco 登录，改走 6.1。

#### 6.2.2 签名文件路径与命名

DevEco 自动签名材料固定放在 `~/.ohos/config/`，前缀为：

```text
~/.ohos/config/default_<项目目录名>_<base64url(sha256(项目绝对路径))>
```

例如项目绝对路径 `/Users/xxx/clashh` → `default_clashh_<hash>`，扩展名为 `.p12`、`.csr`、
`.cer`、`.p7b`。`<hash>` 是 SHA-256 摘要的 URL-safe Base64（保留 `=` 填充）。这个目录也是
hvigor 查找 `material/` 加密密钥的父目录，**务必把 p12 放在 `~/.ohos/config/` 下**。

#### 6.2.3 云端接口顺序（Base：`https://connect-api.cloud.huawei.com`）

公共请求头：`uid: <userId>`、`teamId: <teamId>`、`oauth2Token: <accessToken>`、
`accept-language: zh-CN`、`User-Agent: Chrome/49.0.2623.75`。
**注意不要发送 `Accept: zh-CN`**，服务端会返回 `406 Accept zh-CN is not supported`。

| 步骤 | 方法与路径 | 请求体/参数 | 用途与注意 |
| --- | --- | --- | --- |
| 1 | `GET /api/ups/user-permission-service/v1/user-team-list` | 头 `uid`、`oauth2Token` | 取 `teams`；为空且 `realName=false` 时 `teamId=userId` |
| 2 | `POST /api/cps/harmony-cert-manage/v1/cert/list` | 空表单（`Content-Type: application/x-www-form-urlencoded`） | 查已有证书，找 `certName=auto_debug_<teamId>.cer` |
| 3 | `DELETE /api/cps/harmony-cert-manage/v1/cert/delete` | JSON `{"certIds":["<旧证书 id>"]}`，**必须带 `Content-Type: application/json`** | 如存在同名旧证书先删；缺 Content-Type 会报 `invalid parameters` |
| 4 | 本地 keytool | 见 6.2.4 | 生成 `.p12` 与 `.csr` |
| 5 | `POST /api/cps/harmony-cert-manage/v1/cert/add` | 表单：`csr=<CSR 全文>`、`certName=auto_debug_<teamId>.cer`、`certType=1` | 成功响应 `ret.code=0`，带 `harmonyCert.id`、`certObjectId`；若返回 205389876 表示同名证书仍存在 |
| 6 | `POST /api/amis/app-manage/v1/objects/url/reapply` | 表单：`sourceUrls=<certObjectId>` | 取 `urlsInfo[0].newUrl` 后直接 GET 下载 `.cer`（下载链接无需再带鉴权头） |
| 7 | `GET /api/cps/device-manage/v1/device/list?encodeFlag=0&start=1&pageSize=100` | — | 取已注册设备列表 |
| 8 | `POST /api/cps/device-manage/v1/device/add` | 表单：`deviceName=auto_sign_device_No.<随机><毫秒>`、`udid=<设备 UDID>`、`deviceType=4` | 设备不在列表时才加；`deviceType` 手机/默认=4 |
| 9 | 再次 `GET .../device/list` | — | 收集**所有**云端设备 `id` 作为 `deviceList`（与 DevEco 行为一致） |
| 10 | `POST /api/cps/provision-manage/v1/ide/test/provision/add` | JSON：`{"certList":["<新证书 id>"],"packageName":"com.clashh.app","deviceList":[...],"aclPermissionList":[],"provisionName":"<唯一名称>"}`，`Content-Type: application/json` | 响应含 `provisionFileUrl`（可能还有 `id`）；`aclPermissionList` 仅需受限 ACL 权限，本项目的 INTERNET/GET_NETWORK_INFO/KEEP_BACKGROUND_RUNNING/CAMERA 不在 ACL 清单，传 `[]` |
| 11 | `POST /api/amis/app-manage/v1/objects/url/reapply` | 表单：`sourceUrls=<provisionFileUrl>` | 下载 `.p7b` |
| 12 | 可选 `DELETE /api/cps/provision-manage/v1/provision/delete?id=<id>` | JSON `{}`，`Content-Type: application/json` | 删除临时 provision 记录（响应无 id 时跳过） |

设备 UDID 获取：`hdc -c -t <serial> shell bm get -u`，输出中取 64 位 hex 行。
`hdc shell getprop hw_sc.build.os.devicetype` 可能不可用，失败时按 `phone` 处理（`deviceType=4`）。

下载后的 `.cer` 为 PEM 证书（应包含 `-----BEGIN CERTIFICATE-----`）；`.p7b` 为 DER 二进制，
可用以下命令核对：

```bash
openssl cms -verify -noverify -inform DER -in <前缀>.p7b 2>/dev/null
# 检查 JSON 中：bundle-info.bundle-name = com.clashh.app
#             debug-info.device-ids 包含当前设备 UDID
#             type = debug；validity 通常约 14 天
```

> 注意：自动签名会删除并重发云端的 `auto_debug_<teamId>.cer`（DevEco 同样如此），账号下
> 其他项目的自动签名材料下次使用时可能需要重新生成；测试 provision 记录为临时记录。

#### 6.2.4 生成本地密钥库与 CSR（与 DevEco 一致的 keytool 参数）

使用 DevEco 自带 `keytool`（`/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home/bin/keytool`，JDK 17+），随机生成一次 24 位口令（仅存临时文件 0600，完成后删除）：

```text
keytool -genkeypair -alias debugKey -keyalg EC -sigalg SHA256withECDSA \
  -groupname secp256r1 -dname "CN=DebugKey,OU=,O=,L=,ST=,C=" \
  -keypass <随机口令> -validity 9125 \
  -keystore <前缀>.p12 -storepass <随机口令> -storetype pkcs12

keytool -certreq -alias debugKey -sigalg SHA256withECDSA \
  -keypass <随机口令> -keystore <前缀>.p12 -storepass <随机口令> \
  -storetype pkcs12 -file <前缀>.csr
```

`.csr` 全文（保留换行）作为第 5 步 `csr` 字段提交。

#### 6.2.5 写入 `build-profile.json5`

`hvigor` 解密签名口令的细节（源码：
`/Applications/DevEco-Studio.app/Contents/tools/hvigor/hvigor-ohos-plugin/src/utils/decipher-util.js`）：

- 密钥材料在 `<p12 所在目录>/material/`：`fd/` 下 3 个子目录各 1 个文件、`ac/` 1 个文件（salt）、
  `ce/` 1 个文件（加密的 work key）；跳过 `.DS_Store`。
- rootKey = `PBKDF2-HMAC-SHA256(password = xor(fd0..2, 固定 16 字节 component) 的 Buffer.toString(),
  salt = ac 字节, iterations = 10000, keylen = 16)`；固定 component 为
  `Int8Array([49,243,9,115,214,175,91,184,211,190,177,88,101,131,192,119])`。
- workKey = AES-128-GCM 解密 `ce` 字节（格式：`[4 字节大端 = 密文+tag 长度][12 字节 IV][密文][16 字节 tag]`）。
- 口令加密 = 用 workKey 做 AES-128-GCM，输出按 `[4 字节大端长度][12 字节 IV][密文][16 字节 tag]`
  转成 **hex** 字符串，即为 `storePassword` / `keyPassword` 的值。hvigor 会校验 hex 长度 >= 32。
  直接写明文口令会无法解密；可复刻上述算法并先用临时 `hvigorw` 构建验证。
- **不要修改、删除或重建 `~/.ohos/config/material/`**（会影响本机其他已签名项目）。

本机 `build-profile.json5` 结构（文件被 git 忽略，口令写加密值）：

```json5
{
  "app": {
    "signingConfigs": [
      {
        "name": "default",
        "type": "HarmonyOS",
        "material": {
          "certpath": "/Users/<user>/.ohos/config/default_clashh_<hash>.cer",
          "keyAlias": "debugKey",
          "keyPassword": "<加密后的 hex，与 storePassword 相同>",
          "profile": "/Users/<user>/.ohos/config/default_clashh_<hash>.p7b",
          "signAlg": "SHA256withECDSA",
          "storeFile": "/Users/<user>/.ohos/config/default_clashh_<hash>.p12",
          "storePassword": "<加密后的 hex>"
        }
      }
    ],
    "products": [
      {
        "name": "default",
        "signingConfig": "default",
        "compatibleSdkVersion": "6.1.0(23)",
        "targetSdkVersion": "26.0.0",
        "runtimeOS": "HarmonyOS",
        "buildOption": {
          "strictMode": {
            "caseSensitiveCheck": true,
            "useNormalizedOHMUrl": true
          }
        }
      }
    ],
    "buildModeSet": [{ "name": "debug" }, { "name": "release" }]
  },
  "modules": [
    { "name": "entry", "srcPath": "./entry", "targets": [{ "name": "default", "applyToProducts": ["default"] }] },
    { "name": "proxy_core", "srcPath": "./proxy_core" }
  ]
}
```

安全要求：

- 口令明文、JWT、accessToken 只留在内存或 0600 临时文件，结束后删除；日志不打印。
- `*.p12` / `*.p7b` / `*.cer` / `build-profile.json5` 均不得提交到 Git；提交前跑
  `bash scripts/check-no-secrets.sh`。
- 自动签名生成的是 **debug 类型 Profile**（`appProvisionType: debug`，通常 14 天有效，详见 6.3）。
  即使 `buildMode=release`，这也只是本地自签名侧载；到期后应用将无法正常启动，需要重新签名并
  覆盖安装/重装。商店发布签名需另外申请华为正式发布证书与 Profile。

### 6.3 签名有效期与续期（重要：必须告知使用者）

**自动签名安装到真机的 App 不是永久有效的。** 系统同时校验开发者证书与 Provision Profile，
`buildMode=release` 只影响应用编译模式，不会延长签名有效期。

- 自动签名签发的是 debug 类型开发者证书与 Profile，二者通常具有相同的短期有效期：
  - 当前华为账号 **未完成开发者实名认证**（`realName=false`）时，有效期约 **14 天**；
  - 完成开发者实名认证后，华为通常会把调试 Profile 有效期延长到约 **180 天**（以实际签发结果为准）；
  - 需要长期发布/分发时应申请华为正式发布证书与 Profile，而不是依赖自动签名。
- 过期后的表现：系统按证书/Provision 有效期校验，应用将无法正常启动或被允许运行（应用自身
  没有额外计时逻辑）。需要重新执行第 6 节自动签名、第 7 节重建并安装新的
  `entry-default-signed.hap`。
- 续期前务必先提醒用户在应用内**导出配置备份**：重新自动签名会生成新的调试证书；如果新证书
  指纹变化导致 `hdc install -r` 覆盖安装报签名不一致，将需要卸载旧包后重装，卸载会清空应用
  内配置数据（系统 VPN 授权也可能需要重新授予）。可先尝试 `hdc install -r`，失败再按
  「备份 → 卸载 → 安装 → 恢复备份」处理。
- 自动签名的云端行为（见 6.2.3）：会先删除同账号下已有 `auto_debug_<teamId>.cer` 再重发新证书；
  每次续期都会注册/刷新当前设备 UDID 到账号设备列表，生成的 Profile 包含该账号云端全部设备 ID。

签发后建议立刻检查并记录有效期：

```bash
PREFIX=$(ls ~/.ohos/config/default_clashh_*.p7b | head -1 | sed 's/\.p7b$//')
openssl cms -verify -noverify -inform DER -in "${PREFIX}.p7b" 2>/dev/null
# 关注 JSON 中：type=debug、validity.not-before/not-after、bundle-info.bundle-name、
# debug-info.device-ids 是否包含当前设备 UDID

# 开发者叶证书有效期（.cer 内含证书链，第一张是华为根证书，不要误用它的到期时间）
python3 - "${PREFIX}.cer" <<'PY'
import re, sys, subprocess
certs = re.findall(r'-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----', open(sys.argv[1]).read(), re.S)
print(subprocess.run(['openssl', 'x509', '-noout', '-subject', '-dates'], input=certs[-1], text=True, capture_output=True).stdout.strip())
PY
```

> 注意：证书链中的根证书/中间 CA 有效期很长（可能到 2030/2049 年），不代表应用有效期；
> 应以 **Provision Profile 的 `validity` 和最后一张开发者叶证书**为准。

## 7. 构建签名 HAP 并安装到真机

```bash
cd <仓库根>
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export PATH="/Applications/DevEco-Studio.app/Contents/tools/node/bin:/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin:$PATH"

# 重建（有签名配置时应输出 entry-default-signed.hap）
hvigorw --no-daemon --mode module -p product=default -p buildMode=release assembleHap
ls -l entry/build/default/outputs/default/entry-default-signed.hap

# 校验包内内核与构建模式
unzip -l entry/build/default/outputs/default/entry-default-signed.hap | grep libflclash.so
unzip -p entry/build/default/outputs/default/entry-default-signed.hap \
  libs/arm64-v8a/libflclash.so > /tmp/hap-libflclash.so
/tmp/ohos-go-src/bin/go version -m /tmp/hap-libflclash.so | grep -E "go1\.|path|buildmode|tags"
unzip -p entry/build/default/outputs/default/entry-default-signed.hap module.json | python3 -c \
  'import sys,json; a=json.load(sys.stdin).get("app",{}); print(a.get("bundleName"),a.get("versionName"),a.get("versionCode"),"debug=",a.get("debug"))'
# 期望：com.clashh.app 0.2.0 1000011 debug= False

# 安装（多设备时加 -t <serial>）
hdc list targets
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
# 期望输出：msg:install bundle successfully.

# 真机校验与启动
hdc shell bm dump -n com.clashh.app | head -30    # 查看 versionName / appProvisionType 等
hdc shell aa start -a EntryAbility -b com.clashh.app
hdc shell "ps -ef | grep clashh"                   # 能看到 com.clashh.app 进程
```

若安装仍报 `no signature file`：检查 hvigor 日志里 `SignHap` 是否成功、`build-profile.json5`
是否包含 `signingConfig`、是否拿到 `entry-default-signed.hap`。
若报设备不在 Profile：确认 Profile 的 `debug-info.device-ids` 包含当前 UDID 且未过期。

## 8. 开发迭代与收尾

源码变更后按需重复：

```bash
# 仅修改 ArkTS/资源：直接重建并覆盖安装
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export PATH="/Applications/DevEco-Studio.app/Contents/tools/node/bin:/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin:$PATH"
hvigorw --no-daemon --mode module -p product=default -p buildMode=release assembleHap
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.clashh.app

# 仅修改 Go 内核：回到 proxy_core/src/flclash 重新 ./build.sh arm64 后再做上面两步
# 回归检查（Node.js 24）
node --test tools/*.test.mjs
bash scripts/check-no-secrets.sh
```

收尾检查：

- `git status --short` 只包含有意修改的源码/文档；忽略目录（`build-profile.json5`、`hvigor/`、
  `proxy_core/libs/`、`proxy_core/src/flclash/core/`、`entry/build/`）不入库。
- 删除临时脚本/临时文本中的明文口令与 token；`~/.ohos/config/` 下的 p12/cer/p7b 保留供续签。
- 不要在日志中输出订阅地址 token、节点密码、JWT、accessToken。

## 9. 常见失败与定位

| 现象 | 原因与处理 |
| --- | --- |
| `go: command ...` 找不到或版本过旧 | 使用第 2 节构建的 `GO_OHOS=/tmp/ohos-go-src/bin/go`，不要用系统旧 Go |
| `dependency source not found: pkg/tcpip/link/fdbased/endpoint.go` | 未执行 `go mod download`，或 `go list -m` 模块缓存为空；先下载模块再 `./build.sh` |
| `init_core.sh` 拉取失败 | 网络访问 GitHub 失败；重试或准备本地 `mihomo/` 后 `./init_core.sh local` |
| `Hvigor config file .../hvigor-config.json5 does not exist` | 手动创建第 4 节 `hvigor/hvigor-config.json5` |
| `00306003 INVALID_PROJECT_PATH` | 工程路径含中文/非 ASCII，移到 ASCII 路径 |
| `WARN: No signingConfig found` 且只生成 unsigned HAP | 未配置签名；完成第 6 节并确保 product 指定 `signingConfig` |
| `hdc install` 报 `9568320 no signature file` | 安装的是 unsigned HAP 或签名失败；检查 `entry-default-signed.hap` 与 hvigor `SignHap` 日志 |
| 云端签名接口返回 `Accept zh-CN is not supported` | 用了 `Accept: zh-CN`；改为 `accept-language: zh-CN` |
| 删除证书/Provision 返回 `invalid parameters` | DELETE 请求缺 `Content-Type: application/json` |
| `add-cert` 返回 `205389876 duplicate certificate name` | 云端仍有 `auto_debug_<teamId>.cer`，先按 6.2.3 第 3 步删除再添加 |
| `hvigor` 报签名口令解密失败 / `INVALID_DATA` | `storePassword`/`keyPassword` 写了明文或未按 `DecipherUtil` 格式加密；`storeFile` 必须位于 `~/.ohos/config/` 下以便找到 `material/` |
| 钥匙串找不到 `LoginPlugin` | DevEco 未登录华为账号；让用户登录 DevEco 或用 GUI 自动签名 |
| 安装成功但启动立即退出/后台被杀 | 属应用问题，不是安装问题；先看 `hdc shell hilog` 与构建日志 |
| 自动签名安装包一段时间后无法打开/覆盖安装 | debug 证书与 Profile 过期（未实名通常约 14 天）；先提醒用户备份配置，再重新执行第 6 节自动签名并重建安装；若新证书导致覆盖安装签名不一致，需卸载旧包后重装并恢复备份。详见 6.3 |

## 10. 模型执行清单（Checklist）

- [ ] `hdc list targets` 有设备；设备已解锁、信任调试
- [ ] DevEco SDK/NDK、Node 24、hvigor、ohpm、keytool 路径确认
- [ ] go-ohos 可执行，`go tool dist list | grep openharmony` 通过
- [ ] `./init_core.sh` 且 `DefaultRequestNotify` 存在
- [ ] `go mod download` 后再 `./build.sh arm64`，产物 `libflclash.so` 校验通过
- [ ] `hvigor/hvigor-config.json5`、`build-profile.json5`、`ohpm install --all` 完成
- [ ] 未签名构建通过（可选，定位编译问题）
- [ ] 自动签名完成：`.p12/.csr/.cer/.p7b` 就绪，`build-profile.json5` 指向 `~/.ohos/config/` 且口令为加密 hex
- [ ] 检查并告知用户签名有效期（未实名通常约 14 天；到期前备份配置并重新签名安装，详见 6.3）
- [ ] Release 构建产出 `entry-default-signed.hap`（`debug=false`），包内 `libflclash.so` 正确
- [ ] `hdc install -r` 成功，`aa start` 成功，进程存在
- [ ] `git status` 干净，无签名材料/口令/token 泄露；`check-no-secrets.sh` 与测试通过
