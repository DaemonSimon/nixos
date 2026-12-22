# Changelog

What changed in this config, and why. Newest first.

AI assistants add an entry for every change (rule in `CLAUDE.md`). Your own
changes can get one too, but don't have to: without an entry, `sudo update`
still records *what* changed (topics + file list) in the commit message, only
the *why* is missing. `sudo update -m "why"` adds it in one sentence.

When an entry is new at commit time, `scripts/update.sh` uses its title as the
commit title and its text as the commit body.

<!-- entries -->

## 2026-12-22 — Stream Deck key connects the hearing aids

- **What:** New StreamController plugin "Hearing Aids" on the bottom-left
  key. A press pulls the paired hearing aids (R-Unitron, 80:28:3C:E8:C5:96)
  over to the PC via BlueZ: turning circle while it works, the label shows
  the step (Suche…, Gefunden nah/mittel/weit, Verbinde…), green for a moment
  on success, two red blinks plus the reason on failure. Idle it looks like
  the other keys: white Bluetooth rune when connected, faint when not,
  label Verbunden/Getrennt. The StreamController Flatpak gets `org.bluez`
  on the system bus for this (new `modules/nixos/streamcontroller.nix`).
  The home module now installs a list of own plugins instead of only
  Discord Deafen.
- **Why:** Owner asked for one key to grab the hearing aids from the phone,
  with no colours or blinking at rest, only a spinner while working and
  red/green feedback. Talks to BlueZ over D-Bus (dbus-python ships with the
  app) rather than calling `bluetoothctl`, which is not inside the Flatpak.
  Not hearing the aids during the scan is not treated as failure, since
  they are often busy with the phone; connect is tried anyway. The key was
  also added to the live page, so it shows after restarting the app.
- **Files:** `modules/nixos/streamcontroller.nix`, `modules/nixos/default.nix`,
  `modules/home/streamcontroller.nix`,
  `modules/home/dotfiles/streamcontroller/hearing-aids/`,
  `modules/home/dotfiles/streamcontroller/layout/pages/ main.json`,
  `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-22 — Discord stays online while the PC is in use

- **What:** New user service `vesktop-activity`: while mouse or keyboard
  was used in the last 60 s (swayidle, Hyprland's idle protocol), it calls
  the new `/active` endpoint of the Vesktop bridge every 30 s, which sends
  synthetic scroll + keypress events to Discord (two of the three event
  types Discord listens to, so one change on Discord's side doesn't break
  it; mouseup left out because it could close open menus). Discord no longer goes "away" just
  because its window is not focused. The bridge block in
  `vencordDesktopMain.js` now sits between versioned begin/end marks, so a
  changed bridge replaces the old one (before, it was appended once and
  never updated).
- **Why:** On Windows, Discord asks the OS for the idle time; Vesktop's web
  client only sees input inside its own window. Electron's
  `getSystemIdleTime()` was tried first and always returns 0 on Hyprland,
  so detection had to come from outside. The away/back logic stays with the
  Vencord plugin CustomIdle (away after 60 min, "Welcome back" button), as
  the owner wanted; this only supplies the activity signal. Kept deliberately
  tiny: no logging, one flag file in `$XDG_RUNTIME_DIR`.
- **Files:** `modules/home/vesktop-activity.nix`, `modules/home/vesktop.nix`,
  `modules/home/default.nix`,
  `modules/home/dotfiles/streamcontroller/discord-deafen/vesktop/vencord-bridge.js`,
  `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-21 — Log of manual changes, rule for AI assistants

- **What:** New `MANUAL-CHANGES.md` lists everything done on the PC outside
  the config, with a status per item. AI assistants must add an entry for
  every such change, anywhere on the PC (`CLAUDE.md`, plus a new
  `~/.claude/CLAUDE.md` so sessions in other folders see the rule too).
  First entries: an xremap override that pins an old version (a bug), the
  hand-made U-Model service, uv, and `~/Claude-Projekte`.
- **Why:** The owner wants to know later what was done by hand (e.g. for
  Steam or the GTA projects) so it can be moved into the config. The rule
  went into `CLAUDE.md` rather than only the README because that is the file
  AI assistants read; the README points to it. `~/Claude-Projekte` stays out
  of the repo: hundreds of GB, partly game files.
- **Files:** `MANUAL-CHANGES.md`, `CLAUDE.md`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-21 — One-command fresh install, Tresor, mount by name

- **What:** `scripts/einrichtung.sh` sets the PC up from a NixOS USB stick
  with one command, `curl -L nix.ossevorth.cc | sudo bash` (a Cloudflare
  redirect to the raw script on GitHub): partitions, clones the repo,
  installs, sets the password, restores private files, reboots. All
  questions (disk, password, Tresor passphrase) come first, so the rest runs
  hands-off. Partitions are mounted by their GPT
  names (`root`, `EFI`) instead of UUIDs, so a reformat needs no config
  change. `tresor-speichern` / `tresor-laden` keep private files (GitHub
  login, bot token) passphrase-encrypted in `secrets/tresor.age`.
- **Why:** The owner wants a reset to bring everything back without manual
  work and without logging in anywhere first (that's why the repo is
  public). A private branch was rejected: branches of a public repo are
  public too. A private repo was rejected: it needs a login to clone. The
  UUIDs are overridden in `hosts/nixos/default.nix` because
  `hardware-configuration.nix` is never hand-edited. The current disk
  already has these partition names, so nothing changes for the running
  system.
- **Files:** `scripts/einrichtung.sh`, `modules/home/tresor.nix`,
  `modules/home/default.nix`, `hosts/nixos/default.nix`, `README.md`,
  `CLAUDE.md`
- **By:** Claude (Opus 5.5)

## 2026-12-21 — Stream Deck layout survives a reinstall

- **What:** The Stream Deck key layout and deck settings are in the repo
  (`dotfiles/streamcontroller/layout`), plus the two Store plugins it uses
  (Media, MicMute), pinned to the commits installed now. On a fresh install
  they are copied in; on an existing install nothing is touched. New command
  `streamdeck-save` copies the current layout from the app back into the repo.
- **Why:** The owner wants the PC to come back exactly as before after a
  reset; the layout and Store plugins only existed in the Flatpak's data
  folder. Copying only when missing (instead of on every rebuild) was chosen
  so changes made in the app's editor are never overwritten and the Store's
  plugin auto-update keeps working. The page file really is named
  `" main.json"` (leading space, the app's own naming) and is kept that way.
- **Files:** `modules/home/streamcontroller.nix`,
  `modules/home/dotfiles/streamcontroller/layout/`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-21 — Bluetooth helper scripts moved into the config

- **What:** `bt-connect-priority` (SUPER+Insert, connects mouse and hearing
  aid) and the `naga-reconnect` mouse watcher are now built by
  `modules/home/bluetooth.nix`, with the device addresses in one place. The
  hand-made copies in `~/.local/bin` and `~/.config/systemd/user` are no
  longer used; the old unit and its link were renamed to `.bak` because
  home-manager refused to overwrite the link.
- **Why:** They existed only on this PC, so a reinstall would have left
  SUPER+Insert dead and the mouse without auto-reconnect. Behaviour is
  unchanged. The device addresses are now visible in the public repo (low
  risk, can move to a private part later).
- **Files:** `modules/home/bluetooth.nix`, `modules/home/default.nix`,
  `modules/home/dotfiles/hypr/settings/keybinds.lua`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-21 — Clipboard: persists, "copied" popup, history

- **What:** Copied content stays in the clipboard after the source app or tab
  is closed (wl-clip-persist). Every copy shows a short "Kopiert" popup with a
  preview (about 1 s, quickshell). cliphist keeps a history of text and
  images; SUPER+SHIFT+V opens a fuzzel list to pick an old entry back into the
  clipboard.
- **Why:** The owner copied from YouTube or Discord, closed the tab, and the
  clipboard was empty: on Wayland the content lives in the source app. They
  also wanted a visible sign that copying worked, and a clipboard history.
  The popup script hashes the content because wl-clip-persist re-offers the
  same data, which would otherwise show every popup twice. Password-manager
  copies (marked sensitive) get no popup and are not stored. SUPER+V was
  already the terminal, so the picker is on SUPER+SHIFT+V. fuzzel was chosen
  as a ready-made picker over building a quickshell panel.
- **Files:** `modules/home/clipboard.nix`, `modules/home/default.nix`,
  `modules/home/dotfiles/hypr/settings/keybinds.lua`, `README.md`
- **By:** Claude (Opus 5.5)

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
