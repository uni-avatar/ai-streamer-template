# Digital Human API：快速接入指南

本文档面向 **API 集成**。默认架构：**后端服务创建会话并持有控制 WebSocket，客户端/App 只拿 RTC 凭证加入频道**。浏览器直连 WS 是特例，见第 8 节。

## 1. 快速开始

![快速接入流程](diagrams/quickstart-flow.svg)

如果平台侧已经准备好主播（`host_id`），后端只需要 4 步：

1. **创建会话**：`POST /v1/hosts/{host_id}/sessions`，带上租户 API Key。
2. **后端连控制 WS**：用返回的 `websocket.url` + `session_token` 连接，发 `session.initialize`。
3. **App 接 RTC**：后端只把返回的 `rtc` 下发给 App，App 用 Agora/TRTC/native SDK 加入。
4. **挂断/心跳**：App 调后端服务自己的接口；后端按心跳超时或挂断请求结束平台会话。

![API 模式会话时序](diagrams/quickstart-sequence.svg)

**最小示例（后端创建会话）：**

```bash
curl -X POST "$PLATFORM/v1/hosts/$HOST_ID/sessions" \
  -H "Authorization: Bearer $PLATFORM_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"control_mode":"backend","client_context":{"user_id":"u_123","timezone":"Asia/Kolkata"}}'
```

返回（**只把 `rtc` 给 App，`websocket` 留在后端**）：

```json
{
  "id": "ses_01K4ZA12ZCYE7V25Q90R7M8JM3",
  "status": "preparing",
  "control_mode": "backend",
  "websocket": {
    "url": "wss://dhlive.0xii.com/platform/v1/realtime/connect?session_id=ses_01K4ZA12ZCYE7V25Q90R7M8JM3",
    "session_token": "st_xxxxxxxxxxxx",
    "token_expires_at": "2026-09-11T10:35:00Z",
    "protocol_version": "1.0"
  },
  "rtc": {
    "provider": "agora",
    "app_id": "agora_app_123",
    "channel_id": "dh-ses_01K4ZA12",
    "user_id": "731949",
    "token": "rtc_xxxxxxxxxxxx",
    "token_expires_at": "2026-09-11T10:35:00Z"
  }
}
```

> 首次准备需要加载主播形象，通常几秒到 1 分钟；轮询 `GET /v1/realtime/sessions/{id}` 到 `status=ready` 后再让 App 加入，或等后端收到 `session.ready` 后通知 App。

## 2. 角色与鉴权

| 角色 | 拿什么 | 做什么 |
| --- | --- | --- |
| 后端服务 | 租户 API Key（`dh_live_...`） | 创建/查询/结束会话；连接控制 WS；处理心跳和挂断 |
| App/客户端 | 后端下发的 `rtc` 凭证 | 加入 RTC、播放音视频、本地静音、上报心跳/挂断 |
| 平台 | — | REST API、会话/引擎编排、RTC 凭证签发、事件转发 |

规则：

- 长期 API Key 只放后端，绝不下发 App/浏览器。
- `backend` 模式的 `session_token` 只放后端；App 只拿 `rtc`。
- 所有 REST 请求使用 `Authorization: Bearer <API Key>`。
- 创建接口支持 `Idempotency-Key`，重试复用同一个 Key。
- 时间使用 RFC 3339 UTC；列表使用游标分页（`limit` 最大 100）。

## 3. 会话

### 3.1 创建

`POST /v1/hosts/{host_id}/sessions`（平台已有主播时使用，推荐）

请求体：

| 字段 | 必填 | 说明 |
| --- | --- | --- |
| `control_mode` | 否 | `backend`（默认，后端持 WS）或 `client`（浏览器持 WS）。`client` 必须带 `client_allow_origin` |
| `client_allow_origin` | 条件 | 仅 `client` 模式需要；页面/客户端 Origin |
| `client_context` | 否 | 业务上下文，原样保存；可放 `user_id`、`timezone`（IANA） |

`POST /v1/realtime/sessions` 是更底层的创建方式，需要传 `avatar`、`agent` 等完整字段（见第 9 节）；大多数 API 开发者用上面的主播入口即可。

### 3.2 状态

`preparing` → `ready` → `active` ⇄ `reconnecting` → `ending` → `ended` / `failed`

- 创建成功后等待 `ready`（或 `session.ready`）再接入。
- 同一会话只有一个控制 WS；新连接会顶掉旧连接。
- 结束：`DELETE /v1/realtime/sessions/{session_id}`，返回 `204`。
- 查询：`GET /v1/realtime/sessions/{session_id}`。
- 断线/换 RTC 凭证：`POST /v1/realtime/sessions/{session_id}/reconnect`（见第 7 节）。

### 3.3 断线重连凭证

```http
POST /v1/realtime/sessions/{session_id}/reconnect
Authorization: Bearer dh_live_xxxxxxxxxxxx
```

只对 `preparing`/`ready`/`active`/`reconnecting` 可用；返回新的 `websocket` token 和新的 `rtc` 凭证；结束态返回 `409 session_not_reconnectable`。后端只把新 `rtc` 下发给 App。

## 4. 控制通道（后端 WebSocket）

### 4.1 连接

```http
GET wss://…/v1/realtime/connect?session_id={session_id}
Authorization: Bearer {session_token}
```

`backend` 模式直接带 `Authorization`；浏览器 `client` 模式用子协议（见第 8 节）。

### 4.2 初始化

```json
{
  "type": "session.initialize",
  "event_id": "evt_01K4ZB2V7D40DZTFBPST94SVJH",
  "session_id": "ses_01K4ZA12ZCYE7V25Q90R7M8JM3",
  "data": {
    "protocol_version": "1.0",
    "connection_id": "web_cbb580ce"
  }
}
```

重连时加 `last_event_id`，平台补发非媒体事件；RTC 帧不补发。

### 4.3 命令（后端发出）

| 命令 | 用途 |
| --- | --- |
| `conversation.text_input` | 文本输入 `{text}`，走对话引擎 |
| `avatar.speak` | 直接播报 `{text, interrupt}`，不走 LLM |
| `conversation.interrupt` | 打断当前回复 |
| `session.end` | 结束会话 |

### 4.4 事件（后端接收）

| 事件 | 用途 |
| --- | --- |
| `session.ready` / `session.state_changed` / `session.ended` | 会话状态 |
| `asr_partial` / `asr_final` | 用户转写（前者的临时结果） |
| `llm_delta` / `llm_done` | 数字人回复文本 |
| `command.ack` / `command.error` | 命令结果 |

后端按业务决定是否转发给 App；忽略未知事件和字段。

## 5. 客户端 RTC

### 5.1 传输与凭证

`GET /v1/runtime` 返回当前部署的 provider 和字段映射：

```json
{
  "rtc_provider": "agora",
  "rtc_providers": ["agora", "native", "trtc"],
  "rtc_client": {"transport": "agora-sdk", "app_id_field": "rtc.app_id", "channel_field": "rtc.channel_id", "uid_field": "rtc.user_id", "token_field": "rtc.token"}
}
```

App 用会话响应里的 `rtc`：

| provider | 入会方式 |
| --- | --- |
| `agora` | Agora Web/移动 SDK，`app_id`/`channel_id`/`user_id`/`token` |
| `trtc` | TRTC SDK，`app_id`/`channel_id`/`user_id`/`token` |
| `native` | 用 `rtc.extra.signaling_url` 建 SDP 信令，token 用 `session_token`（浏览器/原生） |

客户端必须按返回的 `rtc.provider` 选择 SDK；未知 provider 直接报错。

### 5.2 静音与重连

- 静音：本地对麦克风轨道 `enable/disable`，不需要平台 API。
- 短时网络波动：Agora/TRTC SDK 自动重连。
- 需要重新入会/token 过期：后端调平台 `/reconnect`，把新 `rtc` 给 App；App 先离开旧频道再重新 join。

## 6. 后端服务 ↔ App API（客户实现）

App 不连平台 WS；后端服务只需提供 3 个接口：

| 接口 | 用途 | 返回 |
| --- | --- | --- |
| `POST /api/session` | 创建平台会话，后端持有 WS | `session_id` + `rtc`（不含 `websocket`） |
| `POST /api/session/{id}/heartbeat` | App 存活；后端超时结束 | `204` |
| `POST /api/session/{id}/hangup` | 用户挂断；后端删除平台会话 | `204` |

可选：`POST /api/session/{id}/reconnect` 返回新 `rtc`；`GET /api/session/{id}/events` 转字幕。

```http
POST /api/session
{"user_id":"u_123"}

→ 200 {"session_id":"ses_01K4...","rtc":{...}}
```

```http
POST /api/session/ses_01K4.../heartbeat -> 204
POST /api/session/ses_01K4.../hangup    -> 204
```

挂断或心跳超时后，后端调用：

```bash
curl -X DELETE "$PLATFORM/v1/realtime/sessions/$SESSION_ID" \
  -H "Authorization: Bearer $PLATFORM_API_KEY"
```

## 7. 断线、异常与重连

| 场景 | 后端/平台 | App |
| --- | --- | --- |
| 控制 WS 断线 | 用同一 token + `last_event_id` 重连；token 过期调 `/reconnect` | 不处理（WS 在后端） |
| App 被杀 | 心跳超时 → 主动结束会话 | 重启后重新创建 |
| RTC 断线 | 调 `/reconnect` 换新 `rtc` | SDK 自动重连；失败后用新凭证 join |
| 引擎/会话失败 | 返回 `failed/ended` 或 409 | 提示重试并新建会话 |
| 长时间未重连 | 平台回收：reconnecting > 2 分钟、ready 无人连接 > 5 分钟 | 新建会话，不要复用 |

重试：WS 用 1s/2s/4s 指数退避，最多 30s；命令复用同一个 `event_id`。

## 8. 浏览器直连（特例）

只有纯浏览器、控制台预览、分享页这类没有后端服务的场景才使用。

- 创建会话时显式传 `control_mode=client` 和 `client_allow_origin`。
- 浏览器无法设置自定义请求头，用子协议：

```javascript
const socket = new WebSocket(session.websocket.url, [
  "digital-human-v1",
  `session-token.${session.websocket.session_token}`,
]);
```

- session token 绑定 Origin；不要把长期 API Key 放浏览器。
- 可直接运行 `/integration-demo`；它不是 API 集成主路径，风险见第 9 节末尾。

## 9. 高级功能（按需查阅）

### 9.1 自定义形象 / 音色

如果需要创建新主播或更换形象/音色，先上传文件，再创建资产：

```http
POST /files            # 获取预签名上传地址（purpose: avatar_image / voice_sample）
PUT  {upload.url}      # 上传原始字节
POST /images           # {name, file_id, consent.portrait_rights_confirmed:true}
POST /voices           # {name, sample_file_id, language, consent.voice_rights_confirmed:true}
```

- 查询：`GET /files/{id}`、`GET /images/{id}`、`GET /voices/{id}`。
- 列表：`GET /images`、`GET /voices`（游标分页）。
- 删除：`DELETE /images/{id}`、`DELETE /voices/{id}`；已运行会话不受影响。
- 资产 `status=ready` 后才能用于创建会话。
- 直接用资产创建会话：`POST /v1/realtime/sessions`，传 `output_mode`、`avatar.image_id` 或 `avatar.image_url`、`avatar.voice_id`、`agent.instructions`、`turn_detection` 等字段（字段表见下方）。

会话扩展字段（高级）：

| 字段 | 说明 |
| --- | --- |
| `output_mode` | `audio` 或 `video` |
| `avatar.image_id` / `avatar.image_url` | 二选一；URL 必须 HTTPS 且有肖像授权 |
| `avatar.voice_id` | 必须是 `ready` 音色 |
| `agent.instructions` | 人设/语气/边界，必填 |
| `agent.opening_message` | 会话就绪后的开场白 |
| `turn_detection.mode` | 固定 `semantic_vad` |
| `turn_detection.interrupt_response` | 是否自动打断 |

### 9.2 主播管理（管理域）

主播创建、修改、启动/上线、引擎分配、分享链接等，属于平台管理域 API，不在这份公共 v1 文档中。见 `management/control-plane.md`；控制台登录后使用。

### 9.3 客户端持 WS 的风险

显式 `control_mode=client` 可行，但 API 模式不建议：

- session token 在客户端，可能被 XSS/调试包/日志/抓包窃取，持有者可控制会话、读取字幕；
- 原生 App 没有可靠 Origin，`client_allow_origin` 不能作为安全边界；
- 后端看不到 App 何时被杀，必须靠心跳兜底；
- 挂断、token 刷新、会话结束分散在客户端和平台，容易留下 engine 槽位。

适用：纯浏览器/受信 kiosk、短会话。必须用时：短 TTL、token 只存内存、禁止日志、后端仍负责结束和心跳超时。

## 10. 错误与兼容性

错误结构：

```json
{"error":{"code":"asset_not_ready","message":"The selected voice is not ready","param":"avatar.voice_id","request_id":"req_..."}}
```

| HTTP | 常见 code |
| --- | --- |
| 400 | `invalid_request` |
| 401 | `invalid_api_key` / `invalid_session_token` |
| 403 | `share_link_invalid` |
| 404 | `resource_not_found` |
| 409 | `session_not_reconnectable` / `asset_not_ready` / `idempotency_conflict` |
| 429 | `concurrency_limit_exceeded` |
| 500/503 | `internal_error` / `rtc_provider_unavailable` |

- 可重试：`429`、`500`、`503`（指数退避，复用 `Idempotency-Key`）。
- 不重试：`400`、`401`、`403`、`404`、`409`，先修请求。
- 兼容性：新增可选字段/事件/provider 向后兼容；未知字段、未知事件必须忽略；未知 `rtc.provider` 必须明确失败。

## 11. Android（Flutter）集成

完整可运行示例：[uni-avatar/dhlive-android-sample](https://github.com/uni-avatar/dhlive-android-sample)（Flutter + Agora，含 Demo/生产两种模式与使用文档）。

**推荐架构**：后端用租户 API Key 创建会话并持有控制 WebSocket（第 3、4、6 节），只把 `rtc` 下发给 App；App 不保存 API Key。

最简 App 接入流程：

1. 后端 `POST /v1/hosts/{host_id}/sessions`，轮询 `GET /v1/realtime/sessions/{id}` 到 `status=ready`。
2. 后端把响应里的 `rtc` 下发给 App；`websocket` 留在后端。
3. App 根据 `rtc.provider=agora` 用 Agora SDK 加入：

| 平台字段 | Agora 参数 |
| --- | --- |
| `rtc.app_id` | `RtcEngineContext(appId: ...)` |
| `rtc.channel_id` | `joinChannel(channelId: ...)` |
| `rtc.user_id` | `joinChannel(uid: int.parse(...))` |
| `rtc.token` | `joinChannel(token: ...)` |

示例使用 `ClientRoleType.clientRoleBroadcaster` + `publishMicrophoneTrack: true`：数字人在频道内发布音视频，App 发布麦克风供引擎识别；只观看时把 `publishMicrophoneTrack` 设为 `false`。远端画面用 `AgoraVideoView(controller: VideoViewController.remote(...))` 渲染，等 `onUserJoined` 后设置远端 uid。

4. 挂断：App 通知后端，后端 `DELETE /v1/realtime/sessions/{session_id}`；RTC token 过期时后端调 `/reconnect` 换新 `rtc`，App 先 `leaveChannel` 再重新 join。

Android 注意：

- 需要 `INTERNET`、`ACCESS_NETWORK_STATE`、`RECORD_AUDIO`（及 `MODIFY_AUDIO_SETTINGS`）权限，`minSdk` ≥ 23；真机麦克风权限需运行时申请。
- 平台入口使用 HTTPS/WSS；不要在正式包开启明文 HTTP。
- `rtc.provider` 不是 `agora` 时必须按 provider 切换 SDK（TRTC/native），未知 provider 直接报错。
- 示例 Demo 模式把 API Key 放 App 仅为单机联调；生产必须使用后端下发 `rtc` 的模式。

## 12. 网站嵌入（公开键）

面向官网、落地页和活动页：在页面里贴一段代码，访客就能和已上线的主播对话。这条路径不需要客户后端，也不需要租户 API Key。

公开键（`pk_live_...`）在控制台「接入代码」页创建，属于租户，可创建多把、可随时禁用。公开键可以出现在前端源码里，真正的约束是每日额度与单键并发；不要把它当服务端密钥，也不要拿去调用管理接口或长期 API Key 的接口。

### 12.1 三种接入代码

**气泡（默认，右下角悬浮）：**

```html
<script src="https://dvideo.store/dh-live.v1.js" defer></script>
<dh-live host="dh_xxxxxxxx" key="pk_live_xxxxxxxx" mode="bubble"></dh-live>
```

**内嵌在页面指定位置：**

```html
<script src="https://dvideo.store/dh-live.v1.js" defer></script>
<dh-live host="dh_xxxxxxxx" key="pk_live_xxxxxxxx" mode="inline" height="640px"></dh-live>
```

**纯 iframe（不加载 script）：**

```html
<iframe src="https://dvideo.store/embed/h/dh_xxxxxxxx?k=pk_live_xxxxxxxx"
        allow="microphone; autoplay; fullscreen"
        style="width:360px;height:640px;border:0"></iframe>
```

`host` 是控制台里的主播 ID，`key` 是公开键。同一段代码可以放在任意站点，不需要登记域名；修改主播或键后重新复制代码即可。

### 12.2 CSP 与页面权限

客户站点的 Content-Security-Policy 需要放行以下来源：

| 指令 | 放行值 | 用途 |
| --- | --- | --- |
| `script-src` | `https://dvideo.store` | 加载 `dh-live.v1.js` 加载器 |
| `frame-src` | `https://dvideo.store` | 打开嵌入通话页 iframe |
| `connect-src` | `https://api.dvideo.store`、`wss://api.dvideo.store` | 会话 API 与控制/事件通道 |

父页面还需要允许麦克风，例如 `Permissions-Policy: microphone=(self "https://dvideo.store")`。iframe 上的 `allow="microphone; autoplay; fullscreen"` 只能在父页策略内收窄，不能突破父页的禁止项；缺少麦克风权限时表现为点击开始没有反应。

### 12.3 限额

- 单次会话最长 **5 分钟**，到时平台主动结束会话（`end_reason=embed_time_limit`）。
- 每日额度按公开键累计，达到该键的 `daily_minutes` 后拒绝新会话；额度按 UTC 日重置，默认 60 分钟。
- 单个公开键并发 **1** 路；同一键已有未结束会话时，新的创建请求返回 `host_busy`。
- 主播必须已上线（`lifecycle=open`）且有可用引擎槽位才能创建会话。

### 12.4 常见错误

| HTTP | code | 说明 |
| --- | --- | --- |
| 401 | `invalid_embed_key` | 公开键不存在或已禁用 |
| 404 | `host_not_found` | 主播不存在或不属于该键的租户 |
| 409 | `host_not_live` | 主播未上线（`lifecycle != open`） |
| 409 | `host_busy` | 该键已有未结束会话，或租户引擎池无空槽 |
| 429 | `daily_limit_reached` | 该键今日额度已用完 |

错误体仍是 `{"error":{"code":"...","message":"..."}}`。`invalid_embed_key`、`host_not_live` 需要修正配置后重试；`host_busy`、`daily_limit_reached` 应提示访客稍后再试，不要高频重试。
