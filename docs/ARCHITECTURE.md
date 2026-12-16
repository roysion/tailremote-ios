# 架构与协议

本文记录这个 iOS 客户端依赖的 TailRemote 官方主机行为，以及本项目的实现取舍。上游源码位置以 2026-12 的主分支为准：

- `macos/Sources/TailRemote/Server.swift`：Direct 监听、`tr_direct` Cookie、`/api/device`；Windows 同名为 `tr_direct`（`HostAuth.cpp`），Omarchy/Linux 命名为 `tr_auth`（`tr_host_http.c`）。
- `macos/Sources/TailRemote/DirectNetwork.swift`：Direct 默认端口 `7444`、分享 URL `http://<ip>:<port>/?token=<token>`。
- `web/index.html`、`web/app.js`：主机自带的 Web 查看器入口。
- `web/session.js`：浏览器侧创建 WebRTC 连接、offer/answer 与数据通道。

## 1. 连接模型

```text
iOS App                                TailRemote host
  │                                        │
  │ 1. GET /?token=<访问令牌>               │
  │ ──────────────────────────────────────▶│ 校验 token，Set-Cookie: tr_direct=... / tr_auth=...
  │ ◀──────────────────────────────────────│ 200 HTML → 主机自带 Web 查看器
  │                                        │
  │ 2. WKWebView 加载查看器 JS               │
  │    /api/status, /api/display, ...       │
  │ 3. POST /api/offer (SDP)               │
  │ 4. WebRTC：DTLS/SRTP 媒体（UDP）         │
  │ ◀─────────────────────────────────────▶│ 屏幕/音频直连
```

本 App **不实现 WebRTC**，也不复制上游的 Web 查看器。它只负责：

1. 让用户完成“主机 ↔ 手机”的配对（发现 IP、端口、访问令牌）。
2. 用 WKWebView 打开主机 URL，主机下发的 HTML/JS 自行完成 WebRTC 会话。
3. 在 WKWebView 之上加一层原生壳：配对首页、Keychain、设置、在线状态、应用内更新、扫码、返回/重试、音频会话、禁止自动锁屏。

这样做的直接好处是：上游主机的编码、触控、键盘、剪贴板、传输等所有特性都会原样继承。代价是 App 不是独立的原生 WebRTC 客户端，行为受主机自带页面的影响。

## 2. 配对

### 2.1 扫码 / 分享链接

主机分享 URL 形如：

```text
http://192.168.1.20:7444/?token=0123456789abcdef0123456789abcdef
https://studio-desktop.tail9a2f.ts.net:7443/
```

`Host.parseShareURL` 只接受 `http` / `https`，解析 `host`、`port`（缺省 7444 / 7443）与 `token` query 参数。Tailscale 链接通常没有 token，此时 `token` 为空，查看器直接加载该 URL。

### 2.2 访问令牌 = 设备码

官方主机没有 6 位设备码。本 App 将访问令牌作为设备码使用：

- 用户输入 32 位访问令牌后，客户端扫描当前 Wi-Fi 的 /24 网段。
- 对每个 IP 请求 `GET /api/device`，附带 `Cookie: tr_direct=<token>; tr_auth=<token>`。
- 返回 200 且 `service == "tailremote"` 的主机即匹配；同时读取 `name`。
- 没有匹配的主机就提示用户改用扫码/手动 IP。

这种方式的限制：

- 只扫描 `getifaddrs` 中名字以 `en` 或 `bridge` 开头的 IPv4 接口；蜂窝和 `utun*` 被排除。
- 假定 /24 网段；/16、/23 或多子网需手动填 IP。
- 端口默认 `7444`，可在配对 UI 修改。
- 用访问令牌做 Cookie 认证，不会触发上游 `/api/auth` 的失败次数限流（`/api/device` 只检查 Cookie）。
- macOS/Windows 用 `tr_direct`，Omarchy/Linux 用 `tr_auth`；两个 Cookie 都发送，避免分平台逻辑。

### 2.3 手动填写

手动模式默认使用 `http`。如果用户输入的内容含 `://`，直接按分享 URL 解析；否则使用 IP + 手动端口 + 手动令牌。Tailscale HTTPS 请用链接入口。

### 2.4 在线状态

首页进入、下拉刷新或从查看器返回时，`HostStore.refreshStatuses()` 并发探测每台已配对主机的 `/api/device`：

- 请求超时 2.5 秒，不阻塞 UI。
- 进程内状态为 `.unknown` / `.checking` / `.online` / `.offline`，不写入 Keychain。
- 探测复用同一个 `/api/device` 契约，因此 macOS、Windows、Linux 主机通用。

## 3. 查看器

`RemoteWebView` 是 `WKWebView` 的 `UIViewRepresentable`：

- `configuration.websiteDataStore = .default()`：保留查看器 localStorage，也让主机设置的 HttpOnly token Cookie 持久化在 WebKit 存储中（token 因此并非只在 Keychain 里）。
- `allowsInlineMediaPlayback = true`；`mediaTypesRequiringUserActionForPlayback = []`：允许 WebRTC 音视频自动开始。
- `navigationDelegate` 负责 loading/失败状态，错误时显示原生重试页；`targetFrame == nil` 的链接交给系统浏览器。
- 关闭 WebView 自身的滚动/回弹，把触摸手势交给主机页面里的查看器（查看器自己实现触摸/缩放/浮动按键）。
- 不启用 `allowsBackForwardNavigationGestures`，避免与远程桌面手势冲突。
- 顶部原生栏提供返回、主机信息和重连。
- 进入查看器时把 `AVAudioSession` 设为 playback，并开启 `isIdleTimerDisabled`，退出时恢复。

Info.plist 中需要/包含：

- `NSLocalNetworkUsageDescription`：iOS 14+ 本地网络权限。
- `NSCameraUsageDescription`：扫码。
- `NSAppTransportSecurity`：为了加载 Direct 模式的明文 HTTP，`NSAllowsArbitraryLoads` 与 `NSAllowsArbitraryLoadsInWebContent` 都被设为 true。这是全局放开，不是仅对局域网；部署到严格环境时可改为本地网络例外并自行验证。
- `UILaunchScreen`：`UIColorName = LaunchBackground`，`UIImageName = BrandMark`。
- 全方向支持，iPad 可横竖屏。

## 4. 应用内更新

更新完全不依赖自己的服务器，只使用公开的 GitHub Releases：

```text
GET https://api.github.com/repos/roysion/tailremote-ios/releases/latest
Accept: application/vnd.github+json
User-Agent: TailRemote-iOS
```

- 默认在启动后约 0.9 秒检查一次；可在设置中关闭“启动时检查更新”，也可以手动检查。
- `releases/latest` 返回的正式 Release 必须包含一个 `.ipa` 资产，并且必须包含同名的 `.sha256` / `.sha256sum` 资产；缺少任何一个都会拒绝提示/下载。
- 版本比较使用语义化数字组件（去除前缀 `v`、忽略 `-prerelease` / `+build`），当前版本来自 `CFBundleShortVersionString`。
- 不在后台检查；App 需要打开。GitHub API 未认证请求有速率限制。

状态机（`UpdateManager.Phase`）：

```text
idle → checking → upToDate
                └→ available(release) → downloading(progress) → verifying
                                        └→ ready(fileURL) → 系统分享
                                        └→ failed(message)
```

实现细节：

1. **浮窗**：`UpdateFloatingCard` 由 `HomeView` 底部叠加层展示；设置页也有相同的更新卡片。
2. **下载**：`FileDownloader` 用 `URLSession.shared.bytes(for:)` 流式写入 `Caches/Updates/<Release 资产名>`（当前为 `TailRemote-unsigned.ipa`），每 64 KB 上报一次进度；支持取消，失败自动清理临时文件。
3. **校验**：按 IPA 资产名匹配同名 `.sha256` / `.sha256sum` 文件，下载后取第一个 64 位十六进制 token，用 CryptoKit `SHA256` 计算本地文件哈希；缺少校验文件、解析失败或不一致都会失败并清理文件。
4. **系统分享**：`SystemShare` 找到当前最上层 `UIViewController`，用 `UIActivityViewController` 分享 IPA，iPad 会设置 popover 锚点。用户选择签名 App（AltStore / ESign / Scarlet 等）或“存储到文件”。
5. **无法直接安装**：iOS 沙盒不允许 App 静默安装未签名 IPA，签名和安装由用户选择的签名 App 完成。
6. **清理**：`Caches/Updates` 中超过 7 天的文件会在 `UpdateManager` 初始化时清理。

## 5. 原生界面与品牌

- `Theme.swift`：色板、极光背景、玻璃卡片、主/次按钮样式、触觉反馈。
- `Components.swift`：BrandMark、指标卡片、状态胶囊、输入框、提示条等共享组件。
- `HomeView`：自定义首页头部、Hero、三种快捷配对入口、设备卡片、下拉刷新、更新浮窗。
- `PairingView`：扫码 / 设备码 / 手动三种模式的独立卡片；设备码模式内置扫描进度和取消。
- `SettingsView`：软件更新、系统权限入口、文档链接、关于信息。
- `HostViewerView`：玻璃顶栏、品牌加载态、带操作按钮的失败页。
- `QRScannerView`：取景框 + 扫描线动画 + 相机权限提示。
- 启动页使用透明矢量 `BrandMark.pdf` 与 `LaunchBackground` 颜色；App 图标为独立绘制的 1024 PNG。
- 交互反馈统一通过 `Haptics`（UIKit feedback generator），兼容 iOS 16。

## 6. 存储

`Host` 数组编码为 JSON 后存入单一 Keychain 通用密码项：

```text
service: com.roysion.tailremote
account: hosts.v1
accessible: afterFirstUnlockThisDeviceOnly
```

- 写入时先 `SecItemUpdate`；只有条目不存在时才 `SecItemAdd`，避免“先删后加”在失败时丢失已有主机记录。
- 访问令牌不会写入 UserDefaults；本 App 保存的主机记录只在 Keychain。连接后主机设置的 HttpOnly Cookie 会被 WebKit 持久化在 App 沙盒内。两者都不上传到第三方服务（配对时仅向用户指定的主机请求）。
- 更换 Bundle ID / 签名 Team 会改变 Keychain access group，旧记录可能不可读，需要重新配对。
- 唯一标识 `Host.id` 是 UUID；重复配对同一 `scheme + address + port` 会更新现有记录的 token，而不是产生重复条目。
- 自动更新开关保存在 `UserDefaults`（键 `tr_auto_check_updates`），与主机凭据无关。

## 7. CI 构建

`.github/workflows/build.yml` 在 `macos-15-intel` 上：

1. `brew install xcodegen`。
2. `xcodegen generate`（工程文件不入库）。
3. `xcodebuild -sdk iphoneos CODE_SIGNING_ALLOWED=NO ...` 编译 `TailRemote.app`。
4. 把 `Payload/TailRemote.app` 压成 `TailRemote-unsigned.ipa`，生成 SHA-256。
5. 上传 Artifact；tag / 手动 `release_tag` 时先校验 tag 必须等于 `v<MARKETING_VERSION>`，拒绝覆盖已有 Release；然后创建 **draft Release**、上传并核对 `.ipa` + `.sha256` 两个资产，全部成功后才把 draft 发布为 latest；失败时自动清理 draft 与 tag。

公开仓库的 GitHub 托管 macOS runner 免费；不需要任何 Apple 证书即可出构建产物。用户侧负责签名。

## 8. 已知限制

- 不解析/不校验主机的 HTTPS 证书之外的自签证书；Tailscale HTTPS 证书有效，Direct 是 HTTP。
- Tailscale HTTPS 模式没有访问令牌：分享链接可正常加载，但“设备码自动发现”只针对局域网 HTTP 7444；主机需在 Tailscale 控制台开启 HTTPS Certificates，并放行 tcp:7443 + udp:*。
- 不实现文件选择上传（WKWebView 的 `<input type=file>` 未接管）；主机自带查看器的拖拽在桌面端使用。
- 未接管 WKWebView 下载（例如把主机文件下载到“文件”）。
- 切到后台后查看器可能被系统挂起；回前台是否自动重连由主机页面决定。
- 应用内更新需要 App 在前台运行；没有后台自动更新。更新完成只打开系统分享菜单，不会绕过 iOS 沙盒直接安装 IPA。
- 应用内更新依赖 GitHub API 的可用性；中国大陆网络下如访问 GitHub 受限，需要自备网络条件，失败时设置页会显示原因。
- 只支持 iOS 16+（使用 `NavigationStack`、Swift Concurrency 的 `URLSession.data(for:)` / `bytes(for:)` 等 API）。
