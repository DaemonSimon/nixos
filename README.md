# NixOS config

My NixOS configuration for a single desktop PC. Home Manager runs as a NixOS
module, so one rebuild covers both the system and everything in my home
directory.

## Overview

| Component | |
| --- | --- |
| NixOS release | 26.11, tracking `nixos-unstable` |
| Kernel | nixpkgs default |
| Boot | systemd-boot, Plymouth splash |
| Compositor | Hyprland (Wayland) |
| Desktop shell | quickshell — bar, notifications, wallpaper, OSD, monitor manager |
| Shell | fish |
| Terminal | kitty |
| Editor | LazyVim via `lazyvim-nix` |
| File manager | yazi |
| Git TUI | lazygit |
| Browser | firefox |
| Key remapping | xremap, under Hyprland |
| Flatpak apps | Modrinth App, StreamController, Sober (Roblox) |
| Backups | duplicati, port 8200 |
| Remote access | tailscale |
| Gaming | RSI Launcher via `nix-citizen` |

## Structure

```
.
├── flake.nix               # inputs and the single nixosConfiguration
├── flake.lock              # pinned revisions — `nix flake update` moves this
├── CHANGELOG.md            # what changed and why, newest first (AI assistants must add entries)
├── MANUAL-CHANGES.md       # changes made outside the config, to move in later (AI assistants must add entries)
├── scripts/einrichtung.sh  # fresh install from a USB stick, see "Fresh install"
├── secrets/tresor.age      # private files, encrypted (modules/home/tresor.nix)
├── hosts
│   └── nixos
│       ├── default.nix               # imports the hardware config + modules/nixos, mounts partitions by name
│       └── hardware-configuration.nix # generated, don't hand-edit
└── modules
    ├── nixos                 # imported by hosts/nixos/default.nix
    │   ├── default.nix       # import list for the system side
    │   ├── audio.nix         # pipewire; every start defaults to hearing aids out + USB PnP mic in
    │   ├── bluetooth.nix     # BlueZ: always pairable, re-pairing allowed (hearing aids)
    │   ├── hibernate.nix     # 32 GiB swap file + resume for suspend-then-hibernate (away-lock)
    │   ├── boot.nix          # systemd-boot, plymouth, quiet console, v4l2loopback fix
    │   ├── clips.nix         # setcap wrapper for gpu-screen-recorder (replay buffer)
    │   ├── desktop.nix       # hyprland, uwsm, greetd
    │   ├── flatpak.nix       # daemon + declarative flatpak apps
    │   ├── gpu.nix           # RX 9070 hang workaround (sdma1), saves GPU crash dumps
    │   ├── hyprlock.nix      # PAM service for the lock screen (no hypridle)
    │   ├── kdeconnect.nix    # KDE Connect package + firewall ports 1714-1764
    │   ├── locale.nix        # timezone, locale, keymap
    │   ├── networking.nix    # networkmanager, tailscale
    │   ├── nix.nix           # flakes, unfree, nix-ld, substituters
    │   ├── packages.nix      # environment.systemPackages
    │   ├── quickemu.nix      # quickemu/quickget, kvm group, ~/VMs
    │   ├── roblox.nix        # gamemode daemon for Sober (Roblox)
    │   ├── services.nix      # duplicati
    │   ├── star-citizen.nix  # rsi-launcher module
    │   ├── streamcontroller.nix # lets the StreamController Flatpak talk to BlueZ (hearing aids key)
    │   ├── traffic-shaping.nix # CAKE anti-ping-spike switch, toggled from the bar
    │   ├── ollama.nix        # Ollama: language model on this PC, used by the Reddit userscript
    │   ├── users.nix         # simon, wheel + networkmanager
    │   └── xremap.nix        # evdev-level remaps
    └── home                  # imported by flake.nix, for user simon
        ├── default.nix       # import list for the home side
        ├── ark-cheatengine.nix # Cheat Engine starts with ARK (single player), `ark-cheatengine-install`
        ├── bluetooth.nix     # mouse + hearing aid: SUPER+Insert connect, mouse auto-reconnect
        ├── clips.nix         # replay buffer: last 10 min of all monitors, `clip save` / Stream Deck key
        ├── mpv.nix           # video player: mouse wheel zooms towards the pointer (for clips)
        ├── clipboard.nix     # clipboard survives closing the source app, "copied" popup, history (SUPER+SHIFT+V)
        ├── cursor.nix        # macOS cursors
        ├── firefox.nix       # profile + preferences, floating menu (jsMenu: fx-autoconfig on/off)
        ├── fish.nix          # abbreviations
        ├── hypr.nix          # links dotfiles/hypr -> ~/.config/hypr
        ├── hyprlock.nix      # lock screen look, SUPER+L locks (session keeps running)
        ├── hyprshot.nix      # patched screenshot tool
        ├── kdeconnect.nix    # kdeconnectd + tray icon as user services
        ├── phone-audio.nix   # phone sound over ADB/scrcpy into the hearing aids while they are on the PC
        ├── unitron.nix       # hearing aids remote: drives the Unitron app on the phone, hidden (scripts/unitron.py)
        ├── away-lock.nix     # locks the screen when the hearing aids (= owner) walk away from the PC
        ├── kitty.nix
        ├── limiter-bot.nix   # Discord bot: /limit books the anti-spike limiter (scripts/limiter-bot.py)
        ├── lazyvim.nix       # neovim + LazyVim
        ├── packages.nix      # home.packages
        ├── quickshell.nix    # links dotfiles/quickshell -> ~/.config
        ├── roblox.nix        # Sober as "Roblox" in the launcher + icon, Sober settings
        ├── screenshare.nix   # portal share picker + Vencord plugin HyprlandScreenShare
        ├── shell.nix
        ├── spike-tracker.nix # logs ping + own traffic every second, `spike-report`
        ├── spotify.nix       # Spotify + Spicetify: Marketplace (themes/extensions by clicking) + AI Playlists
        ├── streamcontroller.nix # Discord Deafen, Hearing Aids, Microphone, Clips plugins, Stream Deck layout + Store plugins after a reinstall, `streamdeck-save`
        ├── tresor.nix        # tresor-speichern / tresor-laden: encrypted private files
        ├── vesktop-activity.nix # Discord sees mouse/keyboard use outside its window (online like on Windows)
        ├── yazi.nix          # yazi + "open folder" opens it in kitty (xdg-open fix)
        └── dotfiles/
            ├── firefox/      # userChrome.css, userContent.css, JS/ (menu.uc.js)
            ├── hypr/         # hyprland.lua, settings/, scripts/, scheme/
            ├── quickshell/   # QML shell: bar, notifications, wallpaper, osd
            ├── roblox/       # roblox.svg launcher icon
            ├── streamcontroller/ # discord-deafen/, hearing-aids/, microphone/, clips/, mixer/ plugins, layout/ (pages/, decks/)
            └── vesktop/      # hyprland-screenshare/: Vencord plugin (native.js + plugin.js); autovolume.js: "Lautstärke angleichen"
```

`flake.nix` wires up xremap, nix-flatpak and home-manager, and passes the
inputs down through `specialArgs` so any module can read `inputs.*`.

## Applying changes

> [!IMPORTANT]
> Rebuilds are done by me, never by an AI assistant, unless I explicitly say
> so. The rules for assistants are in `CLAUDE.md`.

```console
$ cd /etc/nixos
$ sudo nixos-rebuild dry-build --flake .#nixos
$ sudo nixos-rebuild switch --flake .#nixos
```

`dry-build` evaluates and builds without touching the running system.
`switch` activates the result and sets it as the systemd-boot default.
`boot` records it for the next reboot without activating it, which is what
you want when the change is to the bootloader or initrd.

## macOS VM (quickemu)

`modules/nixos/quickemu.nix` puts `quickemu` (which includes `quickget`) in
`PATH`, adds `simon` to the `kvm` group and creates `~/VMs`. The `kvm-amd`
kernel module is already loaded in `hardware-configuration.nix`.

```console
$ cd ~/VMs
$ quickget macos tahoe
$ quickemu --vm macos-tahoe.conf
```

## Phone (KDE Connect)

Phone and PC talk directly over the local network, no cloud involved.
`modules/nixos/kdeconnect.nix` installs KDE Connect and opens ports
1714-1764. `modules/home/kdeconnect.nix` starts the daemon and the tray icon
as systemd user services, since Hyprland skips XDG autostart.

On the phone, install KDE Connect from F-Droid and grant it *All files
access*. Without that the PC cannot see `Android/media`, which is where
WhatsApp keeps its pictures. Pair once from either side, with both devices
on the same network.

```console
$ kdeconnect-app                 # pair, browse the phone, send files
$ kdeconnect-cli --list-devices
```

*Browse* mounts the phone via sshfs under `/run/user/1000/<device-id>/`,
which yazi can open too. Anything shared from the phone to KDE Connect
lands in `~/Downloads`. WhatsApp pictures are in
`Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images/`.

## Updating

```console
$ nix flake update
$ sudo nixos-rebuild dry-build --flake .#nixos
$ sudo nixos-rebuild switch --flake .#nixos
```

`nix flake update` does not need sudo — `flake.lock` belongs to `simon` and
sits in `/etc/nixos`. The rebuild does. Since nixpkgs tracks
`nixos-unstable`, the jump is often large enough to break a build, so
`dry-build` earns its place between the two.

`sudo update` (from `scripts/update.sh`) does the whole run in one go:
backup commit, flake update, build, switch, flatpaks, garbage collection,
push. It runs without a password prompt (sudo rule in
`modules/nixos/update.nix`, for this one command only). To only try out
local changes before committing anything:

```console
$ sudo update -slim
```

That stages new files (no commit, flakes only see tracked files), builds
and switches. Nothing else: no flake update, no flatpaks, no garbage
collection, no commit, no push.

To move a single input:

```console
$ nix flake update nixpkgs
$ nix flake update nixpkgs home-manager
```

> [!NOTE]
> `quickshell` in `flake.nix` is the one input with no ref pinned, so
> `nix flake update` always takes whatever its branch points at that day.
> It is the desktop shell and the most likely input to break a build.

> [!TIP]
> When an update breaks the build, check
> [Troubleshooting](#troubleshooting) first. It lists the failures that come
> from upstream packages rather than from this config, and the exact text to
> search for in the log.

## Generations

```console
$ sudo nixos-rebuild list-generations
$ sudo nixos-rebuild switch --rollback
```

Every `switch` keeps the previous system intact, so a bad rebuild is one
command away from undone. Older generations can also be picked from the
boot menu.

> [!WARNING]
> `boot.loader.timeout = 0` in `modules/nixos/boot.nix` hides that menu.
> Hold an arrow key during boot to reach it, or it flashes past and you
> land on the newest generation.

## Fresh install (reset or new disk)

From a NixOS USB stick (any live ISO), with a network cable plugged in, one
command sets everything up. **It wipes the disk you pick**, and asks you to
type `LÖSCHEN` first:

```console
$ curl -L nix.ossevorth.cc | sudo bash
```

`nix.ossevorth.cc` is a redirect rule in Cloudflare (domain `ossevorth.cc`,
Rules -> Redirect Rules) to the raw script on GitHub. Without the domain, the
long form works the same:
`curl -L https://raw.githubusercontent.com/DaemonSimon/nixos/main/scripts/einrichtung.sh | sudo bash`

`scripts/einrichtung.sh` asks everything first (disk + `LÖSCHEN`, password
of `simon`, Tresor passphrase; the Tresor is opened right away, so a typo
shows up before anything is wiped). Then it runs on its own: partitions the
disk, clones this repo to `/etc/nixos` (public, no login), runs
`nixos-install`, sets the password, restores the Tresor files and reboots. Afterwards only app logins
(Discord, Steam, Spotify, Firefox), Bluetooth pairing and KDE Connect pairing
are left.

The partitions get fixed GPT names, `EFI` and `root`, and
`hosts/nixos/default.nix` mounts them by those names, overriding the UUIDs in
`hardware-configuration.nix`. So a reformat never needs a config change.
(Mounting by UUID once left the machine at `device not found`: the file
pointed at a previous disk until 2026-09-19.) Installing by hand works too,
as long as the partitions get those two names.

### The Tresor

Private files are kept in `secrets/tresor.age`, encrypted with one
passphrase (age). The file is public, so the passphrase is the only lock: use
a long one, and don't lose it. What goes in is listed in
`modules/home/tresor.nix` (GitHub login, Discord bot token).

- `tresor-speichern`: pack and encrypt the files, then `sudo update` to push.
  Run it again after a login changed.
- `tresor-laden`: decrypt them back into `~` (the install script does this).

### What a reinstall does not bring back

Everything done outside the config is listed in `MANUAL-CHANGES.md`, with
its status. AI assistants add to it whenever they change something by hand
(rule in `CLAUDE.md` and `~/.claude/CLAUDE.md`).

## Maintenance

```console
$ sudo nix-collect-garbage --delete-older-than 14d
$ nix-store --optimise
```

The first deletes generations older than 14 days plus store paths nothing
references, so the last two weeks of rebuilds stay in the boot menu and
can still be rolled back to. The second hard-links identical files so
things like fonts are stored once. Add `--print-dead` to the first to
see what it would remove first.

Adding a package means editing `modules/home/packages.nix` or
`modules/nixos/packages.nix` and rebuilding. Attribute names come from
[search.nixos.org](https://search.nixos.org), not from guessing.

## Screen sharing (Vesktop)

`modules/home/screenshare.nix` adds the Vencord plugin *HyprlandScreenShare*
from `dotfiles/vesktop/hyprland-screenshare/`. In Vesktop's Screen Share
Picker, Stream Settings get a *Source* section with every screen and window,
and the dialog opens without the usual one-second portal delay. Switch it
off under Settings → Vencord → Plugins, search "Hyprland". Its info button
has the settings: preselected source (last / focused / main monitor),
windows on or off, hide scratchpad windows, apps to never list, window
order, preview on or off and preview quality.

Scratchpads never show up in any share or recording: the window rule
`hide-scratchpad-from-capture` in `dotfiles/hypr/settings/windowrules.lua`
draws every window on a special workspace as a black rectangle in the
captured image. Locally it looks normal. Screenshots (grim, hyprshot) are
captures too, so they show it black as well.

Vesktop and Vencord are not rebuilt. The plugin is appended to the Vencord
files in `~/.config/vesktop/vencord-custom` between
`/* [hypr-share-begin …] */` and `/* [hypr-share-end] */`, plus one entry
`"HyprlandScreenShare":(window.__hyprShareMeta=!0,…)` in Vencord's built-in
`PluginMeta` table, the way Vencord lists its own user plugins (without it,
the plugin's info dialog crashes Discord). The user unit
`vesktop-hyprland-share.path` re-appends it whenever Vencord's updater
rewrites those files, so updates take it along without any action.

Check whether it is in place:

```console
$ grep -c hypr-share-begin ~/.config/vesktop/vencord-custom/vencordDesktop{Main,Renderer}.js
$ systemctl --user start vesktop-hyprland-share.service   # re-apply by hand
```

If a Vencord or Vesktop update changes the internals the plugin relies on,
it falls back instead of breaking: either it stays out of the way (stock
dialog, the portal picker shares the main monitor) or only the *Source*
section goes missing (it shares the last choice). The Vesktop DevTools
console (`[hypr-share]` lines) says which.

## Online status while away from Vesktop's window

Vesktop runs Discord's web client, which only counts clicks, scrolls and
key presses inside its own window. Working anywhere else looks like "away".
`modules/home/vesktop-activity.nix` fixes that the way the Windows app does
it: the user service `vesktop-activity` uses swayidle to ask Hyprland whether
mouse or keyboard was touched in the last 60 s, and while that's true it
calls `http://127.0.0.1:6459/active` every 30 s. That endpoint of the
mute/deafen bridge (`vesktop.nix`) sends synthetic scroll + keypress
events to Discord's window. When you leave, the pings stop, and the Vencord plugin
CustomIdle (away after 60 min, "Welcome back" button) handles the rest.

```console
$ systemctl --user status vesktop-activity
$ curl http://127.0.0.1:6459/active        # "active" = bridge is up to date
```

## Troubleshooting

Failures that come from an upstream package rather than from this config.
Each entry leads with the exact text to search for in the build log.

### Ollama cannot download shaderc

Search the build log for:

```text
Could not resolve host: codeload.github.com
```

**Cause.** `ollama-vulkan` 0.40.26 in nixpkgs downloads shaderc while
building, and the Nix sandbox has no network.

**Fix.** `modules/nixos/ollama.nix` takes Ollama 0.40.21 from an older, pinned
nixpkgs.

**Is it permanent?** No. Once
[nixpkgs #606755](https://github.com/NixOS/nixpkgs/pull/606755) has reached
`nixos-unstable`, the pin and this entry can both be deleted.

### v4l2loopback module index collision

Search the build log for:

```text
two given paths contain a conflicting subpath
```

The full error looks like this:

```text
error: pkgs.buildEnv error: two given paths contain a conflicting subpath:
  '/nix/store/...-v4l2loopback-0.15.4/lib/modules/<kernel>/modules.alias' and
  '/nix/store/...-linux-<kernel>-modules/lib/modules/<kernel>/modules.alias'
```

**Cause.** `v4l2loopback` — pulled in by `nix-citizen`, see
`modules/nixos/star-citizen.nix` — ships its own copy of the kernel's module
index (`modules.dep`, `modules.alias`, `modules.symbols`, `modules.builtin*`)
inside `lib/modules/<kernel>/`. The kernel already has files with those exact
names in that exact place, and Nix refuses to merge two different files under
one path, so `system.modulesTree` fails to build.

**Fix.** `modules/nixos/boot.nix` carries an overlay that strips `modules.*`
from the v4l2loopback output. Nothing collides, and the kernel's own index is
regenerated by `depmod` at boot — it already lists the module.

**Is it permanent?** No, and it does not need to be. This is an upstream
nixpkgs bug, not a mistake in this config. The workaround lives here until
nixpkgs stops shipping the index. If that happens the `rm` simply deletes
nothing, the build still passes, and this entry plus the overlay in
`boot.nix` can both be deleted.

> [!TIP]
> `grep -rn "v4l2loopback" /etc/nixos` finds nothing on its own — the
> package is never named in this config. It arrives through the
> `nix-citizen` flake module. To find which file pulled a package in, ask
> the evaluated config:
>
> ```console
> $ nix eval --impure --json --expr 'let f = builtins.getFlake "/etc/nixos";
>     n = f.nixosConfigurations.nixos; in
>     map (d: d.file) n.options.boot.extraModulePackages.definitionsWithLocations'
> ```
>
> ```json
> [".../modules/nixos/star-citizen.nix",".../hosts/nixos/hardware-configuration.nix",".../nixos/modules/services/networking/netbird.nix"]
> ```

### GPU hang takes Hyprland and all apps down

Search the kernel log (`journalctl -k -b`, older boots: `-b -1`) for:

```text
ring sdma1 timeout
```

**Cause.** The RX 9070's second copy engine hangs, the driver cannot reset
only that engine and resets the whole GPU. The video memory is lost, so
Hyprland and every app using the GPU crash. Hyprland is the victim here, not
the cause.

**Fix.** `modules/nixos/gpu.nix` sets `amdgpu.vm_update_mode=3`: the CPU
updates the GPU's page tables instead of the copy engines. It is active
after a reboot; `cat /sys/module/amdgpu/parameters/vm_update_mode` prints `3`.

**Is it permanent?** No. It is a workaround for a suspected driver or
firmware bug, and not proven yet. If the hang comes back anyway, remove the
option and report the bug with the files saved in `/var/log/gpu-crash`.

### "Open folder" does nothing

Run `xdg-open ~` in a terminal and look for:

```text
Error: Inappropriate ioctl for device (os error 25)
```

**Cause.** The default app for folders is `yazi.desktop`, which has
`Terminal=true`. `xdg-open` from xdg-utils 1.2 ignores that flag on desktops
it does not know (Hyprland), so it starts yazi without a terminal, yazi
quits at once and no window appears. Prism Launcher's "open folder" buttons
and every other "open folder" go through `xdg-open`.

**Fix.** `modules/home/yazi.nix` puts its own `yazi.desktop` into
`~/.local/share/applications`, which wins over the package's copy. It runs
yazi inside kitty (class `yazi`), without kitty's close prompt.

**Is it permanent?** Until xdg-utils starts terminal apps by itself. Then
the shadowing desktop file can go.
