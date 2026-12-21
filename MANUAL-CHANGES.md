# Manual changes

Everything done on this PC **outside** the Nix config: files created or
edited by hand, settings clicked in an app, things installed with another
tool. A reinstall loses all of it, so it is written down here to be moved
into the config later, or knowingly left out.

AI assistants add an entry for every such change, anywhere on the PC, not
only in this repo (rule in `CLAUDE.md` and `~/.claude/CLAUDE.md`).

**This file is public.** Never put passwords, tokens or other secrets here:
write *where* a secret lives, not what it is. Private files belong in the
Tresor (`modules/home/tresor.nix`).

Format, newest on top:

```markdown
## YYYY-MM-DD — Short title

- **Where:** exact paths, app and setting, or command that was run
- **What:** what was changed, in plain words
- **Why:** what it is for
- **Status:** open | in the config since YYYY-MM-DD (`file.nix`) | left out on purpose (reason)
- **By:** Claude (model name) | owner
```

When something gets moved into the config, update its **Status** instead of
deleting the entry.

<!-- entries -->

## 2026-12-21 — nix.ossevorth.cc redirect in Cloudflare

- **Where:** Cloudflare dashboard, domain `ossevorth.cc`: DNS record
  `nix` (AAAA `100::`, proxied) and Rules -> Redirect Rules -> rule `nix`
  (Hostname equals `nix.ossevorth.cc`, static 301 to
  `https://raw.githubusercontent.com/DaemonSimon/nixos/main/scripts/einrichtung.sh`)
- **What:** Makes `curl -L nix.ossevorth.cc | sudo bash` start the fresh
  install. `100::` is a placeholder address, no server behind it.
- **Why:** The raw GitHub URL is too long to type on a USB stick.
- **Status:** left out on purpose (lives in Cloudflare, not on this PC).
  If the repo, branch or script path changes, update the rule's URL.
- **By:** owner, guided by Claude (Opus 5.5)

## 2026-12-21 — Global rules file for Claude

- **Where:** `~/.claude/CLAUDE.md`
- **What:** Tells every Claude session on this PC, in any folder, to log
  changes outside the config in this file.
- **Why:** The rule in `/etc/nixos/CLAUDE.md` is only read by sessions that
  work inside this repo.
- **Status:** open. Could become `home.file.".claude/CLAUDE.md"` in the
  config, but that makes it read-only for Claude Code's own memory edits.
- **By:** Claude (Opus 5.5)

## 2026-12-21 — Bluetooth scripts and mouse watcher in ~/.local/bin

- **Where:** `~/.local/bin/bt-connect-priority.sh`, `~/.local/bin/naga-reconnect.sh`,
  `~/.config/systemd/user/naga-reconnect.service` (+ its link in `default.target.wants/`)
- **What:** SUPER+Insert script and a user service that reconnects the mouse.
- **Why:** Mouse and hearing aid over Bluetooth.
- **Status:** in the config since 2026-12-21 (`modules/home/bluetooth.nix`).
  The old unit and its `default.target.wants/` link were renamed to `.bak`
  on 2026-12-21 (they blocked home-manager); the two `.bak` files and the
  old scripts in `~/.local/bin` can be deleted.
- **By:** found by Claude (Opus 5.5), made earlier by hand

## 2026-12-21 — xremap override pins an old version

- **Where:** `~/.config/systemd/user/xremap.service.d/override.conf`
- **What:** Replaces the start command of the xremap service from
  `modules/nixos/xremap.nix` with a fixed store path (xremap 0.15.13 and an
  old `config.yml`), plus `--watch` and restart on failure.
- **Why:** Probably to restart xremap and re-detect keyboards when it fails.
- **Status:** open, and it is a bug: changes to `xremap.nix` never take
  effect while this file exists, and once garbage collection removes that
  old store path xremap stops starting. Fix: move `--watch`/`Restart` into
  `xremap.nix`, then delete the override.
- **By:** found by Claude (Opus 5.5), made earlier

## 2026-12-21 — U-Model service (local AI)

- **Where:** `~/.config/systemd/user/u-model.service`, runs
  `~/Claude-Projekte/u-model/start.sh`
- **What:** Hand-made user service that starts Ollama + Open WebUI.
- **Why:** Local AI chat.
- **Status:** open. Lost on reinstall, together with the project folder.
- **By:** found by Claude (Opus 5.5), made earlier

## 2026-12-21 — uv in ~/.local/bin

- **Where:** `~/.local/bin/uv`, `~/.local/bin/uvx`
- **What:** The Python tool uv, installed with its own installer, not Nix.
- **Why:** Probably for one of the Claude projects.
- **Status:** open. Could be `pkgs.uv` in `modules/home/packages.nix`.
- **By:** found by Claude (Opus 5.5), made earlier

## 2026-12-21 — ~/Claude-Projekte is not in the repo

- **Where:** `~/Claude-Projekte/` (GTA6-neu ~405 GB, GTAVI ~247 GB,
  ComfyUI ~83 GB, u-model ~21 GB, smaller projects)
- **What:** Project folders that exist only on this PC.
- **Why:** Far too big for GitHub, partly game files that must not be
  published. Only the system changes they need belong in the config.
- **Status:** left out on purpose. Changes made before 2026-12-21 for these
  projects (e.g. Steam, GTA) were not logged and still have to be found.
- **By:** Claude (Opus 5.5)
