# Changelog

What changed in this config, and why. Newest first.

AI assistants add an entry for every change (rule in `CLAUDE.md`). Your own
changes can get one too, but don't have to: without an entry, `sudo update`
still records *what* changed (topics + file list) in the commit message, only
the *why* is missing. `sudo update -m "why"` adds it in one sentence.

When an entry is new at commit time, `scripts/update.sh` uses its title as the
commit title and its text as the commit body.

<!-- entries -->

## 2026-12-20 — Roblox: 180 FPS cap via FFlag

- **What:** Sober's `fflags` get `DFIntTaskSchedulerTargetFps = 180`, in the
  starting values of `modules/home/roblox.nix` and, once, in the existing
  `config.json` (backup next to it: `config.json.bak-2026-12-20`).
- **Why:** The owner doesn't want to set the frame rate by hand. Roblox
  ignores FFlags that aren't on its allowlist without any penalty, so trying
  it is safe; whether this flag is allowed couldn't be confirmed. Fallback is
  Roblox's own "Maximum Frame Rate" setting, which is stored once for all
  games, not per game.
- **Files:** `modules/home/roblox.nix`
- **By:** Claude (Opus 5.5)

## 2026-12-20 — Roblox: tearing for lower mouse latency

- **What:** Roblox's window gets the Hyprland `immediate` rule and
  `general.allow_tearing` is on (only rule-tagged windows tear, everything
  else stays vsynced). Takes effect while Roblox is fullscreen.
- **Why:** The mouse felt delayed in Roblox, "like a virtual monitor", and the
  game felt like 60 FPS. The window was already on DP-2 (180 Hz) and native
  Wayland, so the delay came from waiting for vsync in a composited window.
  Fullscreen is not forced by a rule because Sober's dialogs and settings
  window share the same window class. The 60 FPS feel is Roblox's own frame
  cap; it is lifted in Roblox's in-game settings (Maximum Frame Rate), not
  with FFlags, which Roblox now limits to an allowlist.
- **Files:** `modules/home/dotfiles/hypr/settings/windowrules.lua`,
  `modules/home/dotfiles/hypr/settings/appearance.lua`
- **By:** Claude (Opus 5.5)

## 2026-12-20 — Sober: controller permission, stop overwriting its config

- **What:** Sober gets the Flatpak `--device=input` permission declaratively
  (`services.flatpak.overrides`), so the "Permission Update Required" dialog
  goes away and controllers work. Sober's `config.json` is now only seeded
  when it doesn't exist; afterwards Sober's settings menu is what counts.
  `bring_back_oof` dropped.
- **Why:** The dialog appeared because `allow_gamepad_permission` was on, which
  needs access to input devices. Sober puts `//` comment lines on top of its
  config file, so the jq merge from the Roblox entry below saw invalid JSON
  and replaced the whole file on every rebuild, wiping the owner's own
  settings (hidpi, gamepad). Seeding once and leaving the file alone was
  chosen over stripping the comments and merging, because the owner changes
  settings in Sober's menu and a rebuild shouldn't undo that.
  `bring_back_oof` is not in Sober's documented options any more.
- **Files:** `modules/nixos/roblox.nix`, `modules/home/roblox.nix`
- **By:** Claude (Opus 5.5)

## 2026-12-20 — Launcher highlight stuck on the wrong result

- **What:** In the app launcher the grey bar now always sits on the result
  that is bold and that Enter launches (the first one after typing). The list
  also scrolls back to the top on every new search.
- **Why:** Typing "rob" showed ROB RUN bold (and Enter launched it) while the
  bar sat on RSI Launcher. The bar was the ListView's built-in `highlight`,
  which follows the view's own `currentIndex`. ListView moves that index along
  with the item when the filtered model inserts/removes rows; the binding to
  `root.selectedIndex` didn't catch up because selectedIndex stayed 0 (no
  change signal). Each row now draws its own highlight from `selectedIndex`,
  so there is one source of truth. The cost is the sliding animation between
  rows, replaced by a short colour fade.
- **Files:** `modules/home/dotfiles/quickshell/app-launcher/AppLauncher.qml`
- **By:** Claude (Opus 5.5)

## 2026-12-20 — Changelog and AI change-log rule

- **What:** New `CHANGELOG.md` (this file). `CLAUDE.md` now requires an entry
  for every change an AI assistant makes. `sudo update` picks up new entries
  and uses them as the commit message.
- **Why:** The git history only said `update <date> (<n> files)`, so nobody,
  human or AI, could tell later what happened or why. The commit message alone
  can't hold the reason for changes made by an assistant, so it gets written
  down where the change is made.
- **Files:** `CHANGELOG.md`, `CLAUDE.md`, `scripts/update.sh`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-20 — update.sh writes readable commit messages

- **What:** The backup commit's title names the touched topics
  (`update: docs, flatpak, hypr, roblox (8 files)`), its body lists every file
  as added/changed/removed (capped at 40). The lock-bump commit lists each
  flake input with old → new revision and date, the updated flatpaks and the
  generation switch. New option `sudo update -m "why"` sets the title.
- **Why:** The owner wants the history to be understandable later, also when
  handing the repo to an AI. The script runs from the bar too, so the default
  must work without asking anything; `-m` is optional. `-m` with `-slim` is
  refused because `-slim` never commits and the message would be lost.
- **Files:** `scripts/update.sh`
- **By:** Claude (Opus 5.5)

## 2026-12-20 — Roblox via Sober, launcher entry, window rules

- **What:** Sober (Flatpak) installed. Shows up as "Roblox" with the Roblox
  logo in the launcher. Hyprland keeps the cursor inside its window
  (`confine_pointer`), opens it on DP-2 and blocks idle while focused.
  GameMode enabled. Sober options (Discord status, GameMode, server region,
  close on leave, old "oof" sound) are merged into its config on activation.
- **Why:** There is no Linux Roblox client and Wine is blocked by its
  anti-cheat, Sober is the only working way. With three monitors the cursor
  kept sliding off the game window. Sober writes its own config file, so it is
  merged with jq instead of a read-only symlink. Installing cheat/exploit
  tools was asked for and declined (account ban risk, malware, against the
  rules); in-game admin scripts (HD Admin, Adonis) were suggested instead.
- **Files:** `modules/nixos/flatpak.nix`, `modules/nixos/roblox.nix`,
  `modules/home/roblox.nix`, `modules/home/dotfiles/roblox/roblox.svg`,
  `modules/home/dotfiles/hypr/settings/windowrules.lua`, `README.md`,
  both `default.nix` import lists
- **By:** Claude (Opus 5.5) — already committed as `df72782`
