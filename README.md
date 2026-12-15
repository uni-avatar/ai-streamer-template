# AI 主播接入模板

用现有网页嵌入通话，或部署一套带主播列表、通话页和通话历史的 H5 应用。模板包含 Next.js 前端和后端接口、PostgreSQL。实时音视频和 AI 推理由平台提供。

## 已有网页，直接嵌入

1. 在平台控制台打开「快速开始 → 网页嵌入」，复制气泡、内嵌或 iframe 代码。
2. 将代码贴到网页，通过 HTTPS 打开，点击通话并允许使用麦克风。

生成的代码已带主播 ID 和 `pk_live_...` 访问 token。若站点配置了 CSP 或 Permissions Policy，按控制台提示放行嵌入域，并允许 iframe 使用麦克风。租户 API Key 仅用于服务端。

## 自己部署 H5 前后端

需要 Docker 和 Compose v2。

```bash
git clone https://github.com/uni-avatar/ai-streamer-template.git
cd ai-streamer-template
cp .env.example .env
```

在 `.env` 填入控制台嵌入代码里的访问 token 和嵌入域。

```dotenv
NEXT_PUBLIC_EMBED_KEY=pk_live_...
NEXT_PUBLIC_API_ORIGIN=https://api.dvideo.store
NEXT_PUBLIC_EMBED_ORIGIN=https://anivo.live
```

若嵌入代码使用 `dvideo.store`，将最后一项改为 `https://dvideo.store`。部署到服务器前设置独立的 `POSTGRES_PASSWORD`。

```bash
docker compose up -d --build
docker compose ps
```

本地打开 <http://localhost:3000>。Compose 会启动应用和数据库，并在空数据卷上运行 `db/init.sql`。对外使用时给站点配置 HTTPS。

- `/` 显示租户已上线的主播及 Online／Busy 状态。
- `/live/<主播 ID>` 嵌入平台通话页。
- `/api/hosts` 代理平台主播列表，`/api/calls` 记录当前浏览器的通话事件。示例用匿名 Cookie 区分访客，自己的登录和业务逻辑可在此基础上接入。

本地只改界面时，可运行 `npm ci`，复制 `.env.example` 为 `.env.local` 并配置访问 token，再运行 `npm run dev`。没有 `DATABASE_URL` 时仍可通话，通话历史不可用。

## 接入 Android App

从 [Android Release](https://github.com/uni-avatar/assets/releases/tag/dh-live-android-integration-v1.1.0) 下载 APK。两版可同时安装，首次通话需要麦克风权限。

- **原生版** `dh-live-native.apk`。输入控制台的 `pk_live_...` 访问 token，加载租户主播列表，再选择 Online 主播进入原生 Agora 通话。
- **WebView 版** `dh-live-webview.apk`。先部署上面的 H5，再在 App 输入自己的 HTTPS 地址。主播列表和通话控件由 H5 提供。

Android 示例源码在 [dh-platform PR #250](https://github.com/uni-avatar/dh-platform/pull/250)。

## 常见问题

- **列表为空**：检查 token 所属租户是否已有上线主播。
- **401**：检查 token 是否填错或停用，更新后重新加载应用配置。
- **Busy**：主播正在通话或引擎槽位已满。
- **麦克风不可用**：检查 HTTPS、iframe 的 `allow` 属性及浏览器或 App 的麦克风权限。
