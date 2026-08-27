#!/usr/bin/env bash
set -euo pipefail

# Installer for the Shadowbroker agent quartet + Stalker's MCP tools.
#
# Usage:
#   ./install.sh              install globally (~/.config/opencode)
#   ./install.sh --local       install into the current project (.opencode)
#   ./install.sh --dry-run     show what would happen, change nothing
#   ./install.sh --local --dry-run

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCOPE="global"
DRY_RUN="false"

for arg in "$@"; do
  case "$arg" in
    --local) SCOPE="local" ;;
    --global) SCOPE="global" ;;
    --dry-run) DRY_RUN="true" ;;
    -h|--help)
      echo "Usage: $0 [--local|--global] [--dry-run]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      exit 1
      ;;
  esac
done

if [[ "$SCOPE" == "global" ]]; then
  TARGET_ROOT="$HOME/.config/opencode"
else
  TARGET_ROOT=".opencode"
fi

AGENTS_DIR="$TARGET_ROOT/agents"
CONFIG_FILE="$TARGET_ROOT/opencode.jsonc"

command -v jq >/dev/null 2>&1 || { echo "jq is required (e.g. brew install jq)" >&2; exit 1; }

echo "==> Installing to: $TARGET_ROOT ($SCOPE scope)"
[[ "$DRY_RUN" == "true" ]] && echo "-- dry run, no files will be changed --"

# 1. Copy agent definitions
echo "==> Agents:"
for f in "$SCRIPT_DIR"/agents/*.md; do
  name="$(basename "$f")"
  echo "    - $name -> $AGENTS_DIR/$name"
  if [[ "$DRY_RUN" != "true" ]]; then
    mkdir -p "$AGENTS_DIR"
    cp "$f" "$AGENTS_DIR/$name"
  fi
done

# 2. Merge MCP/tool config into opencode.jsonc (deep merge, existing keys win
#    only where the fragment doesn't touch them — fragment keys overwrite).
strip_jsonc() {
  sed -E '/^[[:space:]]*\/\//d' "$1"
}

echo "==> Config:"
if [[ -f "$CONFIG_FILE" ]]; then
  echo "    - merging into existing $CONFIG_FILE"
  EXISTING_JSON="$(strip_jsonc "$CONFIG_FILE")"
else
  echo "    - creating new $CONFIG_FILE"
  EXISTING_JSON='{"$schema": "https://opencode.ai/config.json"}'
fi

FRAGMENT_JSON="$(strip_jsonc "$SCRIPT_DIR/config/opencode.mcp.jsonc")"

MERGED="$(jq -s '.[0] * .[1]' <(echo "$EXISTING_JSON") <(echo "$FRAGMENT_JSON"))"

if [[ "$DRY_RUN" == "true" ]]; then
  echo "-- would write --"
  echo "$MERGED" | jq .
else
  mkdir -p "$TARGET_ROOT"
  echo "$MERGED" | jq . > "$CONFIG_FILE"
  echo "    - wrote $CONFIG_FILE"
fi

echo ""
echo "==> Done. Verify with: opencode agent list"
if [[ -f "$CONFIG_FILE" && "$DRY_RUN" != "true" ]]; then
  echo "    Note: merging strips existing '//' comments from $CONFIG_FILE"
  echo "    (JSONC comments aren't preserved through the jq merge)."
fi
