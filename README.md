# agy-config

Portable Antigravity (AGY) global configuration, hooks, plugins, and skills manifest.

## Included

- `GEMINI.md`: Global agent guidelines (Herdr workflow, subagent dispatch, `PROJECT_GUIDE.md` sync, hotkey footer).
- `hooks.json.template` & `hooks/herdr-agent-state.sh`: Herdr pre-invocation hook rendered for the target `$HOME`.
- `skills/`: Local custom skills (`herdr`, `find-skills`).
- `skills.txt`: External skills installed globally via `npx skills add <spec> -g -y`.
- `install.sh`: Idempotent setup script that backs up existing non-symlink files, creates symlinks in `~/.gemini/config/`, installs plugins (`ponytail`), and installs external skills.

## Excluded (Security / Machine-Specific)

`config.json`, `mcp_config.json`, `.env`, `projects/`, and `~/.gemini/antigravity-cli/` session logs are intentionally excluded.

## Quick Setup on a New Machine

```bash
git clone <your-repo-url> ~/agy-config && ~/agy-config/install.sh
```

Or ask your coding agent directly:
> `"Clone <your-repo-url> into ~/agy-config and run ./install.sh to set up my Antigravity config."`

To link only local config/hooks/skills without reinstalling external skills/plugins:
```bash
~/agy-config/install.sh --skip-external
```

## Syncing Updates

- **Push changes from current machine**:
  ```bash
  cd ~/agy-config && git add -A && git commit -m "Update config" && git push
  ```
- **Pull updates on another machine**:
  ```bash
  cd ~/agy-config && git pull
  ```
  (Because `GEMINI.md`, `hooks/`, and `skills/` are symlinked, `git pull` updates them immediately. Re-run `./install.sh` if `hooks.json.template` or `skills.txt` changed.)
