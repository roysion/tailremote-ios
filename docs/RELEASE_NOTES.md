## TailRemote iOS

未签名的 iOS IPA。请使用你自己的 Apple ID 或证书签名后安装（Sideloadly、AltStore、zsign 等）。

### 功能

- 扫描 TailRemote 主机显示的分享二维码完成配对
- 粘贴分享链接，或手动填写 IP、端口、访问令牌
- 输入设备码（主机访问令牌）后，自动扫描当前 Wi-Fi 的 /24 网段找到主机（同时兼容 macOS/Windows 的 `tr_direct` 与 Omarchy/Linux 的 `tr_auth` Cookie）
- 支持直接粘贴 Tailscale HTTPS 分享链接（`https://<machine>.ts.net:7443/`）
- 多主机保存到钥匙串，支持重命名、删除
- 使用主机自带的 Web 查看器（WebRTC 点对点直连），支持触控、键盘与音频

### 安装

1. 下载 `TailRemote-unsigned.ipa`。
2. 用 Sideloadly / AltStore 以免费 Apple ID 签名安装（通常 7 天有效），或用自己的 Ad Hoc / 企业证书签名。
3. 首次打开时允许“本地网络”；扫码时允许相机。

### 使用前

- 主机需开启 TailRemote 的“局域网 / Direct”模式。
- iPhone / iPad 与主机需连接同一个 Wi-Fi。
- 主机默认 Direct 端口为 `7444`，自定义端口请在配对界面填写。

### 校验

`TailRemote-unsigned.ipa.sha256` 是 IPA 的 SHA-256 校验值。

> 本项目是非官方 iOS 客户端，与 TailRemote 官方无关。上游 TailRemote 与本项目均遵循 AGPL-3.0。
