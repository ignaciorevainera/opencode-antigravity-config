#!/usr/bin/env bash
# Wrapper macOS/Linux: preflight + sync.sh + npm deps. Windows: use sync.ps1.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOME_DIR="${HOME:-}"
DRY_RUN=false
NO_DEPS=false
SYNC_ARGS=()

OS_NAME="$(uname -s 2>/dev/null || echo unknown)"
case "$OS_NAME" in
  CYGWIN*|MINGW*|MSYS*)
    echo "Windows detectado. En PowerShell: . .\sync.ps1 -PersistEnv -InstallDeps" >&2
    exit 1
    ;;
esac

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run|-n) DRY_RUN=true; SYNC_ARGS+=("--dry-run"); shift ;;
    --no-deps) NO_DEPS=true; shift ;;
    --home) HOME_DIR="$2"; SYNC_ARGS+=("--home" "$2"); shift 2 ;;
    -h|--help) echo "Uso: $0 [--dry-run] [--no-deps] [--home <path>]"; exit 0 ;;
    *) echo "Uso: $0 [--dry-run] [--no-deps] [--home <path>]" >&2; exit 1 ;;
  esac
done

if [ -f "$REPO/.env.local" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(printf '%s' "$line" | sed 's/^ *//;s/ *$//')"
    case "$line" in ''|'#'*) continue ;; esac
    case "$line" in *=*)
      k="$(printf '%s' "$line" | cut -d= -f1)"
      v="$(printf '%s' "$line" | cut -d= -f2-)"
      v="$(printf '%s' "$v" | sed "s/^\"//;s/\"$//;s/^'//;s/'$//")"
      if [ -z "$(printenv "$k" || true)" ]; then export "$k=$v"; fi
      ;;
    esac
  done < "$REPO/.env.local"
else
  echo "WARN: sin .env.local (cp .env.example .env.local y completa valores)." >&2
fi

MISSING=""
for v in CONTEXT7_API_KEY TESTSPRITE_API_KEY GITHUB_PAT SUPERMEMORY_TOKEN NOTION_TOKEN INVGATE_TOKEN NEON_TOKEN UNSLOTH_TOKEN OPENCODE_SERVICE_PASSWORD; do
  [ -z "$(printenv "$v" || true)" ] && MISSING="$MISSING $v"
done
[ -n "$MISSING" ] && echo "WARN: faltan vars:$MISSING (placeholders quedaran vacios)." >&2
command -v npm >/dev/null 2>&1 || echo "WARN: npm no encontrado; instala Node antes de deps." >&2
command -v rsync >/dev/null 2>&1 || echo "WARN: rsync no encontrado; sync.sh usa cp (fallback)." >&2

if [ ${#SYNC_ARGS[@]} -gt 0 ]; then
  bash "$REPO/sync.sh" "${SYNC_ARGS[@]}"
else
  bash "$REPO/sync.sh"
fi

if ! $DRY_RUN && ! $NO_DEPS && command -v npm >/dev/null 2>&1 && [ -f "$HOME_DIR/.config/opencode/package.json" ]; then
  npm --prefix "$HOME_DIR/.config/opencode" install
fi

if ! $DRY_RUN && [ ! -x "$HOME_DIR/.local/bin/browse" ]; then
  echo "WARN: falta $HOME_DIR/.local/bin/browse (binario nativo del SO, ej. arm64 en Apple Silicon)." >&2
fi

echo "Siguiente: abrir OpenCode/Antigravity, completar OAuth/MCP, /reload en OpenCode."
if [ "$OS_NAME" = "Darwin" ]; then
  echo "Persistencia macOS: exportar vars en ~/.zshrc; apps GUI no heredan shell: launchctl setenv VAR valor."
fi