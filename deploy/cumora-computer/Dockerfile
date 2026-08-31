# Cumora BYOA Computer — containerized `cumora agent computer` daemon.
#
# Engines baked in:
#   - Claude Code  : subscription auth via the HOST's ~/.claude credentials
#                    (bind-mount), traffic routed through the host's HTTP
#                    proxy on 127.0.0.1:7891 (claude-only wrapper below).
#   - Codex        : API-key auth — pass OPENAI_API_KEY at `docker run`.
#
# Build:  docker build -t cumora-computer deploy/cumora-computer
# Pair :  see deploy/cumora-computer/run.sh
FROM node:22-slim

RUN apt-get update \
  && apt-get install -y --no-install-recommends git ca-certificates curl procps ripgrep \
       # required by the BYOA secure-default sandbox (fail-closed since v0.10):
       bubblewrap socat \
  && rm -rf /var/lib/apt/lists/*

ARG CLAUDE_CODE_PKG=@anthropic-ai/claude-code@latest
ARG CODEX_PKG=@openai/codex@latest
ARG CUMORA_PKG=cumora@latest
RUN npm install -g "$CLAUDE_CODE_PKG" "$CODEX_PKG" "$CUMORA_PKG" \
  && npm cache clean --force

# npm-as-root skips the platform-native optionalDependency that carries the
# actual claude binary — install it explicitly (same version) or `claude`
# exits with "native binary not installed".
RUN V=$(node -p "require('/usr/local/lib/node_modules/@anthropic-ai/claude-code/package.json').version") \
  && npm install -g "@anthropic-ai/claude-code-linux-x64@$V" \
  && npm cache clean --force \
  # materialize the native binary into the package dir (postinstall step)
  && node /usr/local/lib/node_modules/@anthropic-ai/claude-code/install.cjs \
  # verify as non-root: the claude launcher refuses to run as root
  && su node -c "claude --version"

# Route ONLY Claude Code through the host proxy (default 127.0.0.1:7891,
# reachable because the container runs with --network host). Codex and the
# daemon itself talk directly. Override at runtime with -e CLAUDE_PROXY=...
# or disable with -e CLAUDE_PROXY= (empty).
RUN mv /usr/local/bin/claude /usr/local/bin/claude-unproxied \
  && printf '%s\n' \
    '#!/bin/sh' \
    ': "${CLAUDE_PROXY=http://127.0.0.1:7891}"' \
    'if [ -n "$CLAUDE_PROXY" ]; then' \
    '  export HTTP_PROXY="$CLAUDE_PROXY" HTTPS_PROXY="$CLAUDE_PROXY"' \
    '  export NO_PROXY="localhost,127.0.0.1${NO_PROXY:+,$NO_PROXY}"' \
    'fi' \
    'exec /usr/local/bin/claude-unproxied "$@"' \
    > /usr/local/bin/claude \
  && chmod +x /usr/local/bin/claude

# Run as the node user (uid 1000 = host user) so the bind-mounted ~/.claude
# credentials keep host ownership when Claude Code refreshes its OAuth token.
# Pre-create the state dir so the named volume inherits node ownership.
RUN mkdir -p /home/node/.cumora && chown node:node /home/node/.cumora
USER node
ENV HOME=/home/node
WORKDIR /home/node

# Daemon state (pairing credential, agent homes, engine session ids) lives in
# ~/.cumora — persist it with a volume or agents lose memory across restarts.
VOLUME ["/home/node/.cumora"]

ENTRYPOINT ["cumora", "agent", "computer"]
