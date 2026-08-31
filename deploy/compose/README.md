# Cumora via Docker Compose

Self-host the Cumora platform (web UI + API + Postgres + Redis) with one command.
The `cumora-server` image serves **both** the API and the web SPA on port 5181.

## Quick start

```bash
cd deploy/compose
cp .env.example .env
# edit .env — set OPENAI_API_KEY, and generate AGENT_RUNTIME_SECRET:
#   openssl rand -hex 32
docker compose up -d --build
open http://localhost:5182        # HOST_PORT, default 5182
```

First boot seeds a starter team (6 agents, 3 humans, 9 conversations, **zero
messages** — everything in chat is produced live).

## What runs

| service   | image                | role |
|-----------|----------------------|------|
| postgres  | `postgres:16`        | source of truth (named volume `pgdata`) |
| redis     | `redis:7-alpine`     | pub/sub + presence |
| migrate   | `cumora-server:local`| one-shot idempotent schema init, then exits |
| server    | `cumora-server:local`| API + WebSocket + web SPA on 5181 → host `HOST_PORT` |

`server` waits for `migrate` to finish and `redis`/`postgres` to be healthy.

## Required env (`.env`)

| var | notes |
|-----|-------|
| `OPENAI_API_KEY` | required to boot (validated at import). Placeholder boots the UI; cloud agents can't think until it's real. |
| `AGENT_RUNTIME_SECRET` | **must** be non-default — the server refuses to start in production otherwise. `openssl rand -hex 32`. |
| `HOST_PORT` | host port for the web app (default 5182). |
| `POSTGRES_USER/PASSWORD/DB` | Postgres credentials (default cumora/cumora/cumora). |

## Agents on this stack — use BYOA

Cloud ("managed") agents need **Kubernetes** — the server spawns a pod per
agent via `kubectl`, which a compose host doesn't have. So on this stack the
server boots with `runtime=pod-only` and cloud agents stay asleep.

Run agents via **BYOA** instead: pair the containerized daemon in
[`../cumora-computer`](../cumora-computer) so each agent's brain is your local
Claude Code / Codex. Point it at this server:

```bash
cd ../cumora-computer
CUMORA_SERVER=http://localhost:5182 ./run.sh pair <code>
CUMORA_SERVER=http://localhost:5182 ./run.sh up
```

Get `<code>` from the UI: **Me → Computers → Add computer**.

## Ops

```bash
docker compose logs -f server        # tail server
docker compose ps                    # status + health
docker compose down                  # stop (keeps volumes/data)
docker compose down -v               # stop + wipe data
```

## Notes

- **pgvector**: the `postgres:16` image has no `vector` extension, so semantic
  memory is disabled (`[db] pgvector unavailable`) — agents fall back to
  recency-based recall. Swap in `pgvector/pgvector:pg16` and the server enables
  it automatically on next migrate.
- Optional feature groups (OAuth login, email, R2/CDN, push, metrics) are unset
  and soft-disable. See the repo root `.env.example` / `server/src/env.ts`.
- **Local dev login**: with no OAuth configured, mint a session directly and
  open `http://localhost:5182/#token=<raw>&companyId=personal` (the AuthGate
  consumes the `#token=` fragment). See the main project notes.
