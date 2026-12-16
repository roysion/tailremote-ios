## TailRemote iOS v1.1.0

未签名的 iOS IPA。请使用你自己的 Apple ID 或证书签名后安装（Sideloadly、AltStore、zsign 等）。

### 本次更新

- **原生 SwiftUI 界面全面重做**：深色极光背景、玻璃卡片、品牌启动页；首页、配对、设置、查看器统一设计语言
- **应用内检查更新**：启动后自动检查 GitHub Releases，发现新版本时弹出浮窗，展示版本号与更新日志
- **浮窗下载 IPA**：下载进度、取消、重试；下载完成后用 SHA-256 校验文件
- **自动系统分享**：校验通过后自动弹出系统分享菜单，选择签名 App（AltStore / ESign / Scarlet 等）或存储到文件即可安装
- **设置页**：手动检查更新、自动检查开关、系统权限入口、使用说明 / 签名指南 / 上游项目链接
- **设备在线状态**：首页自动探测每台主机的在线状态，支持手动刷新与下拉刷新
- **设备管理升级**：重命名、更新设备码、复制地址、删除
- **更安全的钥匙串写入**：先就地更新，失败不会丢失已有主机记录
- **配对体验升级**：扫码 / 设备码 / 手动三种模式分栏引导，设备码自动发现兼容 macOS、Windows、Linux
- **启动页与品牌资产**：透明矢量 BrandMark 与深色 LaunchBackground

### 安装

1. 下载 `TailRemote-unsigned.ipa`。
2. 用 Sideloadly / AltStore 以免费 Apple ID 签名安装（通常 7 天有效），或用自己的 Ad Hoc / 企业证书签名。
3. 首次打开时允许“本地网络”；扫码时允许相机。

### 使用前

- 主机需开启 TailRemote 的“局域网 / Direct”模式。
- iPhone / iPad 与主机需连接同一个 Wi-Fi。
- 主机默认 Direct 端口为 `7444`，自定义端口请在配对界面填写。
- Tailscale 模式请粘贴 `https://<machine>.ts.net:7443/` 分享链接。

### 校验

`TailRemote-unsigned.ipa.sha256` 是 IPA 的 SHA-256 校验值。

> 本项目是非官方 iOS 客户端，与 TailRemote 官方无关。上游 TailRemote 与本项目均遵循 AGPL-3.0。
