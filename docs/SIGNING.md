# 签名与安装

仓库只分发**未签名 IPA**。下面几种方式任选一种，证书和描述文件不要提交到本仓库。

## 方式一：免费 Apple ID + Sideloadly（最省事）

1. 下载 Release 里的 `TailRemote-unsigned.ipa`。
2. 在电脑上安装 [Sideloadly](https://sideloadly.io/)，连接 iPhone，拖入 IPA。
3. Apple ID 填自己的免费账号，点击 Start。
4. 在 iPhone 上到“设置 → 通用 → VPN 与设备管理”信任该开发者证书。
5. 首次打开 App 时允许“本地网络”，扫码时允许相机。

限制：

- 免费账号签名通常 7 天过期，过期后重新签一次即可（已配对主机保存在 Keychain，通常不用重配）。
- 免费账号同一时间最多安装 3 个自签 App。
- App 的 Bundle ID 是 `com.roysion.tailremote`，多个自签包不能同 Bundle ID。

## 方式二：AltStore / SideStore

把 IPA 放进 AltStore 的“我的 App”里，用同一 Apple ID 登录并安装。AltStore 会在同 Wi-Fi 下续签。

## 方式三：付费开发者 / Ad Hoc / 企业证书

有 `.p12` 和匹配 Bundle ID 的 `.mobileprovision` 时，可用 zsign：

```sh
zsign -k cert.p12 -p '证书密码' \
      -m TailRemote.mobileprovision \
      -o TailRemote-signed.ipa \
      TailRemote-unsigned.ipa
```

注意描述文件里的 App ID 必须允许 `com.roysion.tailremote`（或在签名工具里改 Bundle ID）。如果改了 Bundle ID：

- 钥匙串里的旧主机记录可能读不到，需要重新配对。
- 如需长期使用自定义 Bundle ID，建议改 `project.yml` 里的 `PRODUCT_BUNDLE_IDENTIFIER` 后重新构建，避免每次签名时改包。

## 方式四：Xcode 真机（有自己的 Mac）

```sh
brew install xcodegen
xcodegen generate
open TailRemoteIOS.xcodeproj
```

在 Xcode 的 `TailRemote` Target → Signing & Capabilities 里选择 Team，Bundle Identifier 改成自己的唯一 ID，连接 iPhone 运行。此方式构建的是已签名 App，无需 IPA 重签。

## 安装后的权限

| 权限 | 触发时机 | 拒绝后的影响 |
| --- | --- | --- |
| 本地网络 | 首次扫码/探测/连接主机 | 无法发现和连接局域网主机；到“设置 → TailRemote → 本地网络”打开 |
| 相机 | 首次点“扫描主机二维码” | 扫码不可用，仍可手动输入/IP 链接配对 |

## 安全提醒

- 只从本仓库 Releases 或自己可信的构建下载 IPA；不要使用来源不明的“共享证书”。
- 访问令牌等价于局域网连接权限，不要发到公开群聊或 Issue 里；提交 Issue 时请打码。
- 免费 / 共享签名证书可能被吊销，必要时换自己的 Apple ID 重签。
