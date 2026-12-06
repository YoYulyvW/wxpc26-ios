# 控制台（iOS 16.4 · TrollStore）

SwiftUI 单 target、零第三方依赖，iOS 16.4+，
GitHub Actions 出**未签名 IPA**，巨魔（TrollStore）直接装，内置应用更新渠道。

## 设计

- 主题：纸色底 + 墨线 + 等宽数字，**亮/暗色由系统切换**（`Theme.swift` 里每个语义色都有一对动态值），
  没有写死深色，也没有渐变、彩色卡片那套。
- 圆角 10/14/18 三档，间距走 4pt 网格，可点元素 ≥44pt。

## 功能

| 模块 | 说明 |
|---|---|
| 控制台 | 健康检查、版本、会话/在线计数、更新提示、各功能入口 |
| 登录 | 出码、二维码长按存相册、2s 轮询状态、会话续传快照、TTL 调整 |
| 会话 | 会话列表、详情、发文本/图片、退出登录 |
| 通讯录 | 读缓存 / 全量刷新、搜索、原始字段 |
| 群操作 | 群信息、改群名、改群公告 |
| 转发与通知 | HTTP 转发目标、Telegram 掉线通知（读/写/测试） |
| API 调试 | 由服务端 `/openapi.yaml` 生成的 **88 个接口**，带默认请求体，原样看信封 |
| 应用更新 | 清单检查 → 下载 → sha256 校验 → `apple-magnifier://install` 交给 TrollStore |

## 构建

本地：

    brew install xcodegen
    xcodegen generate
    open WxpcConsole.xcodeproj

CI：推 `main` 触发 `.github/workflows/build-ipa.yml`，产物 `WxpcConsole-ipa`（含 `sha256.txt`）。
流程是 `xcodebuild CODE_SIGNING_ALLOWED=NO` → `codesign -s - --entitlements` 自签 →
打成 `Payload/WxpcConsole.app` 的 zip（即 IPA）。

## 安装（TrollStore）

1. 下载 `WxpcConsole.ipa`（Actions 产物或更新渠道）。
2. 用 TrollStore 打开安装；覆盖安装会保留 Keychain 里的令牌。
3. 首次启动填服务器地址（默认 `http://192.168.1.30:8088`）和 API Token。

entitlements（`WxpcConsole/Resources/WxpcConsole.entitlements`）：

- `get-task-allow`、`com.apple.security.network.client/server`
- `com.apple.developer.networking.wifi-info`、`com.apple.developer.networking.multicast`
- `keychain-access-groups`、`com.apple.security.application-groups`
- `platform-application`、`com.apple.private.security.no-sandbox`、`com.apple.private.skip-library-validation`

这些私有权限只有 TrollStore 这类签名替换才给得动；App Store 签名会直接拒。

## 更新渠道

服务端（wxpc26 LXC 上的 `wxpc26-updater`，:9099）提供：

- `GET /api/app/latest` → 清单
- `GET /app/<file>.ipa` → 安装包
- `POST /api/app/publish?version=&build=&notes=&min_ios=`（需要 `X-Update-Token`）→ CI 推包

清单格式：

    {
      "version": "1.0.0",
      "build": 42,
      "notes": "CI build 42",
      "ipa_url": "http://192.168.1.30:9099/app/WxpcConsole-1.0.0-b42.ipa",
      "min_ios": "16.4",
      "size": 1834244,
      "sha256": "..."
    }

CI 里配置两个 secret 即可自动发布：`WXPC_DIST_URL`（例如 `http://192.168.1.30:9099`）、
`WXPC_DIST_TOKEN`（服务器 `/etc/wxpc26-updater/token` 的内容）。

## 安全

- API Token 与更新 Token 只存 Keychain（`AfterFirstUnlockThisDeviceOnly`），不进 UserDefaults、不进日志。
- 请求用 ephemeral URLSession：无 Cookie、无缓存；错误信息不回显令牌。
- 更新包必须过 `size` 与 `sha256` 两道校验才允许交给 TrollStore。
- 明文 HTTP 只在内网用，设置页与更新页都有提示；服务端已开 `apitoken`，工作台需要 `?token=`。

## 目录

    WxpcConsole/
      App/          入口与根视图（自定义标签栏容器）
      Core/         API、JSON、主题、Keychain、更新检查、88 接口清单
      Features/     控制台 / 登录 / 会话 / 通讯录 / 设置 / 群 / 转发 / 调试台 / 更新
      Resources/    Info.plist、entitlements
    .github/workflows/build-ipa.yml
    project.yml

## Update channel

CI 每次构建都会打一个 release（`v<version>-b<run_number>`，资产 `WxpcConsole.ipa`，
release notes 里带 `sha256:`）。应用内“更新”页读取清单：

- 本站清单：`http://192.168.1.30:9099/api/app/latest`
- 或 GitHub：`https://api.github.com/repos/YoYulyvW/wxpc26-ios/releases/latest`

两种格式都能解析：`{version,build,ipa_url,size,sha256,...}` 或 GitHub Release JSON。
下载后先比对 `size` 与 `sha256`，通过才用 `apple-magnifier://install?url=` 交给 TrollStore。

服务器侧可以把 GitHub 资产镜像到局域网（手机在大陆访问 GitHub 常常不稳）：

    curl -X POST -H "X-Update-Token: <token>" http://192.168.1.30:9099/api/app/sync

