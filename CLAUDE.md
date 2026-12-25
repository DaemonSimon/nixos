# Rules for AI assistants working in this repo

This file is guidance only. It is not part of the Nix configuration and nothing
imports it. Do not change this file unless the owner asks.

## Rule number one: never rebuild

**Never start a rebuild yourself. The owner always does it. No exceptions**,
unless the owner explicitly tells you to in that very message.

That means no `nixos-rebuild` in any form (`switch`, `boot`, `test`,
`build`, `dry-build`, `build-vm`), no `sudo update`, no
`switch-to-configuration`, no `nix-env -p /nix/var/nix/profiles/system`, and
no starting the `nixos-update` service. When a change is ready, tell the owner
the command and stop.

## Before you change anything

1. **Read first.** Look at how the existing modules are built before writing
   one line: `README.md` (structure tree), `modules/home/default.nix`,
   `modules/nixos/default.nix`, and two or three modules close to your topic.
   Copy their style. Don't invent a new one.
2. **Find the right place.** Every topic has its own home. Don't put a fix into
   a file that happens to be open or vaguely related. If no module fits, make a
   new one. Never stuff unrelated settings into an existing module.
3. **When unsure where something belongs, ask** instead of guessing.

The owner wants to be able to see at a glance where everything lives and why.
Follow the layout below exactly.

## Layout

- `flake.nix`: inputs and the single `nixosConfigurations.nixos`. Home Manager
  runs as a NixOS module (`home-manager.users.simon = import ./modules/home`).
- `hosts/nixos/`: host entry point plus the generated hardware config (never
  hand-edit `hardware-configuration.nix`).
- `modules/nixos/<topic>.nix`: system side, one topic per file, listed in
  `modules/nixos/default.nix`.
- `modules/home/<topic>.nix`: user side (simon), one topic per file, listed
  in `modules/home/default.nix`.
- `modules/home/dotfiles/<app>/`: plain config files for apps, linked into
  `~/.config` by their module (e.g. `hypr.nix` links `dotfiles/hypr`).
- `scripts/`: shell scripts pulled in with `builtins.readFile` (see
  `modules/nixos/update.nix`).
- A topic that needs both sides gets two files with the same name
  (e.g. `modules/nixos/sunshine.nix` + `modules/home/sunshine.nix`).

## Module conventions

- **Header comment** on every module: first line is the path
  (`# modules/home/foo.nix`), then a short plain-language explanation of what
  it does and why. For workarounds, say what is fixed (see `hyprshot.nix`,
  `vesktop.nix`).
- Comments and code are in English.
- Generated config files use `xdg.configFile."…".text` with store paths
  interpolated (`${pkgs.foo}/bin/foo`), as in `filechooser.nix`.
- Helper scripts are written with `pkgs.writeShellScript` /
  `writeShellScriptBin` inside a `let` block and use absolute store paths, not
  `PATH` lookups.
- Values that might change (monitor names, paths) go in a `let` binding with a
  comment, not hard-coded deep inside a string.
- Patching a package: `overrideAttrs` in its own module, explained in the
  header (see `hyprshot.nix`).
- Packages with no further config go in `modules/home/packages.nix` or
  `modules/nixos/packages.nix`. Attribute names come from search.nixos.org.

## Every new module also means

- Adding it to the matching `default.nix` import list.
- Adding a line to the structure tree in `README.md` with a short comment.
- If it fixes an upstream problem, adding an entry under *Troubleshooting* in
  `README.md` in the existing format.

## Every change also means: a CHANGELOG.md entry

Every change you make to this repo, however small, gets an entry in
`CHANGELOG.md`, written before you hand the change over. No exceptions, also
not for "just a comment" or a follow-up fix to your own change from earlier
in the same session (update that entry instead of adding a second one).

- Newest entry on top, directly under the `<!-- entries -->` marker.
- Exactly this format, in English:

  ```markdown
  ## YYYY-MM-DD — Short title, what changed in a few words

  - **What:** what is different now, in plain words. What the owner notices.
  - **Why:** the reason: what was asked, what was broken, what was decided
    and what was rejected (and why). This is the part git can't recover later.
  - **Files:** `path/one.nix`, `path/two.lua`
  - **By:** Claude (model name)
  ```

- The title becomes the git commit title: `scripts/update.sh` reads the new
  entry from the staged diff and uses it as the commit message, so keep the
  title short (under ~60 characters) and don't change the format.
- One entry per topic. Unrelated changes in one session get separate entries.
- Never edit or delete older entries, except to fix a factual error in one.

## Changes outside the config: MANUAL-CHANGES.md

Anything you change on this PC that is **not** in the Nix config gets an
entry in `MANUAL-CHANGES.md`, in the format at the top of that file. This
applies anywhere on the PC, also when you work in another folder (e.g.
`~/Claude-Projekte`) and never touch this repo otherwise: files written by
hand in `~` or `/etc`, settings changed in an app (Steam, Discord, ...),
software installed outside Nix (pip, npm, curl installers, Flatpak by hand),
hand-made systemd units, edits to app data folders.

- Write the entry when you make the change, not later.
- If you instead put it into the config, it needs no entry here (the
  CHANGELOG covers it), but update the **Status** of an existing entry for it.
- The file is public: say where a secret lives, never what it is.
- No CHANGELOG entry for adding a line to `MANUAL-CHANGES.md` only.

## Is the owner at the PC? Ask the hearing aids

The owner always wears his hearing aids. Anything that needs to know whether
he is at the desk or away (locking, handing audio to the phone, pausing,
idle detection, ...) must use the hearing aids' Bluetooth signal strength:
`/run/bt-rssi/<address>` from the `bt-rssi` service
(`modules/nixos/bluetooth.nix`); `modules/home/away-lock.nix` shows how and
has the measured values (desk -8..-14 with short dips to -25, away
-22..-28; empty file = not connected to the PC). Keyboard/mouse input is the
one veto on top: whoever is typing is at the desk, so it always wins over a
weak signal (hypridle marks input idle there). A video playing is NOT a
sign of presence. Do not build presence on the phone, the Wi-Fi or a camera.

## Fresh install and the Tresor

`scripts/einrichtung.sh` installs this PC from a NixOS USB stick, and
`modules/home/tresor.nix` keeps private files encrypted in
`secrets/tresor.age`. When you add a module whose service needs a private
file in `~`, add that path to the `files` list in `tresor.nix` and tell the
owner to run `tresor-speichern`. When a change affects partitioning, the
host name, the user name or the binary caches, update the settings block at
the top of `einrichtung.sh` too.

## Checking and applying

- Check without touching the system (allowed, these are not rebuilds):
  `nix eval 'path:/etc/nixos#nixosConfigurations.nixos.config…'` or
  `nix build --dry-run 'path:/etc/nixos#nixosConfigurations.nixos.config.system.build.toplevel'`.
- This is a git repo, and flakes only see tracked files. New files must be
  `git add`ed before a `--flake .` build sees them.
- Never rebuild (see rule number one). Don't commit and don't run
  `nix flake update` either, unless the owner asks. Tell them the command
  instead.
