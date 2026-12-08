# AI Streamer Template

A complete, runnable example of an **AI host list + embedded real-time call**, built with Next.js App Router, PostgreSQL, and the [uni-avatar](https://github.com/uni-avatar) embed platform. MIT licensed.

Clone it, set one public embed key, and you have a working site: browse AI hosts, open a live call, and see your call history.

![Host list](docs/screenshot-hosts.svg)
![Live call](docs/screenshot-call.svg)

> The images above are placeholders. Replace `docs/screenshot-hosts.svg` and `docs/screenshot-call.svg` with real screenshots after your first run.

---

## 中文快速开始（3 分钟）

```bash
cp .env.example .env
# 编辑 .env，把 NEXT_PUBLIC_EMBED_KEY 换成平台「快速开始」页的 pk_live_...
docker compose up -d --build
```

打开 <http://localhost:3000>。`app` 与 PostgreSQL 由 compose 一起启动，`db/init.sql` 会自动建表，「最近的通话」立即可用。

没有 Docker？`npm ci && cp .env.example .env.local && npm run dev` 也能跑；不配置 `DATABASE_URL` 时页面照常工作，只是通话历史显示为未启用。详见下方 [Local development](#local-development)。

---

## What this template demonstrates

- **Server-rendered host list** — the Next.js server calls `GET {API_ORIGIN}/v1/embed/hosts?k={KEY}`; the browser never chooses the upstream URL.
- **Cover normalization** — relative `cover_url` values are resolved against the API origin; broken or missing covers fall back to a gradient with initials.
- **Embedded call page** — `/live/[id]` loads `{EMBED_ORIGIN}/embed/h/{id}?k={KEY}` in an iframe with `allow="microphone; autoplay; fullscreen"`.
- **Call lifecycle UI** — listens for `dh:started` / `dh:ended` / `dh:error` `postMessage` events and shows Connecting / Live / Ended / Error.
- **Anonymous visitor cookie** — an httpOnly `visitor_id` UUID scopes the demo call log to one browser.
- **PostgreSQL call log** — `POST /api/calls` records started/ended/error events; `GET /api/calls` returns the last 20 for the current visitor.
- **Production packaging** — multi-stage Dockerfile with Next.js standalone output, non-root runtime, `postgres:16-alpine` with a healthcheck and an init script.
- **Graceful configuration errors** — missing env vars show a setup checklist instead of a blank page.

### What it deliberately does **not** do

- No account management, no admin API, no write access to the platform.
- No platform secret keys. The embed key (`pk_live_...`) is publishable and can only start embed sessions.
- No auth system. The visitor cookie is a random demo identifier, not a login.

---

## Architecture

```text
Browser
  │
  ├── GET /                     Next.js server component ──► GET {API_ORIGIN}/v1/embed/hosts?k={KEY}
  │      └── GET /api/calls     Route Handler ──► PostgreSQL (last 20 events, visitor cookie)
  │
  └── GET /live/[id]            Next.js server component ──► host name lookup
         └── iframe ──────────► {EMBED_ORIGIN}/embed/h/{id}?k={KEY}
                │  postMessage: dh:started / dh:ended / dh:error
                └── POST /api/calls ──► PostgreSQL
```

The platform API contract used here:

```http
GET /v1/embed/hosts?k=pk_live_...
200 {"data":[{"id":"aria","name":"Aria","language":"English","status":"online","cover_url":"/uploads/aria.jpg"}]}
401 {"error":"invalid_embed_key"}
```

`status` is rendered as **Online** or **Busy**; other values are shown capitalized.

---

## Quick start (English)

### 1. Prerequisites

- Docker with Compose v2, **or** Node.js 20.9+ and a PostgreSQL 14+ database.
- A public embed key from the platform **Quick start** page (`pk_live_...`).

### 2. Configure

```bash
git clone git@github.com:uni-avatar/ai-streamer-template.git
cd ai-streamer-template
cp .env.example .env
```

Edit `.env`:

```dotenv
NEXT_PUBLIC_EMBED_KEY=pk_live_your_key
NEXT_PUBLIC_API_ORIGIN=https://api.dvideo.store
NEXT_PUBLIC_EMBED_ORIGIN=https://anivo.live
```

### 3. Run

```bash
docker compose up -d --build
docker compose ps          # app should become healthy
open http://localhost:3000 # or curl http://localhost:3000/api/hosts
```

That is the whole loop. Compose starts PostgreSQL, runs `db/init.sql`, starts the app, and wires `DATABASE_URL` automatically.

### Env vars

| Variable | Required | Default | Purpose |
| --- | --- | --- | --- |
| `NEXT_PUBLIC_EMBED_KEY` | yes | — | Public `pk_live_...` key used for the host list and call iframe. |
| `NEXT_PUBLIC_API_ORIGIN` | no | `https://api.dvideo.store` | Platform API origin, server-side only. No trailing slash. |
| `NEXT_PUBLIC_EMBED_ORIGIN` | no | `https://anivo.live` | Embedded call page origin. No trailing slash. |
| `DATABASE_URL` | no | — | PostgreSQL connection string for the demo call log. Compose sets it. |

`NEXT_PUBLIC_*` keeps the conventional name because these values are safe to publish. Unlike a stock Next.js app, this template reads them **at runtime** with bracket access, so one Docker image works with any key and you do not need to rebuild after changing `.env`.

Optional compose variables: `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` (defaults `ai_streamer` / `ai_streamer` / `ai_streamer`).

---

## Local development

```bash
npm ci
cp .env.example .env.local     # set NEXT_PUBLIC_EMBED_KEY
npm run dev                    # http://localhost:3000
```

To enable the call log locally, start PostgreSQL and point `DATABASE_URL` at it:

```bash
docker run --rm -d --name ai-streamer-pg \
  -p 5432:5432 \
  -e POSTGRES_USER=ai_streamer \
  -e POSTGRES_PASSWORD=ai_streamer \
  -e POSTGRES_DB=ai_streamer \
  -v "$PWD/db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro" \
  postgres:16-alpine
```

Then set `DATABASE_URL=postgres://ai_streamer:ai_streamer@localhost:5432/ai_streamer` in `.env.local` and restart.

Useful checks:

```bash
npm run typecheck
npm run build
curl -s http://localhost:3000/api/hosts
curl -s http://localhost:3000/ | grep -o 'Aria'   # any host name from your account
```

> The `.npmrc` points at `registry.npmmirror.com` for fast installs in China, and the lockfile resolves to that CDN. Outside China, install from npmjs instead:
> `npm ci --registry=https://registry.npmjs.org --replace-registry-host=always`.

---

## Deploy on Vercel + external PostgreSQL

The app is a standard Next.js app; Vercel runs it with the Node.js runtime.

1. **Create a database** (Neon, Supabase, RDS, …). Copy its connection string and, for most hosted providers, append `?sslmode=require`.
2. **Create the schema**:
   ```bash
   psql "$DATABASE_URL" -f db/init.sql
   ```
   (Or paste `db/init.sql` into the provider's SQL editor.)
3. **Import the repo into Vercel** and set environment variables:
   - `NEXT_PUBLIC_EMBED_KEY`
   - `NEXT_PUBLIC_API_ORIGIN` (optional; defaults to production)
   - `NEXT_PUBLIC_EMBED_ORIGIN` (optional)
   - `DATABASE_URL` (required for call history; without it the page still works)
4. **Deploy**, then open the deployment URL. No build-time env is required — values are read per request.

Notes:

- The visitor cookie is `secure` when `NODE_ENV=production`, so serve the site over HTTPS.
- On serverless, each instance keeps a small `pg` pool (`max: 5`). For high traffic, use a pooled connection string (Neon pooler, Supabase port `6543`).
- `db/init.sql` only needs to run once. The Docker image does not run migrations at startup.

---

## API routes

### `GET /api/hosts`

Server-side proxy for the platform host list. The browser cannot change the upstream origin.

```json
{ "data": [ { "id": "aria", "name": "Aria", "language": "English", "status": "online", "cover_url": "https://api.dvideo.store/uploads/aria.jpg" } ] }
```

Errors mirror the platform failure:

| HTTP | `error` | Meaning |
| --- | --- | --- |
| 401 | `invalid_embed_key` | Key rejected by the platform |
| 502 | `platform_unreachable` / `platform_error` / `invalid_response` | Upstream network or payload problem |
| 500 | `missing_embed_key` | `NEXT_PUBLIC_EMBED_KEY` is not set |

### `POST /api/calls`

```json
{ "host_id": "aria", "event": "started" }
```

`event` must be `started`, `ended`, or `error`. Returns `201 {"ok":true,"id":"...","at":"..."}`. Sets the httpOnly `visitor_id` cookie if missing.

### `GET /api/calls`

Returns the current visitor's last 20 events:

```json
{ "data": [ { "id": "42", "host_id": "aria", "event": "started", "at": "2026-12-08T12:00:00.000Z" } ] }
```

Returns `{ "data": [] }` when the visitor cookie is absent, and `503 {"error":"database_not_configured"}` when `DATABASE_URL` is unset.

---

## Database

`db/init.sql`:

| Table | Columns |
| --- | --- |
| `visitors` | `id uuid primary key`, `created_at timestamptz default now()` |
| `call_events` | `id bigint identity primary key`, `visitor_id uuid references visitors`, `host_id text`, `event text check (started/ended/error)`, `at timestamptz default now()` |

Index: `call_events (visitor_id, at desc)`.

The visitor id is a random UUID stored in an httpOnly, SameSite=Lax cookie for one year. It is not an authentication token and contains no personal data.

---

## Embed protocol

```tsx
<iframe
  src={`${EMBED_ORIGIN}/embed/h/${id}?k=${key}`}
  allow="microphone; autoplay; fullscreen"
  allowFullScreen
/>
```

The embedded page posts lifecycle events to the parent window:

| Event | Meaning |
| --- | --- |
| `dh:started` | The call is connected |
| `dh:ended` | The call ended normally |
| `dh:error` | The call failed (for example `host_busy`) |

This template accepts both `"dh:started"` strings and `{type:"dh:started"}` objects, and ignores messages from any origin other than `NEXT_PUBLIC_EMBED_ORIGIN`. The events are also written to the local call log.

If a host is already in a call, the platform embed page reports an error (HTTP `409 host_busy` when creating the session); the header status pill switches to **Call error** and the message is shown below the frame.

---

## Troubleshooting

### `401 invalid_embed_key`

- The key is wrong, revoked, or from another environment. Copy it again from the platform Quick start page.
- Restart the process after editing `.env` / `.env.local` (`docker compose up -d --force-recreate app`).
- Test upstream directly:
  ```bash
  curl -i "https://api.dvideo.store/v1/embed/hosts?k=pk_live_..."
  ```
- If the list works in curl but not in the app, check the server logs for the `invalid_embed_key` code and confirm the container received the variable (`docker compose exec app printenv NEXT_PUBLIC_EMBED_KEY`).

### `409 host_busy`

- Another visitor is already talking to that host, or the platform's engine pool is full. One engine slot serves one session.
- Wait for the current call to end, pick another host, or add engine capacity in the platform console.
- The list intentionally still shows busy hosts; opening one surfaces the platform error instead of hiding it.

### Microphone blocked / CSP / Permissions-Policy

- The iframe needs the `allow="microphone; autoplay; fullscreen"` attribute that this template sets. If you change the iframe, keep it.
- If **this site** is embedded in another page (WebView, partner portal), that outer page needs a delegated policy:
  ```http
  Permissions-Policy: microphone=(self "https://anivo.live")
  Content-Security-Policy: frame-src https://anivo.live; child-src https://anivo.live
  ```
- A parent page that sends `Permissions-Policy: microphone=()` disables the microphone for every iframe, including this one.
- Reverse proxies must not strip `allow`-related headers or replace the response with an HTML error page.
- Autoplay: browsers may require a user gesture before audio. Click the page/play control if the callee video starts muted.

### Host list loads but covers are broken

`cover_url` may be relative. The server resolves it against `NEXT_PUBLIC_API_ORIGIN`; images that 404 fall back to a gradient with the host's initials. Check that the API origin serves the file and that the browser can reach it (CORS is not required for `<img>`).

### `database_not_configured` / connection refused

- This is non-fatal: pages still work, call history shows a hint.
- Compose path: `docker compose ps` should show `db` healthy; `docker compose logs db`.
- The init script only runs when the volume is empty. To reset the demo database:
  ```bash
  docker compose down -v   # deletes the pgdata volume
  docker compose up -d
  ```
- Hosted Postgres usually needs `?sslmode=require` (or the provider's pooled URL).

### `npm ci` is slow or fails behind a proxy

- `.npmrc` uses `registry.npmmirror.com`. Outside China:
  `npm ci --registry=https://registry.npmjs.org --replace-registry-host=always`.
- Behind a proxy, set `HTTPS_PROXY` / `HTTP_PROXY` for npm and Docker.

### Missing env page instead of the host list

The page lists exactly which variable is missing. For Docker, values come from `.env` next to `docker-compose.yml`; for `npm run dev`, use `.env.local`. Restart after editing.

---

## Project structure

```text
app/
  page.tsx                 Host list (server component)
  live/[id]/page.tsx       Call page (looks up host name, builds iframe URL)
  api/hosts/route.ts       Server-side proxy for the platform host list
  api/calls/route.ts       Visitor-scoped call log (GET / POST)
  layout.tsx, globals.css  Shell and styles
components/
  host-card.tsx, host-cover.tsx
  recent-calls.tsx         Client-side call history
  call-room.tsx            Iframe, postMessage listener, status UI
  config-notice.tsx        Missing-env checklist
lib/
  config.ts                Runtime env parsing and defaults
  platform.ts              Platform embed API client
  db.ts                    pg pool singleton
  visitor.ts               httpOnly visitor cookie
db/init.sql                Schema, auto-run by Docker Compose
Dockerfile                 Multi-stage standalone build, non-root
docker-compose.yml         app + postgres:16-alpine
```

---

## Security notes

- Use only the publishable `pk_live_...` embed key. Never put platform management keys, API secrets, or database superuser credentials in this app.
- The app only calls the read-only embed endpoints; it cannot create or manage hosts.
- The embed key appears in the iframe URL and page HTML by design. Treat it as public.
- Call history is scoped by a random httpOnly cookie. It is a demo feature, not an authorization boundary.
- Run behind HTTPS in production so the visitor cookie is sent securely.

## License

MIT © 2026 uni-avatar. See [LICENSE](LICENSE).
