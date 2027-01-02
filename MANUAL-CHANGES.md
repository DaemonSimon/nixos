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

## 2027-01-01 — Temporary phone video backup

- **Where:** `~/Handy-Backup-Silvester/` (15 files, about 23 GB)
- **What:** copies of large camera videos from the phone. The raw versions
  were deleted on the phone after the checksums matched.
- **Why:** safety copy while testing whether the processed videos still work
- **Status:** left out on purpose (temporary, delete once the videos are checked)
- **By:** Claude (Opus 5.6)

## 2027-01-01 — Sober config: Discord status on

- **Where:** `~/.var/app/org.vinegarhq.Sober/config/sober/config.json`
- **What:** `discord_rpc_enabled` from `false` to `true` (same switch as in
  Sober's settings menu). The join button stays off.
- **Why:** Discord should show which Roblox game is being played. Also needs
  the socket permission in `modules/nixos/roblox.nix`.
- **Status:** in the config since 2026-12-20 (`modules/home/roblox.nix`), as a
  starting value for a fresh install only
- **By:** Claude (Opus 5.6)

## 2027-01-01 — Model files for Ollama, downloaded ahead

- **Where:** `~/.local/share/ollama-import/models` (6.2 GB), to be moved to
  `/var/lib/private/ollama/models` before the first rebuild with
  `modules/nixos/ollama.nix`
- **What:** the model from that module, already downloaded
- **Why:** the service would fetch it again at full line speed and slow down
  everyone else at home
- **Status:** open (after a reinstall the module downloads it by itself)
- **By:** Claude (Opus 5.6)

## 2027-01-01 — Own Firefox extension "Feed Filter for Reddit"

- **Where:** source, zip and a userscript version (for Violentmonkey) in
  `~/Claude-Projekte/reddit`. The userscript is the one in use, pasted into
  Violentmonkey in Firefox by the owner. Source and zip are not installed.
- **What:** adds a filter button to the Reddit home feed. The userscript also
  sets video quality and sound and has a full screen feed with comments that
  learns from ratings (stored only in the Violentmonkey data in Firefox).
  It can also search other websites; their list is stored in the same place.
- **Why:** hide posts that do not belong in the feed.
- **Status:** open
- **By:** Claude (Opus 5.6)

## 2026-12-29 — Own Android app "Arbeitsplan" on the phone

- **Where:** on the phone (Pixel 10 Pro), package `de.arbeitsplan.app`,
  installed over ADB with `adb install -r -g app-release.apk`. Source and
  build files in `~/Claude-Projekte/arbeitsplan` (build with
  `nix-shell --run './gradlew assembleRelease'`). Signed with the debug key
  in `~/.android/debug.keystore`; without that key an update needs an
  uninstall first.
- **What:** app that finds photos of work schedules in the WhatsApp images,
  reads them on the phone (no internet permission) and shows the next shift.
  `-g` gave it access to photos.
- **Why:** see at a glance when the next shift starts.
- **Status:** open
- **By:** Claude (Opus 5.6)

## 2026-12-28 — Disk cleanup: ComfyUI removed, U-Model chat only

- **Where:** deleted: `~/Claude-Projekte/ComfyUI` and the `~/ComfyUI`
  symlink, DayZ workshop mods (`steamapps/workshop/content/221100`),
  `~/.cache/uv`, the El Capitan ISO in `~/Downloads`, the desktop trash bin,
  seven large folders in `~/Claude-Projekte/GTA6-neu/trash/`. Changed in
  `~/Claude-Projekte/u-model/`: `start.sh`, `gpu.sh`, `gpu-waechter.py`,
  `update.sh`, new `.nix/python`, image generation off in
  `webui-data/webui.db`.
- **What:** U-Model is chat only now; its GPU guard (127.0.0.1:8091) no
  longer uses ComfyUI's Python, port 8189 is gone. The Bildgenerator no
  longer works; its code and the two ComfyUI workflows
  (`Bildgenerator/comfyui-workflows/`) were kept. Savegames from the deleted
  GTA folders are in `GTA6-neu/trash/gerettete-spielstaende-20261228/`.
- **Why:** Disk was 95 % full; the owner no longer needs AI images. This
  replaces the ComfyUI parts of the 2026-12-26 and 2026-12-27 entries.
- **Status:** left out on purpose (project files and deleted data)
- **By:** Claude (Opus 5.6)

## 2026-12-28 — macOS virtual machines deleted

- **Where:** `~/VMs/macos-sequoia`, `~/VMs/macos-tahoe` and their `.conf` files
- **What:** Both quickemu macOS VMs deleted (about 30 GB). quickemu itself
  stays installed (`modules/nixos/quickemu.nix`).
- **Why:** Disk was 95 % full, the owner no longer needs them.
- **Status:** left out on purpose (deleted data)
- **By:** Claude (Opus 5.6)

## 2026-12-28 — GTA6-neu: Suspect test setup and cheat mod update

- **Where:** `~/Claude-Projekte/GTA6-neu/suspect-test/` (new: source, builds,
  own Wine prefix copy, save copies, start scripts), and
  `~/Claude-Projekte/GTA6-neu/pengvin-test/mods-cheats/` (mods rebuilt and
  replaced), `pengvin-test/mod-quellen/` (catalog fast-forwarded, NSFWear
  updated, Villain Wear upstream cloned), backup in
  `~/Claude-Projekte/GTA6-neu/trash/mods-backup-20261228/`
- **What:** Suspect (Classic and Native) built from source for a test; cheat
  mods updated to newer versions; Villain Wear setting `nsfw = on` in the
  cheat mods' data folder.
- **Why:** Trying a new engine and keeping the cheat mods current.
- **Status:** left out on purpose (project folder, see 2026-12-21 entry)
- **By:** Claude (Opus 5.5)

## 2026-12-27 — Strata engine and Control downloaded outside Nix

- **Where:** `~/Claude-Projekte/u-model/strata-engine/` (AMD engine
  `hip-rx9070`, Qwen4 engine, Strata Control 0.1.96 with its own bundled
  Python), `~/Claude-Projekte/u-model/strata-data/`,
  `~/.local/state/strata/` (launch logs and settings), wrapper
  `~/Claude-Projekte/u-model/strata.sh`
- **What:** `strata update` (from nixpkgs `strata-cli`, run with
  `nix build --out-link`) downloaded the signed engine and a newer Control
  from github.com/Niko1221/Strata. `strata.sh` runs that newer Control,
  because the nixpkgs CLI (0.2.31, Control 0.1.80) does not hand over to it
  and is too old for the Qwen4 engine. Model files (Qwen4-35B-A3B Ultra
  abliterated) are in `u-model/strata-models/`.
  `u-model/gpu.sh` switches the GPU between Strata (chat) and ComfyUI
  (images); `u-model/start.sh` now starts Strata instead of Ollama plus
  `u-model/gpu-waechter.py` (proxy on 127.0.0.1:8091 and 8189 that switches
  the GPU on demand). Open WebUI makes images in the chat with Krea-2 through
  ComfyUI (settings stored in `u-model/webui-data`). The separate
  Bildgenerator web app is no longer started.
  The old Ollama model (21 GB) was deleted.
- **Why:** Local chat model with MoE expert offloading for U-Model.
- **Status:** open. Fits nowhere in the config until nixpkgs `strata-cli`
  is new enough; the binaries are prebuilt downloads (run through nix-ld).
- **By:** Claude (Opus 5.5)

## 2026-12-27 — Krea-2 image model in the Bildgenerator

- **Where:** `~/Claude-Projekte/Bildgenerator/server.py` (new style "krea"),
  `~/Claude-Projekte/ComfyUI/models/` (krea2 turbo, qwen3vl 4b text encoder,
  qwen image VAE, Krea-2 realism LoRA); removed the unused Chroma1-HD, T5
  and `vae/ae.safetensors`
- **What:** New realistic photo style in the image generator; unused image
  models deleted to free disk space.
- **Why:** More natural photos; disk was 97 % full.
- **Status:** left out on purpose (project files and model downloads, see
  the `~/Claude-Projekte` entry)
- **By:** Claude (Opus 5.5)

## 2026-12-26 — U-Model app launcher and home symlinks (logged late)

- **Where:** `~/.local/share/applications/u-model.desktop` (app-menu entry,
  runs `~/Claude-Projekte/u-model/u-model-app.sh`); symlinks `~/u-model` and
  `~/ComfyUI` pointing into `~/Claude-Projekte/`
- **What:** Menu entry "U-Model" opens Open WebUI as a Chromium app window
  and stops the `u-model` user service when the window closes. The symlinks
  keep old paths working after the move to `~/Claude-Projekte` (ComfyUI's
  `.venv` has absolute paths). Made 2026-12-14 to 2026-12-17.
- **Why:** Start the local AI like a normal app.
- **Status:** open. Lost on reinstall; the launcher could become an
  `xdg.desktopEntries` entry in home-manager.
- **By:** Claude (Opus 5.5)

## 2026-12-26 — Map of the Home Assistant setup

- **Where:** `~/Claude-Projekte/home_assistant/ha-karte.html` and
  `karte-bauen.mjs` (builds the page: `node karte-bauen.mjs`)
- **What:** A local SVG map of which devices, bridges and automations are
  connected. Home Assistant itself was only read, not changed.
- **Why:** The owner wanted to see at a glance what talks to what.
- **Status:** left out on purpose (project file, private home details)
- **By:** Claude (Opus 5.6)

## 2026-12-26 — Visible browser for Claude (Playwright MCP)

- **Where:** `claude mcp add-json -s user browser ...` (entry
  `mcpServers.browser` in `~/.claude.json`); `~/.local/share/claude-browser/`
  with `playwright-mcp` (`nix build --out-link` of nixpkgs `playwright-mcp`
  0.0.84), `profile/` (browser profile, holds logins: private) and `output/`
  (page snapshots, screenshots)
- **What:** Every Claude Code session can drive its own Chromium window. The
  window is visible, sandboxed and separate from Firefox; logins made in it
  are kept. Undo: `claude mcp remove -s user browser` and delete the folder.
- **Why:** The owner wants Claude to use a browser while he can watch.
- **Status:** open
- **By:** Claude (Opus 5.6)

## 2026-12-24 — Note to the owner's future self about auto-lock / standby

- **Where:** `/home/simon/Claude-Projekte/streamdeck/AN-MICH-SPAETER-sperre-und-standby.md`
  (new), new section in `~/.claude/CLAUDE.md`
- **What:** A letter from the owner to himself explaining the auto-lock /
  standby / hibernate (modules/home/away-lock.nix), how to switch it off,
  and where the Claude session that built it is. `~/.claude/CLAUDE.md`
  tells every AI to show it when he complains about it.
- **Why:** He expects he might hate the automation some day.
- **Status:** left out on purpose (personal note, expires 2027-12-24: then
  delete the file, the section and the Claude memory entry)
- **By:** Claude (Opus 5.5)

## 2026-12-24 — Phone: KDE Connect may read the clipboard in the background

- **Where:** on the phone (Pixel 10 Pro), over ADB from the PC:
  `adb shell pm grant org.kde.kdeconnect_tp android.permission.READ_LOGS`,
  `adb shell appops set org.kde.kdeconnect_tp SYSTEM_ALERT_WINDOW allow`,
  then KDE Connect force-stopped and started again
- **What:** KDE Connect on the phone gets log access and may draw over other
  apps, which is how it notices a copy on Android 10+ and sends it to the PC.
- **Why:** Copying on the phone should land in the PC's clipboard without
  opening KDE Connect and tapping "Send clipboard".
- **Status:** left out on purpose (phone setting, not part of the PC
  config; documented in `modules/home/kdeconnect.nix`). After a phone
  reset or reinstalling KDE Connect, run the two commands again.
- **By:** Claude (Opus 5.5)

## 2026-12-23 — xremap override disabled

- **Where:** `~/.config/systemd/user/xremap.service.d/override.conf` renamed to
  `override.conf.disabled-2026-12-23`, then `systemctl --user daemon-reload`
  and `systemctl --user restart xremap`
- **What:** xremap starts again from the unit in the config. Undo: rename the
  file back and run `daemon-reload`.
- **Why:** The override pointed at a deleted xremap and kept xremap from
  starting at all (entry "xremap override pins an old version" below).
- **Status:** in the config since 2026-12-23 (`modules/nixos/xremap.nix`);
  the `.disabled` file can be deleted.
- **By:** Claude (Opus 5.5)

## 2026-12-20 — Sober config: 180 FPS FFlag

- **Where:** `~/.var/app/org.vinegarhq.Sober/config/sober/config.json`
  (backup next to it: `config.json.bak-2026-12-20`)
- **What:** `fflags` set to `{"DFIntTaskSchedulerTargetFps": 180}` (the
  `FFlagExample` placeholder removed). Sober's `//` header lines were dropped
  in the process; the rest of the settings are unchanged.
- **Why:** 180 FPS in Roblox without setting it by hand.
- **Status:** partly in the config: `modules/home/roblox.nix` writes the
  same flag when the file doesn't exist yet (fresh install). The existing
  file is left to Sober's settings menu on purpose.
- **By:** Claude (Opus 5.5)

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
- **Status:** in the config since 2026-12-23 (`modules/nixos/xremap.nix`:
  `watch = true` + `Restart=on-failure`). The bug had happened: the pinned
  store path was garbage-collected and xremap crash-looped (3500+ restarts).
  The override was renamed to `override.conf.disabled-2026-12-23` (systemd
  ignores it) on 2026-12-23; it can be deleted.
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
