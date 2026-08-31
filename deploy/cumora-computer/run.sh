#!/usr/bin/env bash
# Cumora BYOA computer-in-Docker — build / pair / run helper.
#
#   ./run.sh build              build the image
#   ./run.sh pair <code>        one-shot pairing against the local server
#   ./run.sh up                 start the daemon (detached, auto-restart)
#   ./run.sh logs|down|doctor   the obvious
#
# Claude Code: subscription auth via host ~/.claude (bind-mounted), traffic
# via host HTTP proxy 127.0.0.1:7891 (claude-only; override CLAUDE_PROXY=).
# Codex: API mode — export OPENAI_API_KEY before `up` (or put it in
# deploy/cumora-computer/.env as OPENAI_API_KEY=...).
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=cumora-computer
NAME=cumora-computer
VOLUME=cumora-computer-state
SERVER="${CUMORA_SERVER:-http://localhost:5181}"
[ -f .env ] && set -a && . ./.env && set +a

MOUNTS=(
  -v "$VOLUME:/home/node/.cumora"
  -v "$HOME/.claude:/home/node/.claude"
  -v "$HOME/.claude.json:/home/node/.claude.json"
)
ENVS=(
  -e "CLAUDE_PROXY=${CLAUDE_PROXY-http://127.0.0.1:7891}"
  -e "OPENAI_API_KEY=${OPENAI_API_KEY-}"
)

case "${1:-}" in
  build)  docker build -t "$IMAGE" . ;;
  pair)   [ -n "${2:-}" ] || { echo "usage: ./run.sh pair <code>"; exit 1; }
          docker run --rm -it --network host "${MOUNTS[@]}" "${ENVS[@]}" \
            "$IMAGE" --pair "$2" --server "$SERVER" ;;
  up)     docker rm -f "$NAME" 2>/dev/null || true
          docker run -d --name "$NAME" --restart unless-stopped --network host \
            "${MOUNTS[@]}" "${ENVS[@]}" "$IMAGE" --server "$SERVER"
          docker logs -f --tail 20 "$NAME" & sleep 8; kill %1 2>/dev/null || true ;;
  logs)   docker logs -f --tail 100 "$NAME" ;;
  doctor) docker run --rm -it --network host "${MOUNTS[@]}" "${ENVS[@]}" \
            "$IMAGE" doctor --server "$SERVER" ;;
  down)   docker rm -f "$NAME" ;;
  *)      echo "usage: ./run.sh build|pair <code>|up|logs|doctor|down"; exit 1 ;;
esac
