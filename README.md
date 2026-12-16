<div align="center">

<img src="docs/icon.svg" width="92" height="92" alt="TailRemote iOS" />

# TailRemote iOS

**TailRemote 官方主机的非官方 iOS 客户端：原生 SwiftUI 设计、扫码 / 设备码配对、局域网自动发现、应用内更新。**

[![Build unsigned IPA](https://github.com/roysion/tailremote-ios/actions/workflows/build.yml/badge.svg)](https://github.com/roysion/tailremote-ios/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/roysion/tailremote-ios?include_prereleases)](https://github.com/roysion/tailremote-ios/releases)
[![iOS](https://img.shields.io/badge/iOS-16.0%2B-black)](https://github.com/roysion/tailremote-ios)
[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue.svg)](LICENSE)

</div>

> **一句话**：电脑上跑 [TailRemote](https://github.com/LewisOrton/tailremote) 主机并开启“局域网 / Direct”模式，iPhone / iPad 用这个 App 扫码或输入访问令牌，就能在同一 Wi-Fi 下直接看到并控制桌面。
>
> 这是**非官方** iOS 前端，与 Lewis Orton / TailRemote 官方无关；上游主机端无需修改。

---

## 1. 它做了什么

| 能力 | 说明 |
| --- | --- |
| 设备码配对 | 输入主机访问令牌（即“设备码 / 硬件码”），App 扫描当前 Wi-Fi 的 /24 网段并自动找到接受该令牌的主机 |
| 扫码配对 | 扫描 TailRemote 主机面板上的分享二维码，自动解析 IP、端口和访问令牌 |
| 分享链接 | 粘贴 `http://IP:7444/?token=...` 或 Tailscale 的 `https://<machine>.ts.net:7443/` 链接 |
| 手动配对 | 填写 IP、端口、访问令牌，适合主机端口被改过或非 /24 网络 |
| 多主机管理 | 保存多台主机，支持重命名、更新设备码、复制地址、删除，最近使用的主机排在最前 |
| 在线状态 | 进入首页自动探测每台主机是否在线，支持手动刷新与下拉刷新 |
| 凭据安全 | 访问令牌保存在本机 Keychain；连接时主机会写入 HttpOnly Cookie（WebKit 持久保存）供查看器使用；不写 UserDefaults，不上传第三方服务器 |
| 远程查看器 | 用 WKWebView 打开主机自带的 Web 查看器；画面/音频走 WebRTC 直连，保留触摸、浮动按键、软键盘等手机端交互 |
| iPad 与键鼠 | 支持 iPad、外接键盘 / 触控板、横竖屏 |
| 应用内更新 | 启动时检查 GitHub Releases，浮窗展示新版本与更新日志，带进度下载 IPA、SHA-256 校验，完成后自动弹出系统分享菜单，交给签名 App 安装 |
| 原生界面 | SwiftUI 设计系统、深色玻璃卡片、品牌启动页；设备码 / 扫码 / 手动三种配对模式各有独立引导 |
| CI 构建 | GitHub Actions 公开仓库免费 macOS runner 自动产出未签名 IPA，打 `v*` Tag 自动发 Release |

### 连接路径

```text
┌──────────────────────── iPhone / iPad ────────────────────────┐
│  TailRemote.app (SwiftUI)                                     │
│    ├─ 配对：扫码 / 设备码自动发现 / 分享链接 / 手动填写        │
│    ├─ Keychain：保存多台主机与访问令牌                         │
│    └─ WKWebView → http://主机IP:7444/?token=...               │
└───────────────────────────────────────────────────────────────┘
              │  局域网 HTTP（信令/页面） + 主机自带 WebRTC
              ▼
┌──────────────────── TailRemote 主机 ──────────────────────────┐
│  macOS / Windows / Omarchy(Linux) 官方主机                     │
│    ├─ 屏幕捕获 + 硬件 HEVC/H.264 编码                          │
│    ├─ Web 查看器（本项目直接加载，不复制其源码）               │
│    └─ Direct 监听：默认 TCP 7444，UDP 媒体直连                 │
└───────────────────────────────────────────────────────────────┘
```

---

## 2. 关于“硬件码 / 设备码配对”

TailRemote 官方主机**没有**“硬件序列号配对”或 6 位设备码协议；它的局域网（Direct）模式提供的是：

- 一个分享链接：`http://<主机IP>:7444/?token=<32位访问令牌>`
- 一个二维码，内容就是上面的链接
- 一串 32 位十六进制访问令牌，在主机面板 / 链接的 `token=` 参数里

本项目不改主机，因此把**这串访问令牌当作“设备码 / 硬件码”**，做成三种配对入口：

1. **输入设备码**：App 在当前 Wi-Fi 的 /24 网段逐个探测 `GET http://<ip>:7444/api/device`，请求头带 `Cookie: tr_direct=<设备码>; tr_auth=<设备码>`（macOS/Windows 认 `tr_direct`，Omarchy/Linux 认 `tr_auth`）；只有真正接受该令牌的 TailRemote 主机才会返回 200，从而完成“码 → 主机”的配对。
2. **扫码 / 分享链接**：从二维码或链接中解析出 IP、端口和 `token`。
3. **手动填写**：主机端口被改过，或者在非 /24 网络里，直接填 IP。

> 如果你期望的是 ToDesk / 向日葵那种“主机显示 6 位设备码 + 临时密码”，那需要同时修改主机端协议；本项目按“复用官方主机”的方案实现，不修改官方二进制。

---

## 3. 安装（自行签名）

本仓库只发布**未签名 IPA**，不包含任何人的 Apple 开发者证书。

1. 打开 [Releases](https://github.com/roysion/tailremote-ios/releases)，下载 `TailRemote-unsigned.ipa` 和 `TailRemote-unsigned.ipa.sha256`。
2. 用你自己习惯的方式签名安装：
   - **免费 Apple ID**：Sideloadly、AltStore / SideStore 等（通常 7 天有效，最多 3 个 App）。
   - **付费开发者 / Ad Hoc**：用自己的 `.p12` + `.mobileprovision` 重签，或在 macOS 上用 Xcode 打开工程并选择 Team。
   - **自建签名脚本**：`zsign -k cert.p12 -p 密码 -m profile.mobileprovision -o TailRemote-signed.ipa TailRemote-unsigned.ipa`（需证书与描述文件里的 Bundle ID 匹配，或在签名时改 Bundle ID）。
3. 安装后首次打开：
   - 允许 **本地网络**（否则无法访问同一 Wi-Fi 的主机）
   - 扫码时允许 **相机**

更详细的签名说明见 [docs/SIGNING.md](docs/SIGNING.md)。

> 如果签名时改了 Bundle ID 或更换了签名 Team，旧的 Keychain 记录会读不到，需要重新配对主机。

---

## 4. 使用步骤

### 4.1 主机端（只需一次）

1. 在电脑上安装并启动官方 TailRemote 主机（macOS 13+ Apple Silicon / Windows 10-11 x64 / Omarchy Arch Linux）。
2. 打开 **局域网 / Direct** 模式（官方叫法可能是 “LAN / VPN” 或 “Direct Network”）。macOS 也可用 CLI：

   ```sh
   tailremote direct on          # 默认端口 7444
   tailremote direct on --port 7544
   tailremote status             # 查看 Direct 状态、URL、访问令牌
   ```

3. 在主机面板上找到二维码 / 分享链接。主机防火墙需要允许：
   - 查看器到主机：TCP `7444`（自定义则是对应端口）
   - WebRTC 媒体：UDP（临时端口）  
   如果页面能打开但一直卡在 `checking`，优先检查这两条。

4. **可选：Tailscale 模式。** 不想用局域网直连时，在 [Tailscale Admin Console](https://login.tailscale.com/admin/dns) 开启 **HTTPS Certificates**，主机分享 `https://<machine>.ts.net:7443/` 链接；查看器到主机走 `tcp:7443`，媒体仍是 `udp:*`。iPhone 需加入同一个 Tailnet。

### 4.2 iPhone / iPad 端

1. 在首页点击“添加主机”，或使用“扫码 / 设备码 / 手动”快捷入口。
2. 配对页顶部可切换三种模式：
   - **扫码**：扫描主机二维码；也可以粘贴分享链接后点“解析并配对”。
   - **设备码**：输入访问令牌（设备码），端口保持 `7444`（与主机一致），点“在局域网查找并配对”。App 会扫描当前 Wi-Fi 的 /24 网段并自动找到主机。
   - **手动**：填写 IP + 端口 + 访问令牌。
3. 保存后自动进入查看器。左上角返回设备列表；右上角可重新连接。首页卡片会显示在线 / 离线状态，点右上角刷新或下拉即可重新检测。
4. 首次进入查看器时如果系统询问“本地网络”，请选择允许；如果拒绝，可到“设置 → TailRemote → 本地网络”重新打开。

> 局域网直连需要主机开启 Direct 模式；如果只用 Tailscale 模式，请粘贴主机的 `https://<machine>.ts.net:7443/` 链接，并确保 iPhone 已加入同一个 Tailnet、主机已在 Tailscale 控制台开启 HTTPS Certificates。

### 4.3 应用内更新

App 自己就是更新器：

1. 默认在启动后请求 GitHub Releases 的 `latest`，与当前版本比较；发现新版本时在首页底部弹出浮窗，显示版本号和更新日志。
2. 点“立即更新”：浮窗内显示下载进度；文件保存到 App 沙盒的 `Caches/Updates/`。Release 必须同时提供 `.ipa` 和同名 `.sha256`（或 `.sha256sum`）资产，App 会下载校验文件并做 SHA-256 校验；缺少校验文件或校验失败都会拒绝/删除文件。
3. 下载和校验完成后，App **自动打开系统分享菜单**，把 `TailRemote-unsigned.ipa` 交给已安装的签名 App（AltStore、ESign、Scarlet 等）或“存储到文件”。
4. 选择签名 App 后按它的流程签名安装即可；安装完成后重新打开 App，版本号会更新。

说明：

- 也可以在“设置 → 软件更新”手动检查、下载或再次分享；可关闭“启动时检查更新”。
- 浮窗上的“稍后”只隐藏本次提示，下次启动仍会提醒；不想被提醒可关闭自动检查。
- 更新检查只向 GitHub API 请求版本信息；下载的是未签名 IPA，App 无法绕过 iOS 沙盒直接安装，必须经过签名 App。
- 更新源：`https://api.github.com/repos/roysion/tailremote-ios/releases/latest`。每个 Release 必须包含 `TailRemote-unsigned.ipa` 和对应的 `.sha256`；只有版本号比当前版本高且资产完整时才会提示更新。
- 如果系统分享菜单里没有你的签名 App，可以先点“存储到文件”，再到签名 App 里导入这个 IPA。

---

## 5. 局域网自动发现原理

官方主机不广播 Bonjour/mDNS，Direct 监听也要求会话 Cookie（macOS/Windows 为 `tr_direct`，Omarchy/Linux 为 `tr_auth`），所以本 App 采用“用令牌敲门”的办法：

1. 用 `getifaddrs` 读取当前设备的 Wi-Fi / 以太网 IPv4（只取 `en*`、`bridge*`，排除蜂窝和隧道），按 /24 生成最多 254 个候选地址。
2. 并发（每批 40 个、单请求 1.5 秒超时）请求：

   ```http
   GET http://<ip>:7444/api/device
   Cookie: tr_direct=<访问令牌>; tr_auth=<访问令牌>
   ```

3. 只有返回 HTTP 200 且 JSON 里 `service == "tailremote"` 的地址才会被认定为配对成功，并读出主机名。

限制：只扫描 /24、只扫指定端口；多网段或 /16、/23 网络请用手动填写 IP。入口地址和端口都可以在配对界面改。

---

## 6. 构建

### 6.1 GitHub Actions（推荐，免费）

仓库已配置 `.github/workflows/build.yml`：

- 推送到 `main`、提交 PR、手动触发：自动生成 Xcode 工程 → 无证书编译 → 打包 `TailRemote-unsigned.ipa`，产物在 **Actions → 对应 Run → Artifacts**。
- 推送 `v*` Tag，或手动触发时填写 `release_tag`：构建后自动发布到 **Releases**。
- 发布前请先把 `project.yml` 的 `MARKETING_VERSION` 提升到新版本；工作流会校验 Tag 与 App 版本一致，并拒绝覆盖已存在的 Release，避免旧版本用户永远收不到更新。
- 公开仓库使用 GitHub 托管的 macOS runner 免费；每次构建约数分钟，不占用私有仓库的免费分钟额度。

手动发布一个版本：

```text
# 先把 project.yml 的 MARKETING_VERSION 改成 1.1.0，再执行：
Actions → Build unsigned IPA → Run workflow → release_tag 填 v1.1.0 → Run
```

### 6.2 本地构建（macOS）

需要 Xcode 16+、XcodeGen：

```sh
brew install xcodegen
./scripts/build-ipa.sh
# 产物：TailRemote-unsigned.ipa + TailRemote-unsigned.ipa.sha256
```

或直接：

```sh
xcodegen generate
open TailRemoteIOS.xcodeproj
```

在 Xcode 中选择自己的 Team 即可构建到真机（工程默认 Bundle ID：`com.roysion.tailremote`，可按需修改 `project.yml`）。

### 6.3 工程结构

```text
.
├── project.yml                     # XcodeGen 工程定义（唯一工程源）
├── Sources/TailRemote
│   ├── App/                        # Home / Pairing / Settings / Viewer / 更新浮窗
│   ├── Model/                      # HostStore / UpdateManager / KeychainStore
│   ├── Net/                        # 局域网发现、/api/device、GitHub Releases、下载
│   ├── UI/                         # 设计系统、组件、扫码、WKWebView、系统分享
│   └── Info.plist
├── Resources/Assets.xcassets       # AppIcon、BrandMark、LaunchBackground、AccentColor
├── docs/                           # 架构、签名、Release notes、品牌 SVG
├── scripts/                        # 本地构建、图标 / 品牌资产生成
└── .github/workflows/build.yml     # 免费 macOS CI → 未签名 IPA
```

---

## 7. 安全与限制

- **Direct 模式是明文 HTTP**（官方协议就是这样）：页面、SDP 信令和访问令牌会在局域网内传输。WebRTC 媒体本身是 DTLS-SRTP 加密的，但请只在可信局域网使用；跨不受信任网络请走 Tailscale HTTPS 分享链接。
- 为连接局域网 IP，Info.plist 全局放开了 ATS（`NSAllowsArbitraryLoads` 与 `NSAllowsArbitraryLoadsInWebContent`）。App 会加载你扫码/粘贴得到的主机 URL，请不要把不可信链接当成主机地址。
- 访问令牌等价于主机的局域网连接权限，请勿公开分享。本 App 把自己的主机记录存进 Keychain；连接时主机会把令牌写入 HttpOnly Cookie，WebKit 会把它持久保存在 App 沙盒内，因此并非“只在 Keychain”。
- 应用内更新下载的是**未签名 IPA**，App 只负责下载、校验和把文件交给系统分享菜单；签名、安装和证书管理由你的签名 App 完成。第三方签名工具的可用截图/安装行为不在本项目控制范围内。
- 查看器的功能（HEVC/H.264、音频、触控、剪贴板、文件传输等）由**主机自带的 Web 页面**决定，本 App 不复制、不修改上游前端源码；主机的交互/兼容性变化会直接体现到 App 内。
- 不是原生 WebRTC 客户端，因此不会做“App 内独立编码/解码”；画面质量、帧率与浏览器查看器一致。
- 依赖主机的 Web 查看器：主机没开 Direct 模式（且未使用 Tailscale 链接）、或系统禁止 App 访问本地网络时无法连接。
- iOS 16.0+；未在 App Store 上架，也不提供企业证书。
- 本仓库不是 TailRemote 官方项目，不上游提 PR（上游声明不接受外部实现）。

---

## 8. 常见问题

**Q：扫码后提示“无法识别二维码”？**
A：只支持 `http://` / `https://` 链接二维码，或 16–128 位十六进制访问令牌。请扫主机面板上“连接 / Direct”二维码，而不是别的二维码。

**Q：搜索一直找不到主机？**
A：依次确认：主机已开启 Direct 模式；手机和主机在同一 Wi-Fi；端口一致（默认 7444）；主机防火墙放行 TCP 7444；令牌没有点“重新生成”（rotate-token）。也可以退回扫码或手动输入 IP。

**Q：能打开页面但画面卡住？**
A：查看 WebRTC 媒体所需的 UDP 是否被防火墙 / 路由器 / 访客网络隔离拦截；尝试改用同一局域网、关闭 AP 隔离或换 Tailscale HTTPS 模式。

**Q：提示需要访问令牌？**
A：该主机已经开启 Direct，但链接里没有有效 token。返回配对页重新扫码或输入设备码；如果主机轮换过令牌，需要重新配对。

**Q：能连 Tailscale 设备吗？**
A：可以，粘贴 `https://<machine>.ts.net:7443/` 分享链接即可（iPhone 需在同一 Tailnet，系统提供有效 HTTPS 证书）。本 App 的“设备码自动发现”只扫局域网 HTTP 7444。

**Q：应用内更新下载完为什么没有自动安装？**
A：iOS 不允许未签名 IPA 自行安装。App 会打开系统分享菜单，请选择你的签名 App（如 AltStore / ESign / Scarlet），或先“存储到文件”再导入签名 App。签名和安装仍由签名 App 完成。

**Q：更新提示一直出现？**
A：在“设置 → 软件更新”关闭“启动时检查更新”，或点浮窗右上角“×”/“稍后”隐藏本次提示。

**Q：为什么叫硬件码？**
A：需求里这样叫；官方主机没有硬件序列号配对，本 App 实际使用主机访问令牌并称之为“设备码 / 硬件码”。详见 [第 2 节](#2-关于硬件码--设备码配对)。

---

## 9. 协议参考

实现所依赖的官方主机行为（阅读上游源码后整理，详见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)）：

- Direct 默认端口 `7444`（Tailscale HTTPS 默认 `7443`）。
- 打开 `GET /?token=<访问令牌>`：主机校验后写入 HttpOnly Cookie（macOS/Windows 为 `tr_direct`，Linux 为 `tr_auth`）并返回自带 Web 查看器的 HTML；token 由页面 JS 从地址栏移除。
- `GET /api/device` 带对应 Cookie 返回 `{"service":"tailremote","name":"..."}`；未认证返回 401。
- 后续 `/api/status`、`/api/offer` 等由查看器完成，本 App 不实现 WebRTC 协议栈。

---

## 10. 许可与致谢

- 本项目以 [AGPL-3.0](LICENSE) 发布，与上游 [LewisOrton/tailremote](https://github.com/LewisOrton/tailremote) 保持一致。
- 感谢 Lewis Orton 与 TailRemote 贡献者提供的开源主机与协议。
- 本项目**不包含**上游源码或二进制；只实现配对、发现和 Web 查看器外壳，图标为本项目原创。
- 非官方项目，任何问题请先在本仓库提 Issue，不要误报到上游。
