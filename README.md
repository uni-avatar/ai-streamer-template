# AI 主播接入模板

在现有网页嵌入 AI 主播通话，或部署自己的 H5 和 Android 示例。实时音视频和 AI 推理由平台提供。

> AI 编程助手 / Agent 请先读根目录 [`llms.txt`](llms.txt)：它是精简索引，指向接入指南 [`docs/ai-integration.md`](docs/ai-integration.md) 和完整 API 文档 [`docs/api.md`](docs/api.md)。

## 完整 API 文档

公开接口、会话、RTC 凭证与事件说明见 [完整 API 文档](docs/api.md)。

## 网页嵌入

给现有网页加上气泡、内嵌通话区或 iframe。

<details>
<summary>查看嵌入步骤与代码</summary>

1. 在平台控制台打开「快速开始 → 网页嵌入」，复制气泡、内嵌或 iframe 代码。
2. 将代码贴到网页，通过 HTTPS 打开，点击通话并允许使用麦克风。

生成的代码已带主播 ID 和 `pk_live_...` 访问 token。若站点配置了 CSP 或 Permissions Policy，按控制台提示放行嵌入域，并允许 iframe 使用麦克风。租户 API Key 仅用于服务端。

### 嵌入代码示例

挑一种方式使用。把 `HOST_ID`、`pk_live_...` 和嵌入域替换成控制台给出的值。

```html
<!-- 气泡。固定区域内嵌时改用 mode="inline" height="640px"。 -->
<script src="https://anivo.live/dh-live.v1.js" defer></script>
<dh-live host="HOST_ID" key="pk_live_..." mode="bubble"></dh-live>
```

```html
<!-- 纯 iframe -->
<iframe src="https://anivo.live/embed/h/HOST_ID?k=pk_live_..."
        allow="microphone; autoplay; fullscreen"
        style="width:360px;height:640px;border:0"></iframe>
```

</details>

## 独立部署 H5

部署带主播列表、通话页和通话历史的 Next.js 应用。

<details>
<summary>查看配置与部署命令</summary>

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

</details>

## Android App

一个 App 提供原生 Agora 通话和 H5 WebView 两个入口。[下载 APK](https://github.com/uni-avatar/ai-streamer-template/releases/latest/download/ai-streamer-template.apk)

<details>
<summary>查看使用、源码和构建步骤</summary>

1. 在控制台「快速开始 → 代码模板」复制 App 访问 Key（`pk_live_...`）。
2. 粘贴到 App，点击「加载主播」。点击 Online 主播，再选择「进入原生通话」或「进入 WebView 通话」。原生通话使用 App 界面和 Agora SDK，WebView 通话使用 H5 界面。

### 从本仓库运行源码

需要 Flutter 3.47.8、JDK 17、Android SDK 36 和 Android 8.0 或以上的设备或模拟器。

```bash
cd mobile
flutter pub get
flutter run
```

使用 `flutter build apk --debug` 可生成用于安装测试的 APK，输出在 `mobile/build/app/outputs/flutter-apk/app-debug.apk`。发布自己的 APK 时，参考 [Android 签名配置示例](mobile/android/key.properties.example)，在 `mobile/android/` 放入 `key.properties`、自己的签名文件和仅含签名密码的 `release-password.txt`（密钥条目和签名库使用同一个密码），再运行 `flutter build apk --release`。

- [主播列表和原生通话界面](mobile/lib/main.dart)
- [Agora 会话与挂断](mobile/lib/platform_session.dart)
- [Android WebView 与麦克风授权](mobile/android/app/src/main/kotlin/com/uniavatar/dhlive/WebDemoActivity.kt)

原生入口用访问 token 请求 `GET /v1/embed/hosts` 和 `POST /v1/embed/sessions`，通过平台返回的短期凭证加入 Agora，挂断调用 `POST /v1/embed/session/end`。

以上示例的客户端和 H5 后端代码都在本仓库。构建需要对应 SDK 和依赖包，运行需要平台的主播与通话服务。

</details>

## 常见问题

<details>
<summary>查看排查方法</summary>

- **列表为空**：检查 token 所属租户是否已有上线主播。
- **401**：检查 token 是否填错或停用，更新后重新加载应用配置。
- **Busy**：主播正在通话或引擎槽位已满。
- **麦克风不可用**：检查 HTTPS、iframe 的 `allow` 属性及浏览器或 App 的麦克风权限。

</details>
