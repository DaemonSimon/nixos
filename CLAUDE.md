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
  header (see `hyprshot.nix`). Larger source patches are `.patch` files in
  `modules/nixos/patches/`, applied through an overlay in a system module
  (overlays only work on the NixOS side, home-manager uses the global pkgs).
  They must not break the rebuild when an update makes them stale: check
  with `patch --dry-run` and fall back to the unpatched package with a log
  line (see `modules/nixos/screenshare.nix`).
- Packages with no further config go in `modules/home/packages.nix` or
  `modules/nixos/packages.nix`. Attribute names come from search.nixos.org.

## Every new module also means

- Adding it to the matching `default.nix` import list.
- Adding a line to the structure tree in `README.md` with a short comment.
- If it fixes an upstream problem, adding an entry under *Troubleshooting* in
  `README.md` in the existing format.

## Checking and applying

- Check without touching the system (allowed, these are not rebuilds):
  `nix eval 'path:/etc/nixos#nixosConfigurations.nixos.config…'` or
  `nix build --dry-run 'path:/etc/nixos#nixosConfigurations.nixos.config.system.build.toplevel'`.
- This is a git repo, and flakes only see tracked files. New files must be
  `git add`ed before a `--flake .` build sees them.
- Never rebuild (see rule number one). Don't commit and don't run
  `nix flake update` either, unless the owner asks. Tell them the command
  instead.
