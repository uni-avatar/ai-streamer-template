# Anivo integration guide for AI coding agents

Integrate Anivo's hosted real-time avatar calls into an existing project or start from this repository. Do not implement RTC, ASR, LLM, or TTS yourself, and do not invent platform URLs or payloads.

## 1. Choose the path

- Existing website: embed a call with the official loader (`mode="bubble"` or `mode="inline"`) or a plain iframe.
- Standalone H5 + PostgreSQL example: fork or clone this repository.
- Android: use the native / WebView demo under `mobile/` and the notes in `README.md`.

## 2. Web embed

Ask the user for a host ID and `pk_live_...` public key from **Console → Quickstart**.

Add the loader once, then place the widget:

```html
<script src="https://anivo.live/dh-live.v1.js" defer></script>
<dh-live host="HOST_ID" key="pk_live_..." mode="bubble"></dh-live>
```

For a fixed inline area use `mode="inline" height="640px"`. The plain iframe form is:

```html
<iframe src="https://anivo.live/embed/h/HOST_ID?k=pk_live_..."
        allow="microphone; autoplay; fullscreen"
        style="width:360px;height:640px;border:0"></iframe>
```

- `pk_live_...` is a public key and may appear in client code.
- Never put a tenant API key in browser code or commit `.env` files.
- Serve the page over HTTPS and allow microphone access.
- The iframe needs `allow="microphone; autoplay; fullscreen"`. If the host page uses CSP or Permissions Policy, allow the embed origin in `script-src`, `frame-src`, `connect-src`, and `microphone`.
- The loader dispatches `dh:ready`, `dh:started`, `dh:ended`, `dh:error`, and `dh:close` events on `window`.

## 3. Standalone template

```bash
git clone https://github.com/uni-avatar/ai-streamer-template.git
cd ai-streamer-template
cp .env.example .env
```

Set `NEXT_PUBLIC_EMBED_KEY`, `NEXT_PUBLIC_API_ORIGIN`, and `NEXT_PUBLIC_EMBED_ORIGIN` in `.env`, then:

```bash
docker compose up -d --build
docker compose ps
```

The demo exposes a host list at `/`, proxies the read-only platform catalogue at `/api/hosts`, embeds calls at `/live/<host-id>`, and optionally records call events in PostgreSQL. Without `DATABASE_URL` the call UI still works and call history returns 503.

## 4. Verify

- `/` renders host names with Online/Busy status.
- `/api/hosts` returns `{"data":[...]}`; an invalid key returns 401 `invalid_embed_key`.
- `/live/<host-id>` returns 200 and its iframe URL contains `/embed/h/<host-id>?k=<key>`.
- Microphone permission is requested only after the visitor starts a call.
- No tenant API key, secret, or `.env` content is present in the client bundle.

## 5. Reference

- [Full API reference](api.md)
- [README](../README.md)
- [Repository agent instructions](../AGENTS.md)
