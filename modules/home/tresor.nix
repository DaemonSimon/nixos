# modules/home/tresor.nix
# The "Tresor" (vault): private files (logins, tokens) kept encrypted in this
# public repo, so a fresh install gets them back with one passphrase and no
# login anywhere.
#
#   tresor-speichern   packs the files below from ~ into secrets/tresor.age,
#                      encrypted with a passphrase (age, scrypt). Run it after
#                      a login changed, then `sudo update` to push it.
#   tresor-laden       decrypts it back into ~. scripts/einrichtung.sh does
#                      the same on a fresh install.
#
# The passphrase is the only protection: the file itself is public. Use a
# long one (several words) and don't lose it, nothing can recover it.
{ pkgs, ... }:
let
  # Repo checkout and the encrypted file in it.
  repo = "/etc/nixos";
  vault = "${repo}/secrets/tresor.age";

  # What goes in, relative to the home folder.
  files = [
    ".config/gh/hosts.yml"      # GitHub login (gh + git push, `sudo update`)
    ".config/limiter-bot/env"   # Discord bot token and ids (limiter-bot.nix)
  ];

  age = "${pkgs.age}/bin/age";
  tar = "${pkgs.gnutar}/bin/tar";

  save = pkgs.writeShellScriptBin "tresor-speichern" ''
    set -euo pipefail
    cd "$HOME"
    present=()
    for f in ${toString files}; do
      if [ -e "$f" ]; then present+=("$f"); else echo "fehlt, übersprungen: ~/$f"; fi
    done
    [ ''${#present[@]} -gt 0 ] || { echo "Nichts zu speichern."; exit 1; }

    ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname "${vault}")"
    echo "Tresor-Passwort festlegen (zweimal):"
    ${tar} -cf - "''${present[@]}" | ${age} --passphrase -o "${vault}.new"
    ${pkgs.coreutils}/bin/mv "${vault}.new" "${vault}"
    echo "Gespeichert: ${vault} (''${#present[@]} Dateien). Hochladen mit: sudo update"
  '';

  load = pkgs.writeShellScriptBin "tresor-laden" ''
    set -euo pipefail
    [ -f "${vault}" ] || { echo "Kein Tresor unter ${vault}."; exit 1; }
    echo "Tresor-Passwort:"
    ${age} --decrypt "${vault}" | ${tar} -xf - -C "$HOME"
    ${pkgs.coreutils}/bin/chmod 600 "$HOME/.config/limiter-bot/env" 2>/dev/null || true
    echo "Tresor geöffnet."
  '';
in
{
  home.packages = [ save load ];
}
