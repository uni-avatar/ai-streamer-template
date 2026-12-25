# AGENTS.md — instructions for AI coding agents

This repository is a working Next.js + PostgreSQL demo of an AI host list and embedded live calls. A customer forks it, adds one public embed key, and runs it. Keep changes small and keep that path working.

## Read first

- `llms.txt` and `docs/ai-integration.md` — concise entry point and integration guide for coding agents; `docs/api.md` is the full API contract.
- `.env.example` — the four variables. `.env` / `.env.local` are gitignored and **must never be committed**.
- `README.md` — quick start, API contract, troubleshooting.
- `lib/config.ts` — runtime env parsing. `NEXT_PUBLIC_*` is read with bracket access so the Docker image is not tied to a build-time key. Do not change this to `process.env.NEXT_PUBLIC_FOO`.
- `lib/platform.ts` — the only platform API client. It is read-only.
- `app/api/calls/route.ts` + `db/init.sql` — demo call log.

## Verify before claiming success

Docker path (recommended):

```bash
cp .env.example .env
# edit .env: NEXT_PUBLIC_EMBED_KEY=pk_live_...
docker compose up -d --build
docker compose ps
curl -sS http://localhost:3000/api/hosts | head -c 500
curl -sS http://localhost:3000/ | grep -E 'Online|Busy'
curl -sS -o /dev/null -w '%{http_code}\n' http://localhost:3000/live/<host-id>
```

Local path:

```bash
npm ci
npm run typecheck
npm run build
NEXT_PUBLIC_EMBED_KEY=... npm run start
```

Check the call iframe URL contains `/embed/h/<id>?k=<key>` and the `allow="microphone; autoplay; fullscreen"` attribute. Do not call the real platform with a guessed key; if no key is available, use a local mock:

```bash
# any process that serves: GET /v1/embed/hosts?k=test -> {"data":[...]}
NEXT_PUBLIC_API_ORIGIN=http://127.0.0.1:8099 NEXT_PUBLIC_EMBED_KEY=test npm run start
```

Expected results:

- `/` renders host names and Online/Busy badges.
- `/api/hosts` returns `{"data":[...]}`; with a bad key it returns 401 `invalid_embed_key`.
- `/live/<id>` returns 200 and embeds `{NEXT_PUBLIC_EMBED_ORIGIN}/embed/h/<id>?k=...`.
- `POST /api/calls` then `GET /api/calls` with a cookie jar returns the event; without `DATABASE_URL` both return 503 `database_not_configured` (the UI degrades, it must not crash).
- With no `NEXT_PUBLIC_EMBED_KEY`, `/` shows the setup checklist, not a blank page.

## Common errors

| Symptom | Cause / fix |
| --- | --- |
| `invalid_embed_key` / 401 | Wrong/revoked key, env not reloaded. Restart the app; test with `curl "{API_ORIGIN}/v1/embed/hosts?k={KEY}"`. |
| `409 host_busy` | Host already in a session or engine pool full. Not a bug in this repo. |
| Microphone blocked | Keep iframe `allow`; parent CSP needs `frame-src {EMBED_ORIGIN}` and `Permissions-Policy: microphone=(self "{EMBED_ORIGIN}")`. |
| Call history disabled (503) | `DATABASE_URL` unset or database unreachable. Run `db/init.sql`; compose sets the URL automatically. |
| `npm ci` fails | `.npmrc` points at npmmirror; outside China add `--registry=https://registry.npmjs.org --replace-registry-host=always`. |

## Rules

- Keep the platform integration read-only. Never add secret keys, admin calls, or write endpoints.
- The `pk_live_...` key is public by design; do not treat it as a secret, but still never commit `.env` files.
- Do not invent a different host-list contract. It is `GET /v1/embed/hosts?k=...` returning `{"data":[{id,name,language,status,cover_url}]}`.
- Keep `output: "standalone"` and the non-root Docker runtime intact.
- Code comments and commit messages in English. README may keep bilingual sections.
- After changes: `npm run typecheck && npm run build`, then the curl checks above.
