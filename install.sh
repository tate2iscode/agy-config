#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${HOME}/.gemini/config"
SKIP_EXTERNAL=false

for arg in "$@"; do
  case "$arg" in
    --skip-external)
      SKIP_EXTERNAL=true
      ;;
    -h|--help)
      echo "Usage: $0 [--skip-external]"
      echo "  --skip-external  Link local config/hooks/skills only; skip external skills and plugins."
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

TS="$(date +%Y%m%d%H%M%S)"

backup_if_needed() {
  local target="$1"
  if [[ -L "$target" ]]; then
    return 0
  fi
  if [[ -e "$target" ]]; then
    local backup="${target}.bak.${TS}"
    echo "[backup] $target -> $backup"
    mv "$target" "$backup"
  fi
}

link_item() {
  local src="$1"
  local dst="$2"
  backup_if_needed "$dst"
  ln -sfn "$src" "$dst"
  echo "[link] $dst -> $src"
}

mkdir -p "$CONFIG_DIR" "$CONFIG_DIR/hooks" "$CONFIG_DIR/skills" "$CONFIG_DIR/plugins"

# 1. Global guidelines
link_item "$REPO_DIR/GEMINI.md" "$CONFIG_DIR/GEMINI.md"

# 2. Hooks
chmod +x "$REPO_DIR/hooks/herdr-agent-state.sh"
link_item "$REPO_DIR/hooks/herdr-agent-state.sh" "$CONFIG_DIR/hooks/herdr-agent-state.sh"

# Render hooks.json with current $HOME
if [[ -f "$CONFIG_DIR/hooks.json" && ! -L "$CONFIG_DIR/hooks.json" ]]; then
  backup_if_needed "$CONFIG_DIR/hooks.json"
fi
sed "s|__HOME__|${HOME}|g" "$REPO_DIR/hooks.json.template" > "$CONFIG_DIR/hooks.json"
echo "[render] $CONFIG_DIR/hooks.json"

# 3. Local custom skills
for skill_dir in "$REPO_DIR"/skills/*; do
  [[ -d "$skill_dir" ]] || continue
  skill_name="$(basename "$skill_dir")"
  link_item "$skill_dir" "$CONFIG_DIR/skills/$skill_name"
done

if [[ "$SKIP_EXTERNAL" == true ]]; then
  echo "[done] Local config linked (--skip-external)."
  exit 0
fi

# 4. Plugins (ponytail)
PONYTAIL_DIR="$CONFIG_DIR/plugins/ponytail"
if [[ -d "$PONYTAIL_DIR/.git" ]]; then
  echo "[update] ponytail plugin"
  git -C "$PONYTAIL_DIR" pull --ff-only || echo "[warn] Could not fast-forward ponytail plugin" >&2
elif [[ -e "$PONYTAIL_DIR" ]]; then
  echo "[skip] $PONYTAIL_DIR exists and is not a git repo"
else
  echo "[clone] ponytail plugin"
  git clone https://github.com/DietrichGebert/ponytail.git "$PONYTAIL_DIR"
fi

# 5. External skills via npx skills add
if ! command -v npx >/dev/null 2>&1; then
  echo "[warn] npx not found. Install Node.js/npm and re-run to install external skills from skills.txt." >&2
else
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"
    line="$(echo "$line" | xargs)"
    [[ -z "$line" ]] && continue
    echo "[skill] Installing $line"
    npx -y skills add "$line" -g -y
  done < "$REPO_DIR/skills.txt"
fi

echo "[done] Antigravity environment setup complete."
