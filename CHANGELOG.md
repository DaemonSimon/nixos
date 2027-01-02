# Changelog

What changed in this config, and why. Newest first.

AI assistants add an entry for every change (rule in `CLAUDE.md`). Your own
changes can get one too, but don't have to: without an entry, `sudo update`
still records *what* changed (topics + file list) in the commit message, only
the *why* is missing. `sudo update -m "why"` adds it in one sentence.

When an entry is new at commit time, `scripts/update.sh` uses its title as the
commit title and its text as the commit body.

<!-- entries -->

## 2027-01-02 — Ollama pinned to 0.40.21, update fixed

- **What:** Ollama comes from an older nixpkgs (0.40.21, ready-made from the
  cache). Everything else keeps updating normally.
- **Why:** `sudo update` failed: `ollama-vulkan` 0.40.26 downloads shaderc
  during the build, which the Nix sandbox blocks. Going back to the old lock
  does not help, it has the same broken version. Removing Ollama was
  considered, but the search field of the Reddit userscript uses it. 0.40.21
  was tested with the model on the RX 9070 XT. Undo the pin once
  https://github.com/NixOS/nixpkgs/pull/606755 is in nixos-unstable.
- **Files:** `modules/nixos/ollama.nix`, `README.md`
- **By:** Claude (Opus 5.6)

## 2027-01-01 — Roblox shows up in Discord

- **What:** Sober (Roblox) may now reach Discord's local socket, so Discord
  can show which Roblox game is being played.
- **Why:** The owner wants Discord to show his games and Spotify properly.
  Steam games, Minecraft (Prism) and the Spotify link were checked and need
  no change; only Roblox was cut off, because the Flatpak sandbox hides the
  socket. The matching switch in Sober's own settings was off and was turned
  on by hand (MANUAL-CHANGES.md).
- **Files:** `modules/nixos/roblox.nix`
- **By:** Claude (Opus 5.6)

## 2027-01-01 — Ollama: language model on this PC

- **What:** New service `ollama` (Vulkan build, reachable only from this PC)
  with one 9B model, about 6.6 GB. It uses graphics memory only while it
  answers.
- **Why:** The owner's Reddit userscript should understand wishes in plain
  words and sort posts by them, without sending them to an online AI.
  Vulkan instead of ROCm: tested on the RX 9070 XT, fast enough and a much
  smaller download. Browser extensions are allowed to ask it, websites are
  not.
- **Files:** `modules/nixos/ollama.nix`, `modules/nixos/default.nix`,
  `README.md`
- **By:** Claude (Opus 5.6)

## 2026-12-30 — Ctrl + Naga side buttons keep the workspace

- **What:** In Roblox, Ctrl + numpad 1-3 (the Naga's side buttons) no longer
  switches the workspace; it only picks the hotbar slot. Workspaces switch
  with Ctrl + the normal number row only.
- **Why:** The owner wants the numpad to never change workspaces. Hyprland's
  binds only listen to the number row, but the Roblox rule in xremap turns
  numpad 1-3 into number row 1-3 and passed a held Ctrl along, so Hyprland
  saw Ctrl+1-3. Extra Ctrl entries now release Ctrl for the key press.
  `exact_match` was rejected: it would also stop the hotbar buttons from
  working while Shift is held.
- **Files:** `modules/nixos/xremap.nix`
- **By:** Claude (Opus 5.6)

## 2026-12-30 — Bar media player controls Firefox only

The media widget in the top bar (`quickshell/bar/Bar.qml`) now only looks at
Firefox's MPRIS player (YouTube). Spotify and the phone (KDE Connect) are
ignored there, because Spotify has its own Stream Deck keys. Before, with
Spotify closed after a crash, the bar picked whatever player came first and a
click seemed to do nothing.

## 2026-12-28 — Open folder works again, yazi windows close at once

- **What:** "Open folder" buttons (Prism Launcher's instance/mods/screenshots
  folder and anything else using `xdg-open`) now open the folder in yazi
  inside a kitty window. Closing that window, and the yazi file picker of
  upload/save dialogs, no longer asks "Close OS window?".
- **Why:** The owner said "Ordner öffnen" in Prism opened nothing, and that
  closing such a window asks for confirmation. The default app for folders
  is `yazi.desktop` (`Terminal=true`); `xdg-open` (xdg-utils 1.2) ignores
  that flag on Hyprland, starts yazi without a terminal and yazi quits with
  "Inappropriate ioctl for device". A shadowing `yazi.desktop` in
  `~/.local/share/applications` runs it in kitty instead, so
  `mimeapps.list` (not managed by Nix, written by apps too) stays untouched.
  The prompt is kitty's `confirm_os_window_close = -1`, which counts yazi as
  a running program; it is turned off only for these two kitty windows
  (`-o confirm_os_window_close=0`), not for normal terminals, where it
  still protects running programs (e.g. Claude sessions). No Prism setting
  was involved and none was changed.
- **Files:** `modules/home/yazi.nix`, `modules/home/filechooser.nix`,
  `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-28 — Discord: "Lautstärke angleichen" per user, Auto-Ausgleich

The owner wanted to bring quiet and loud people in a call to the same
level. Later he also wanted shouting (e.g. in a CS match) turned down and
long quiet stretches raised by themselves, but calmly, never a voice going
up and down. So every call user's sound now also runs through a slow
leveller (judges ~20 s of their speech, moves only when more than 3 dB off,
at most 0.3 dB/s and 6 dB either way) and a soft compressor for real
shouts, inserted in Discord's own per-user Web Audio chain before their
volume slider. It is switched in the right-click menu per person
("Auto-Ausgleich für <name>", remembered) and as a default for everyone
without their own setting ("Standard (alle)", on). Right-clicking a user in
the call now has "Lautstärke angleichen": it looks at how loud that user
was over the whole call so far (an analyser before Discord's own volume, 10
readings a second; only moments they spoke, kept as a level histogram so
long calls cost nothing; forgotten 5 min after they or the owner left the
call) and sets their Discord user
volume so their typical level hits -22 dBFS, with their loud spikes kept
under -6 dBFS, inside Discord's 5-200 %. The slider shows the new value.
File: `modules/home/dotfiles/vesktop/autovolume.js`, which uses Vencord's
runtime API instead of a Vencord build. The Vesktop bridge now runs every
script in `~/.config/vesktop/vc-renderer/` inside Discord's page and can
reload them (`/reload-renderer`, called by a rebuild, so no restart);
`modules/home/vesktop.nix` installs the script. An automatic leveller in
PipeWire was tried first and dropped: the owner wanted it per user and
visible in Discord.

## 2026-12-28 — Stream Deck volume menu for every program

The owner wanted to turn Spotify and Discord down on their own from the
Stream Deck, and the apps should show it; and any other program (a game)
too, without setting each one up. New plugin
`dotfiles/streamcontroller/mixer` with a menu page (key top right on the
main page): one row per program with mute, -, value, +. The rows fill
themselves: Spotify and Discord always first, then whatever else plays
sound right now, the whole PC last; three per page, a "next" key turns
pages. Spotify and Discord are set through their own volume, so they show
it: Spotify through MPRIS (`playerctl`), Discord's output volume through a
new `/volume` endpoint in the Vesktop bridge (it sends the same action as
Discord's slider). Other programs get their PipeWire stream volume
(`pw-dump` + `wpctl`), which they cannot show. Registered in
`modules/home/streamcontroller.nix`.

Both menus (this one and the hearing aids menu) now clear the deck
background when they open: the main page's Spotify cover key paints the
cover across the whole deck, and the menus kept it behind their keys. The
main page still shows it.

## 2026-12-28 — Spotify: AI Playlists added

- **What:** Spotify has a new "AI Playlists" entry (sparkle icon): an AI agent
  that sorts, cleans up and creates playlists after a click to confirm, a
  duplicate finder, looks like Glass, a stage mode and a New Year mode.
  Marketplace stays.
- **Why:** The owner asked to install github.com/ganfay/spotify-ai. Its
  installer needs apt and a writable Spotify, so the files are built in here,
  pinned to v0.4.3. Left out: the self-updater (downloads and runs new code
  inside Spotify) and the ad blocker (also fakes a premium state; against
  Spotify's terms, account risk).
- **Files:** `modules/home/spotify.nix`, `README.md`
- **By:** Claude (Opus 5.6)

## 2026-12-28 — Away lock: no lock when just leaning back

The PC locked while the owner sat at it watching a video: leaning back in
the chair gives a hearing aid signal of -22..-26, below the old -20 limit.
Every real absence in the logs locked at -29..-35. Now a quick lock (60 s
without input) needs -28 or lower; a signal of -20..-27 only locks after
5 min without input. Changed `modules/home/away-lock.nix`.

## 2026-12-28 — Hearing aids menu: wake the phone, App key always opens

- **What:** `unitron` wakes a sleeping phone before each command, and the
  menu's App key opens the app window even when the checks fail (hearing
  aids off, app on another page).
- **Why:** With the phone's screen off, Android pauses the app on the hidden
  display: the menu said "App?" and nothing reacted (the first version
  claimed it works while the phone is locked, which was only tested with the
  screen on). The App key gave up as soon as the hearing aids were off
  (empty battery), so the way out did not work exactly when needed.
- **Files:** `scripts/unitron.py`, `modules/home/unitron.nix`,
  `modules/home/dotfiles/streamcontroller/hearing-aids/README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-27 — Stream Deck audio keys survive an audio restart

- **What:** The Microphone and Hearing Aids plugins connect to
  PulseAudio/PipeWire through the live socket in the shared runtime
  directory first, instead of only the Flatpak's PULSE_SERVER mount.
- **Why:** After pipewire-pulse restarted, the Flatpak's mount pointed at the
  dead old socket: every audio call failed until the app was restarted. The
  Discord-only mute was on at that moment, kept muting Vesktop's mic, and
  could not be switched off ("I cannot unmute myself").
- **Files:** `modules/home/dotfiles/streamcontroller/microphone/audio.py`,
  `modules/home/dotfiles/streamcontroller/hearing-aids/bluez.py`
- **By:** Claude (Opus 5.5)

## 2026-12-27 — Cheat Engine starts together with ARK

- **What:** New module `ark-cheatengine.nix`: with
  `/home/simon/.local/bin/ark-cheatengine %command% -NoBattlEye` in ARK's
  Steam launch options, Cheat Engine opens about 30 s after the game,
  attaches to it and closes with it. `ark-cheatengine-install FILE` installs
  Cheat Engine into ARK's Proton prefix (needed once).
- **Why:** The owner wants to use Cheat Engine in ARK without extra steps.
  Meant for single player; it stays off when ARK starts with BattlEye.
  Rejected: starting it from a terminal or launcher (Steam's sandbox has its
  own /tmp, so it cannot see the game) and a separate Steam entry with forced
  Proton (waits until ARK is closed). Cheat Engine itself is not packaged:
  not in nixpkgs, and its GitHub releases have no installer to download.
- **Files:** `modules/home/ark-cheatengine.nix`, `modules/home/default.nix`,
  `README.md`
- **By:** Claude (Opus 5.6)

## 2026-12-26 — Workaround for GPU hangs that kill Hyprland

- **What:** New module `gpu.nix`: the kernel option
  `amdgpu.vm_update_mode=3` lets the CPU update the GPU's page tables
  (active after a reboot). If the GPU still hangs, its crash dump and the
  kernel log are saved to `/var/log/gpu-crash` (newest 5).
- **Why:** The newest kernel did not help: "ring sdma1 timeout" -> GPU
  reset -> everything crashed again on 2026-12-26 17:56 with 7.4.0 (also
  12-20, 12-24, 12-25). The log names no program, so the stuck job came
  from the driver; on 6.18 only page table updates fit. Likely, not proven.
  Rejected: switching sdma1 off through debugfs (the kernel would log a
  warning each time it skips it). Hyprland itself cannot survive
  a reset with lost video memory. The two crashes on 12-11 were different:
  the GPU ran out of memory.
- **Files:** `modules/nixos/gpu.nix`, `modules/nixos/default.nix`,
  `README.md`
- **By:** Claude (Opus 5.6)

## 2026-12-26 — Spotify with Spicetify Marketplace

- **What:** Spotify now comes patched with Spicetify and has a "Marketplace"
  entry where themes, extensions and CSS snippets are installed by clicking.
  New flake input `spicetify-nix`; plain `spotify` left `packages.nix`.
- **Why:** The owner wants to customize Spotify himself, inside the app,
  instead of getting a fixed look from the config. The built-in theme is an
  empty one named "marketplace", because Marketplace refuses to install
  themes otherwise. The normal Spicetify installer cannot patch Spotify in
  the read-only Nix store, so it is built in through `spicetify-nix`.
- **Files:** `flake.nix`, `flake.lock`, `modules/home/spotify.nix`,
  `modules/home/packages.nix`, `modules/home/default.nix`, `README.md`
- **By:** Claude (Opus 5.6)

## 2026-12-25 — Newest kernel instead of the LTS series

- **What:** `boot.kernelPackages = pkgs.linuxPackages_latest` (7.3.9 instead
  of 6.18.68 LTS); every `sudo update` now also brings new major kernel
  versions. The v4l2loopback index workaround covers both kernel sets.
  away-lock no longer hibernates after a kernel update until the reboot.
- **Why:** The RX 9070's copy engine hung twice (2026-12-24 00:43 and
  2026-12-25 00:30, "ring sdma1 timeout" -> GPU reset, VRAM lost ->
  Hyprland and every app crashed). amdgpu fixes for this new card land in
  new kernels first, not in the LTS series. A hibernation image from the
  old kernel cannot be resumed by a new one.
- **Files:** `modules/nixos/boot.nix`, `modules/home/away-lock.nix`
- **By:** Claude (Opus 5.5)

## 2026-12-24 — KDE Connect: remote commands, phone clipboard to the PC

- **What:** KDE Connect on the phone ("Run command") now lists commands for
  the PC: lock, shut down / restart in 60 s and cancel, standby, mute PC
  sound / microphone, screenshot to the phone, save a clip, hearing aids to
  the PC / to the phone. They run the new `pc-remote` script, which reports
  back as a ping notification on the phone. The list is written into the
  device's runcommand config on every rebuild. Phone clipboard to the PC
  works automatically (log access granted to KDE Connect over ADB, see
  MANUAL-CHANGES.md).
- **Why:** Control the PC from the phone when away from the desk; copying
  on the phone should not need "Send clipboard" each time. Shutdown waits
  60 s so a mistap can be cancelled.
- **Files:** `modules/home/kdeconnect.nix`
- **By:** Claude (Opus 5.5)

## 2026-12-24 — Lock the screen when walking away from the PC

- **What:** New user service `away-lock` locks the screen (hyprlock, like
  SUPER+L) when the hearing aids' Bluetooth signal stays weak (-20 or less)
  for 60 s with no keyboard/mouse input in that time (input always wins, a
  playing video does not), or the connection drops right after weak
  readings without input. After 1 h without input with the aids away it
  goes to suspend-then-hibernate (standby, after 1 more hour RAM to disk
  and off), unless the network is busy (> 200 KiB/s over 60 s: any
  download) or `wach-bleiben an` is set (also a KDE Connect command).
  Hibernation gets its own 32 GiB swap file and resume settings
  (`modules/nixos/hibernate.nix`); a boot check falls back to plain standby
  if the resume offset ever stops matching. hypridle only marks input idle
  (no lock of its own, inhibitors ignored). First version used 10 s and
  locked at the desk. At login it connects the hearing aids; while they are
  not on the PC at all (no signal), 5 min without input locks (after a
  reboot the aids stayed on the phone and nothing locked). New root
  service `bt-rssi` writes the aids' signal strength to /run/bt-rssi every
  2 s. Never unlocks by itself. Locking also hands the hearing aids to the
  phone (disconnect from the PC: the phone plays on them directly, no PC
  sound reaches them); unlocking takes them back automatically.
- **Why:** The owner always wears the hearing aids, so their signal says
  whether he is at the desk (measured -8..-14) or gone (bathroom -22..-28).
  Reading the signal (btmgmt conn-info) needs root, locking needs the user
  session, hence two services.
  `CLAUDE.md` now tells every AI to judge "is the owner at the PC" by the
  hearing aids' signal only.
- **Files:** `modules/home/away-lock.nix` (new, also hypridle),
  `modules/nixos/hibernate.nix` (new), `modules/nixos/default.nix`,
  `modules/home/kdeconnect.nix`, `modules/nixos/bluetooth.nix`,
  `modules/home/default.nix`, `README.md`, `CLAUDE.md`
- **By:** Claude (Opus 5.5)

## 2026-12-24 — Stream Deck menu for the hearing aids' settings

- **What:** New key top right on the Stream Deck opens a menu page:
  volume left / right (step, value, mute), balance surroundings vs. media,
  mute both, a status key and an "App" key. It drives the Unitron Remote
  Plus app on the phone over ADB on a hidden virtual display (new
  `unitron` command and on-demand user service `unitron-display`), reads
  the values back from the app's screen and checks every link (phone, app,
  hearing aids); the status key says what is missing and what to do.
- **Why:** Remote Plus only exists for phones; there is no PC version and
  the Bluetooth protocol is closed, so the app itself is remote-controlled.
- **Files:** `scripts/unitron.py`, `modules/home/unitron.nix` (new),
  `modules/home/default.nix`,
  `modules/home/dotfiles/streamcontroller/hearing-aids/` (`remote.py`,
  `remote_icons.py`, `actions/RemoteMenu`, `actions/RemoteKey`, `main.py`,
  `README.md`), `layout/pages/Hoergeraete.json` (new),
  `layout/pages/ main.json`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-24 — Phone sound through the PC into the hearing aids

- **What:** New user service `phone-audio`: while the hearing aids are
  connected to the PC, scrcpy pulls the phone's whole sound output over ADB
  (USB cable, else Wi-Fi wireless debugging found by mDNS) and plays it into
  the aids' output, mixed with the PC's sound. The phone is silent while
  forwarding; when the aids leave the PC, forwarding stops and the phone
  plays on its own again. Adds android-tools and scrcpy.
  The phone is also found on port 5555, which Shizuku opens after a phone
  restart (wireless debugging itself is off again by then).
- **Why:** At the desk the aids should stay on the PC and still play the
  phone (TikTok etc.), without switching Bluetooth back and forth. Calls are
  not forwarded (Android does not allow it).
- **Files:** `modules/home/phone-audio.nix` (new), `modules/home/default.nix`,
  `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-24 — Hearing aids: fail-safe connect, never speakers

- **What:** The Stream Deck hearing aids key now runs a fail-safe ladder
  (new `hearing-aids-connect`): connect the music profile only, reconnect,
  and only if the aids reject the stored key, forget the pairing, search,
  pair fresh, trust and connect (switch the aids off and on first). Any
  other failure (out of range, busy) keeps the pairing ("Nicht erreichbar"),
  so coming back to the PC needs no off/on. Connect output is logged to
  $XDG_RUNTIME_DIR/hearing-aids-connect.log. The key only shows
  "connected" (and green) when the aids' audio output really exists. Sound
  never falls back to the webcam/HDMI speakers: a silent dummy output
  ("Stumm - Hörgeräte nicht verbunden") ranks between the aids and every
  speaker. The Bluetooth headset profile (HFP/HSP, the tinny "phone call"
  sound and the aids as mic) is switched off. BlueZ is always pairable and
  allows re-pairing.
- **Why:** Connecting failed with "Abgelehnt" and needed manual re-pairing:
  the adapter was not pairable, so the pairing was never bonded (no stored
  key), and BlueZ also tried the headset profile, which the aids refuse
  ("Hands-Free ... Connection refused"), failing the whole connect. After
  a Hyprland crash + login the aids came back on the headset profile
  (unintelligible); with HFP gone that profile no longer exists. The key
  showed "connected" from BlueZ alone while there was no sound. The owner
  wants the aids only, also for private content, so a silent output beats
  any speaker fallback; speakers still work when picked by hand. HFP is off
  for every Bluetooth device (there is no BT headset that needs a mic).
  Pairing runs on the host because it needs bluetoothctl's agent.
  Also fixed for this and the Clips key: `flatpak-spawn --host` started
  the command in the app's folder (/app/bin/StreamController), which does
  not exist on the host, so both keys failed ("Fehler"); now `--directory=/`.
- **Files:** `modules/nixos/bluetooth.nix`, `modules/nixos/default.nix`,
  `modules/nixos/audio.nix`, `modules/home/bluetooth.nix`,
  `modules/home/dotfiles/streamcontroller/hearing-aids/`,
  `modules/home/dotfiles/streamcontroller/clips/host.py`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-23 — Clip the last 10 minutes (replay buffer + deck key)

- **What:** gpu-screen-recorder now runs as user service `clip-replay` and
  always keeps the last 10 minutes of all three monitors (side by side in
  one video at native resolution, AV1 50 Mbit/s, 30 fps, desktop sound +
  mic). `clip save` or the new Stream Deck key (middle row, left; history
  symbol) writes them to `~/Videos/Clips`; a notification with an
  "Ansehen" button follows. Double press opens the newest clip in the new
  mpv setup (mouse wheel zooms towards the pointer, drag moves, `r`
  resets), 30 s before its end. Holding the key 0.8 s switches the buffer
  off/on (struck through = off).
  Key feedback like the hearing aids key: spinner, green, or red twice.
- **Why:** Owner wants to look back at things that vanished from the screen
  quickly. gpu-screen-recorder encodes on the GPU (AMD VCN), so it runs all
  the time at almost no CPU cost; all monitors go into one video so no
  screen is missed. Owner wants to zoom into text, hence native resolution
  and AV1 (sharper than HEVC at the same rate; RDNA3 encodes it). Buffer in
  RAM with a constant bitrate (50 Mbit/s, about 3.75 GB) instead of on disk,
  which would write ~1.4 TB a day to the SSD. No media player was
  installed, so mpv came along (built-in positioning script, no add-ons). KMS capture needs the
  setcap wrapper from `programs.gpu-screen-recorder` (no password prompt).
  The deck plugin calls the host `clip` through `flatpak-spawn --host`,
  which the Flatpak already may do.
- **Files:** `modules/nixos/clips.nix`, `modules/nixos/default.nix`,
  `modules/home/clips.nix`, `modules/home/mpv.nix`, `modules/home/default.nix`,
  `modules/home/streamcontroller.nix`,
  `modules/home/dotfiles/streamcontroller/clips/`,
  `modules/home/dotfiles/streamcontroller/layout/pages/ main.json`,
  `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-23 — Naga side buttons 1-3 as hotbar keys in Roblox; xremap fixed

- **What:** In Roblox (Sober) the Naga V2's side buttons 1-3 send 1-3
  instead of numpad 1-3; elsewhere they stay numpad keys. xremap now runs
  with `watch = true` and `Restart=on-failure` from the config.
- **Why:** Roblox's hotbar only listens to the number row. The remap is
  limited to Sober so other games and apps that use the numpad mapping keep
  it. xremap had not been running at all since ~2026-12-20: a hand-made
  override pinned a garbage-collected xremap path (MANUAL-CHANGES.md). The
  override's `--watch`/restart behaviour is now in `xremap.nix` (needed for
  the Bluetooth mouse, whose keyboard device reappears on reconnect) and the
  override is disabled. Tested: xremap parses the new config and grabs
  "Naga V2 HS Keyboard". Not tested: that the side buttons really send
  KP1-KP3 (the owner said numpad; not captured).
- **Files:** `modules/nixos/xremap.nix`, `MANUAL-CHANGES.md`
- **By:** Claude (Opus 5.5)

## 2026-12-22 — Firefox menu driven by JavaScript (fx-autoconfig)

- **What:** Firefox can now run own JavaScript for its interface
  (fx-autoconfig). The floating menu looks the same, but `menu.uc.js`
  opens and closes it: the Insert key toggles it, Escape or a click into
  the page closes it and throws away half-typed text. Insert is caught by
  Firefox before the web page sees it, so no page can swallow it (a
  fx-autoconfig `<key>` shortcut was tried first and never fired). Ctrl+L
  is left as Firefox has it and opens the menu too. Like the old CSS, the
  menu shows exactly while Firefox's URL dropdown is open: showing it on
  URL bar focus looked detached after switching back to the window (focus
  comes back, the dropdown does not, and the dropdown paints the surface
  joining pill and bar).
  Extension popups, the puzzle-piece panel and downloads now open centered
  on the pill instead of next to their button (the fixed
  `margin-left: 175px` is only the no-JS fallback now), look like the pill
  (white, round corners), and extension popups get Firefox's own subview
  header "<- Name" whose Back button returns to the menu. Firefox never
  shows extension popups as a subview inside another menu (their
  panelview sets `disallowSubView`), so that was not forced; instead the
  script wraps `PanelMultiView.openPopup` to choose anchor and position.
  For now the script logs each step to `~/.cache/firefox-menu.log`
  (`DEBUG` at the top of `menu.uc.js`) to check the key arrives.
  A slide-in animation was tried and removed again: since Firefox 162 the
  URL dropdown is a top-layer popover that ignores the toolbox's
  opacity/translate, so the two halves moved separately.
  Found on the way: the xremap user service has not started since at
  least 2026-12-20 (see MANUAL-CHANGES.md, xremap override), so the old
  ^ -> Ctrl+L remap did nothing. The owner wants Insert inside Firefox
  instead; xremap itself is left untouched here.
- **Why:** Owner wants to build more into the menu than CSS can do (it can
  only hide and move Firefox's own parts). Other browsers were rejected:
  extensions must keep working, so it has to be Firefox-based, and the owner
  wants to keep this Firefox. Zen was offered, but its mods are CSS too.
  Safety: if the script does not load, userChrome.css falls back to the old
  `:has(#urlbar[open])` logic by itself. `jsMenu = false` in `firefox.nix`
  gives back exactly the old Firefox package (same derivation, checked).
  fx-autoconfig is pinned to a commit with a hash, not fetched from master.
- **Files:** `modules/home/firefox.nix`,
  `modules/home/dotfiles/firefox/userChrome.css`,
  `modules/home/dotfiles/firefox/JS/menu.uc.js`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-22 — SUPER+L lock screen (hyprlock)

- **What:** SUPER+L locks the screen. Every monitor shows a blurred picture
  of itself, the main monitor (DP-2) has clock, date and password field.
  The session and all apps keep running; the normal password unlocks.
  No automatic lock on idle.
- **Why:** Owner wanted a quick lock that does not end the session. hyprlock
  over a self-made Quickshell lock: a bug in a self-made lock can leave the
  screen stuck locked, hyprlock is the tested standard. Idle lock (hypridle)
  left out, owner only asked for locking by hand. That is also why the
  system side only adds the PAM service: NixOS `programs.hyprlock.enable`
  switches hypridle on as well.
- **Files:** `modules/nixos/hyprlock.nix`, `modules/nixos/default.nix`,
  `modules/home/hyprlock.nix`, `modules/home/default.nix`,
  `modules/home/dotfiles/hypr/settings/keybinds.lua`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-22 — Workspaces only shown on the main monitor

- **What:** The bar shows workspace pills only on the main monitor (DP-2).
  The side monitors show none, and the left one no longer starts on a
  stray workspace 10.
- **Why:** The side monitors showed "10" and "5" (left) and "6" (right),
  but only the main monitor is meant to have workspaces. Two causes: the bar
  drew each monitor's workspaces (11/12 labelled 5/6), and 11/12 were not
  marked `default`, so at start Hyprland gave DP-1 the first free number (10).
  SUPER+5 / SUPER+6 for the side monitors stay as they were.
- **Files:** `modules/home/dotfiles/hypr/settings/monitors.lua`,
  `modules/home/dotfiles/quickshell/bar/Bar.qml`
- **By:** Claude (Opus 5.5)

## 2026-12-22 — Every start defaults to hearing aids + USB mic

- **What:** After every start the default output is the hearing aids and
  the default input is the USB PnP mic, without pavucontrol. If the
  hearing aids connect later, they become the output as soon as they are
  there. Anything picked by hand afterwards stays until the next start;
  nothing is hidden, locked or switched back.
- **Why:** Owner wants a fixed starting point but full freedom afterwards.
  Done with a top `priority.session` for both devices plus
  `node.restore-default-targets = false` (WirePlumber no longer brings back
  the last session's default) and `node.stream.restore-target = false`
  (apps don't go back to a device they were moved to earlier). Rejected
  after a first draft: hiding all other devices (allow-list) and switching
  off the Bluetooth headset profile (A2DP only); owner wants every device
  to stay usable and Bluetooth to behave as before.
- **Files:** `modules/nixos/audio.nix`, `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-22 — Full mute + hidden Discord-only mute on the deck

- **What:** New StreamController plugin "Microphone" with two keys. Bottom
  right: Full Mute, mutes every real microphone on the PC (also the hearing
  aids' mic). Bottom middle, where the Store MicMute key was: Discord-only
  Mute, mutes only Vesktop's recording stream in PipeWire, so Discord gets
  silence without showing a mute icon or playing the mute sound to others.
  Both keys: no text, microphone icon (Discord-only in a speech bubble),
  struck through while on. The Store plugin MicMute is no longer pinned
  for fresh installs (still installed, just unused).
- **Why:** Owner wants to talk to an AI while in a call without the others
  hearing the mute sound every time, so the mute must not go through
  Discord. Muting the stream (source output) instead of the mic keeps other
  apps hearing you. Discord opens a new stream per call join, hence the
  re-mute every second while on. Full mute mutes all inputs instead of one
  named device, so it also covers the hearing aids' mic; monitors and the
  snd_aloop loopback are skipped (no microphones).
- **Files:** `modules/home/dotfiles/streamcontroller/microphone/`,
  `modules/home/streamcontroller.nix`,
  `modules/home/dotfiles/streamcontroller/layout/pages/ main.json`,
  `README.md`
- **By:** Claude (Opus 5.5)

## 2026-12-22 — Discord deafen key gets a real icon

- **What:** The Deafen key shows headphones instead of an "i" and no more
  "Deafen" text; struck through while deafened, faint while Vesktop is not
  reachable (Mute key likewise with a microphone). The Vesktop bridge has a
  new `/state` endpoint (mute/deafen read from Discord's buttons), polled
  every 2 s, so a click in Discord itself also shows on the deck.
- **Why:** Owner disliked the missing logo and the label. Same look as the
  hearing aids key (white, struck through when "off"). Drawn with Pillow
  like that key, no icon files. Without `/state` (old bridge still loaded
  in a running Vesktop) the key falls back to tracking its own presses.
- **Files:** `modules/home/dotfiles/streamcontroller/discord-deafen/`
  (`icons.py`, `toggle_key.py`, `vesktop_bridge.py`, both actions,
  `vesktop/vencord-bridge.js`, `assets/`, `README.md`)
- **By:** Claude (Opus 5.5)

## 2026-12-22 — Stream Deck key connects the hearing aids

- **What:** New StreamController plugin "Hearing Aids" on the bottom-left
  key. A press pulls the paired hearing aids (R-Unitron, 80:28:3C:E8:C5:96)
  over to the PC via BlueZ: turning circle while it works, the label shows
  the step (Suche…, Gefunden nah/mittel/weit, Verbinde…), green for a moment
  on success, two red blinks plus the reason on failure. Idle it looks like
  the other keys, no text: Bluetooth rune with a dot on each side when
  connected, struck through when not (owner's wish, modelled on the Nerd
  Font icons bluetooth-connect/-off, instead of a Verbunden label). The StreamController Flatpak gets `org.bluez`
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
