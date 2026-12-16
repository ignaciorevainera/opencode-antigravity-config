#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=false
INSTALL_DEPS=true
DELETE_ENV_FILE=false
HOME_DIR="${HOME}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run|-n) DRY_RUN=true; shift ;;
    --no-install-deps) INSTALL_DEPS=false; shift ;;
    --install-deps) INSTALL_DEPS=true; shift ;;
    --delete-env-file) DELETE_ENV_FILE=true; shift ;;
    --home) HOME_DIR="$2"; shift 2 ;;
    *) echo "Uso: $0 [--dry-run] [--no-install-deps] [--home <path>]"; exit 1 ;;
  esac
done

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -f "$REPO/.env.local" ]]; then
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -z "$line" || "$line" == \#* ]] && continue
    if [[ "$line" =~ ^([^=]+)=(.*)$ ]]; then
      k="${BASH_REMATCH[1]}"
      v="${BASH_REMATCH[2]}"
      v="${v#\"}" ; v="${v%\"}"
      v="${v#\'}" ; v="${v%\'}"
      if [[ -z "${!k:-}" ]]; then
        export "$k=$v"
      fi
    fi
  done < "$REPO/.env.local"
fi

if $DELETE_ENV_FILE && [[ -f "$REPO/.env.local" ]]; then
  if $DRY_RUN; then echo "[dry-run] rm $REPO/.env.local"; else rm -f "$REPO/.env.local"; fi
fi

sync_dir() {
  local src="$1" dst="$2"
  [[ -d "$src" ]] || return 0
  if $DRY_RUN; then
    echo "[dry-run] sync $src -> $dst"
    return 0
  fi
  mkdir -p "$dst"
  local manifest="$dst/.synced-manifest" ignore_file="$REPO/.syncignore"
  local -a ignore=() previous=() names=()
  local line name old
  if [[ -f "$ignore_file" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%$'\r'}"
      [[ -z "$line" || "$line" == \#* ]] && continue
      ignore+=("$line")
    done < "$ignore_file"
  fi
  if [[ -f "$manifest" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%$'\r'}"
      [[ -n "$line" ]] && previous+=("$line")
    done < "$manifest"
  fi
  shopt -s dotglob nullglob
  for path in "$src"/*; do
    name="$(basename "$path")"
    names+=("$name")
    [[ " ${ignore[*]-} " == *" $name "* ]] && continue
    if [[ -d "$path" ]]; then
      if command -v rsync >/dev/null 2>&1; then
        rsync -a --delete --exclude='node_modules' --exclude='.git' --exclude='auth.json' --exclude='*.gif' "$path/" "$dst/$name/"
      else
        mkdir -p "$dst/$name" && cp -r "$path/." "$dst/$name/"
      fi
    else
      cp "$path" "$dst/$name"
    fi
  done
  shopt -u dotglob nullglob
  for old in "${previous[@]-}"; do
    [[ -z "$old" ]] && continue
    if [[ " ${names[*]-} " != *" $old "* && " ${ignore[*]-} " != *" $old "* ]]; then
      rm -rf "${dst:?}/$old"
    fi
  done
  : > "$manifest"
  for name in "${names[@]-}"; do
    [[ " ${ignore[*]-} " == *" $name "* ]] || echo "$name" >> "$manifest"
  done
}

# 1. Skills -> 7 roots
for root in \
  "$HOME_DIR/.agents/skills" \
  "$HOME_DIR/.config/opencode/skills" \
  "$HOME_DIR/.dsh/skills" \
  "$HOME_DIR/.gemini/config/skills" \
  "$HOME_DIR/.gemini/antigravity/skills" \
  "$HOME_DIR/.gemini/antigravity-cli/skills" \
  "$HOME_DIR/.claude/skills"; do
  sync_dir "$REPO/skills" "$root"
done

# 2. OpenCode
OC="$HOME_DIR/.config/opencode"
mkdir -p "$OC"

for v in CONTEXT7_API_KEY TESTSPRITE_API_KEY OPENCODE_SERVICE_PASSWORD NEON_TOKEN UNSLOTH_TOKEN; do
  if [[ -z "${!v:-}" ]]; then
    echo "WARN: OpenCode: falta $v; el placeholder quedará vacío." >&2
  fi
done

if [[ ! -f "$OC/opencode.json" ]]; then
  oc_json="$(cat "$REPO/opencode/opencode.example.json")"
  oc_json="${oc_json//__BROWSE_BIN__/$HOME_DIR/.local/bin/browse}"
  if $DRY_RUN; then
    echo "[dry-run] generaría $OC/opencode.json"
  else
    printf '%s' "$oc_json" > "$OC/opencode.json"
  fi
fi
[[ -f "$OC/service.json" ]] || cp "$REPO/opencode/service.example.json" "$OC/service.json"

for f in cli.json tui.json dcp.jsonc AGENTS.md package.json package-lock.json; do
  [[ -f "$REPO/opencode/$f" ]] && cp "$REPO/opencode/$f" "$OC/$f"
done
sync_dir "$REPO/opencode/agents" "$OC/agents"
sync_dir "$REPO/opencode/agents" "$HOME_DIR/.claude/agents"
sync_dir "$REPO/opencode/commands" "$OC/commands"
sync_dir "$REPO/opencode/plugins" "$OC/plugins"

# 3. Antigravity
AG="$HOME_DIR/.gemini/config"
mkdir -p "$AG"

[[ -f "$REPO/opencode/AGENTS.md" ]] && cp "$REPO/opencode/AGENTS.md" "$HOME_DIR/.gemini/GEMINI.md"
[[ -f "$REPO/antigravity/config.json" ]] && cp "$REPO/antigravity/config.json" "$AG/config.json"

MCP_EX="$REPO/antigravity/mcp_config.example.json"
if [[ ! -f "$AG/mcp_config.json" && -f "$MCP_EX" ]]; then
  content="$(cat "$MCP_EX")"
  for v in CONTEXT7_API_KEY TESTSPRITE_API_KEY SUPERMEMORY_TOKEN NOTION_TOKEN INVGATE_TOKEN NEON_TOKEN UNSLOTH_TOKEN; do
    val="${!v:-}"
    if [[ -n "$val" ]]; then
      content="${content//__${v}__/$val}"
    else
      echo "WARN: Antigravity: falta $v; su placeholder quedará sin reemplazar en mcp_config.json." >&2
    fi
  done
  if $DRY_RUN; then
    echo "[dry-run] generaría $AG/mcp_config.json"
  else
    printf '%s' "$content" > "$AG/mcp_config.json"
    echo "Generado $AG/mcp_config.json"
  fi
fi

# Gemini CLI settings: seed only when missing; ${VAR} templates expand at runtime.
if [[ ! -f "$HOME_DIR/.gemini/settings.json" && -f "$REPO/antigravity/gemini-settings.example.json" ]]; then
  if $DRY_RUN; then
    echo "[dry-run] generaría $HOME_DIR/.gemini/settings.json"
  else
    cp "$REPO/antigravity/gemini-settings.example.json" "$HOME_DIR/.gemini/settings.json"
    echo "Generado $HOME_DIR/.gemini/settings.json"
  fi
fi

sync_dir "$REPO/antigravity/plugins" "$AG/plugins"

if $INSTALL_DEPS; then
  if $DRY_RUN; then
    echo "[dry-run] npm --prefix $HOME_DIR/.config/opencode install"
  else
    npm --prefix "$HOME_DIR/.config/opencode" install
  fi
  for d in "$HOME_DIR/.gemini/config/plugins"/*/; do
    [[ -f "$d/package.json" ]] || continue
    if $DRY_RUN; then
      echo "[dry-run] npm --prefix $d install"
    else
      npm --prefix "$d" install
    fi
  done
fi

echo "Sync completado."
