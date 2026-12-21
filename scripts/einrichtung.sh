#!/usr/bin/env bash
# scripts/einrichtung.sh
# Sets this PC up from scratch, run from a NixOS USB stick (any live ISO).
# Nothing is needed but an internet connection (cable works by itself):
#
#   curl -L nix.ossevorth.cc | sudo bash
#
# nix.ossevorth.cc is a Cloudflare redirect rule (domain ossevorth.cc) to
#   https://raw.githubusercontent.com/DaemonSimon/nixos/main/scripts/einrichtung.sh
# Long form, if the domain is ever gone:
#   curl -L https://raw.githubusercontent.com/DaemonSimon/nixos/main/scripts/einrichtung.sh | sudo bash
#
# All questions come first, then it runs on its own until the reboot:
#   questions: which disk + "LÖSCHEN", simon's password (twice), Tresor
#              passphrase. The Tresor (secrets/tresor.age, see
#              modules/home/tresor.nix) is downloaded and opened right away,
#              into RAM, so a wrong passphrase shows up before anything is
#              wiped. Skippable.
#   then:      partitions the disk (EFI 1 GiB + btrfs root, with the GPT names
#              hosts/nixos/default.nix mounts, subvolumes home + nix), clones
#              this repo to /etc/nixos (public, no login), nixos-install (same
#              binary caches as modules/nixos/nix.nix), sets the password,
#              puts the Tresor files into /home/simon, reboots.
#
# Not automatic: logins in apps (Discord, Steam, Spotify, Firefox), Bluetooth
# pairing, KDE Connect pairing.
set -euo pipefail

# Everything runs inside main(), so bash has read the whole script before
# anything starts. Needed for `curl ... | sudo bash`: otherwise a command
# could eat the rest of the script from stdin.
main() {

# ---- settings (match the config) -------------------------------------------
REPO="DaemonSimon/nixos"
BRANCH="main"
HOST="nixos"                     # nixosConfigurations.<HOST> in flake.nix
USER_NAME="simon"                # users.users.<name> in modules/nixos/users.nix
EFI_LABEL="EFI"                  # same names as hosts/nixos/default.nix
ROOT_LABEL="root"
EFI_SIZE="+1G"
# extra binary caches, same as modules/nixos/nix.nix (else Star Citizen bits build from source)
SUBSTITUTERS="https://nix-citizen.cachix.org"
TRUSTED_KEYS="nix-citizen.cachix.org-1:lPMkWc2X8XD4/7YPEEwXKKBg+SVbYTVrAaLA2wQTKCo="
REBOOT_AFTER=20                  # seconds of countdown before the automatic reboot

REPO_URL="https://github.com/$REPO.git"
TRESOR_URL="https://raw.githubusercontent.com/$REPO/$BRANCH/secrets/tresor.age"
TRESOR_TMP="/tmp/einrichtung-tresor"   # /tmp is RAM on the live stick

NIX=(nix --extra-experimental-features "nix-command flakes")
# run a tool from nixpkgs, whether or not the live ISO ships it
tool() { local pkg="$1"; shift; "${NIX[@]}" shell "nixpkgs#$pkg" --command "$@"; }

say()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
fail() { printf '\n\033[1;31mFehler: %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || fail "bitte mit sudo starten (siehe Kopf dieses Skripts)."
command -v nixos-install >/dev/null || fail "das läuft nur vom NixOS-USB-Stick aus."
# stdin is the script itself (curl | bash), so answers come from the terminal
exec 3</dev/tty
ask()        { local a; read -r -u 3 -p "$1" a; printf '%s' "$a"; }
ask_secret() { local a; read -r -s -u 3 -p "$1" a; echo >&2; printf '%s' "$a"; }

# ---- internet --------------------------------------------------------------
say "Prüfe Internet"
curl -fsS --max-time 10 https://github.com >/dev/null \
  || fail "kein Internet. Kabel einstecken, oder WLAN mit: nmcli device wifi connect <Name> password <Passwort>"

# ============================================================================
# QUESTIONS: everything the script needs, asked up front
# ============================================================================

# ---- Q1: disk --------------------------------------------------------------
say "Frage 1/3: Festplatte"
lsblk -dpno NAME,SIZE,MODEL,TRAN -e 7,11 | grep -v usb || true
default_disk="$(lsblk -dpno NAME,TRAN,TYPE -e 7,11 | awk '$3=="disk" && $2=="nvme"{print $1; exit}')"
disk="$(ask "Auf welche Platte installieren? Enter = ${default_disk:-keine Vorgabe}: ")"
disk="${disk:-$default_disk}"
[ -b "$disk" ] || fail "$disk ist keine Festplatte."
echo
echo "ALLES auf $disk wird gelöscht:"
lsblk -po NAME,SIZE,FSTYPE,LABEL "$disk"
[ "$(ask 'Zum Bestätigen LÖSCHEN eintippen: ')" = "LÖSCHEN" ] || fail "abgebrochen, nichts verändert."

# ---- Q2: user password -----------------------------------------------------
say "Frage 2/3: Passwort für $USER_NAME (zum Anmelden)"
while true; do
  pw1="$(ask_secret 'Passwort: ')"
  pw2="$(ask_secret 'Nochmal: ')"
  if [ -z "$pw1" ]; then echo "Darf nicht leer sein."
  elif [ "$pw1" != "$pw2" ]; then echo "Stimmt nicht überein, nochmal."
  else break; fi
done
user_pw="$pw1"; unset pw1 pw2

# ---- Q3: Tresor ------------------------------------------------------------
say "Frage 3/3: Tresor-Passwort (GitHub-Login, Bot-Token)"
rm -rf "$TRESOR_TMP"; mkdir -p "$TRESOR_TMP"; chmod 700 "$TRESOR_TMP"
if curl -fsSL "$TRESOR_URL" -o "$TRESOR_TMP.age"; then
  until tool age age --decrypt "$TRESOR_TMP.age" | tar -xf - -C "$TRESOR_TMP"; do
    if [ "$(ask 'Falsches Passwort. Nochmal? J/n: ')" = "n" ]; then
      echo "Tresor übersprungen. Später nachholen mit: tresor-laden"
      rm -rf "${TRESOR_TMP:?}"/*; break
    fi
  done
  rm -f "$TRESOR_TMP.age"
else
  echo "Kein Tresor auf GitHub gefunden, übersprungen."
fi

say "Alle Fragen beantwortet. Ab jetzt läuft alles von allein, das dauert eine Weile."

# ============================================================================
# HANDS OFF: from here on no more questions
# ============================================================================

# ---- partitions ------------------------------------------------------------
say "Partitioniere $disk"
umount -R /mnt 2>/dev/null || true
tool gptfdisk sgdisk --zap-all "$disk"
tool gptfdisk sgdisk \
  -n1:0:"$EFI_SIZE" -t1:ef00 -c1:"$EFI_LABEL" \
  -n2:0:0           -t2:8300 -c2:"$ROOT_LABEL" "$disk"
udevadm settle
part() { lsblk -lnpo NAME,PARTLABEL "$disk" | awk -v l="$1" '$2==l{print $1}'; }
efi="$(part "$EFI_LABEL")"; root="$(part "$ROOT_LABEL")"
[ -b "$efi" ] && [ -b "$root" ] || fail "Partitionen nicht gefunden."

tool dosfstools mkfs.fat -F 32 -n "$EFI_LABEL" "$efi"
tool btrfs-progs mkfs.btrfs -f -L "$ROOT_LABEL" "$root"

# same layout as now: / is the top level, home and nix are subvolumes
mount "$root" /mnt
tool btrfs-progs btrfs subvolume create /mnt/home
tool btrfs-progs btrfs subvolume create /mnt/nix
umount /mnt
mount "$root" /mnt
mkdir -p /mnt/home /mnt/nix /mnt/boot
mount -o subvol=home "$root" /mnt/home
mount -o subvol=nix  "$root" /mnt/nix
mount -o fmask=0077,dmask=0077 "$efi" /mnt/boot

# ---- config ----------------------------------------------------------------
say "Lade die Config von GitHub"
tool git git clone --branch "$BRANCH" "$REPO_URL" /mnt/etc/nixos

# ---- install ---------------------------------------------------------------
say "Installiere NixOS"
nixos-install --flake "/mnt/etc/nixos#$HOST" --no-root-passwd \
  --option extra-substituters "$SUBSTITUTERS" \
  --option extra-trusted-public-keys "$TRUSTED_KEYS" </dev/null

# ---- password --------------------------------------------------------------
say "Setze Passwort für $USER_NAME"
printf '%s:%s\n' "$USER_NAME" "$user_pw" | nixos-enter --root /mnt -c chpasswd
unset user_pw

# ---- Tresor files + ownership ----------------------------------------------
home="/mnt/home/$USER_NAME"
mkdir -p "$home"
if [ -n "$(ls -A "$TRESOR_TMP" 2>/dev/null)" ]; then
  say "Lege Tresor-Dateien ab"
  cp -a "$TRESOR_TMP/." "$home/"
fi
rm -rf "$TRESOR_TMP"
uid="$(nixos-enter --root /mnt -c "id -u $USER_NAME" 2>/dev/null | tail -1)"
gid="$(nixos-enter --root /mnt -c "id -g $USER_NAME" 2>/dev/null | tail -1)"
chown -R "${uid:-1000}:${gid:-100}" "$home" /mnt/etc/nixos
chmod 600 "$home/.config/limiter-bot/env" 2>/dev/null || true

# ---- reboot ----------------------------------------------------------------
say "Fertig. Neustart in $REBOOT_AFTER Sekunden (Strg+C bricht ab). USB-Stick danach abziehen."
sleep "$REBOOT_AFTER"
reboot
}

main "$@"
