# modules/home/unitron.nix
# Hearing aids remote control from the PC: drives the Unitron "Remote Plus"
# app on the phone over ADB, hidden on a virtual display (nothing shows on
# the phone). The phone must be awake: asleep (screen off) Android pauses
# the app, so `unitron` wakes it first (its screen lights up briefly).
# Code and details: scripts/unitron.py.
#
#   unitron status | step L|R|B +1|-1 | mute L|R|all | show
#   unitron-display   user service holding the hidden display; started on
#                     demand by `unitron`, stops after 15 min without use.
#
# Used by the Stream Deck hearing aids menu (dotfiles/streamcontroller/
# hearing-aids, top right key on the main page). Needs the same ADB link as
# modules/home/phone-audio.nix (wireless debugging or USB cable).
{ pkgs, ... }:
let
  unitronPy = pkgs.writers.writePython3Bin "unitron-py" {
    libraries = [ pkgs.python3Packages.pillow ];
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ../../scripts/unitron.py);

  # Fixed PATH: the Stream Deck runs it via flatpak-spawn with a bare PATH.
  unitron = pkgs.writeShellScriptBin "unitron" ''
    export PATH=${pkgs.lib.makeBinPath [ pkgs.android-tools pkgs.scrcpy pkgs.systemd ]}:$PATH
    exec ${unitronPy}/bin/unitron-py "$@"
  '';
in
{
  home.packages = [ unitron ];

  systemd.user.services.unitron-display = {
    Unit.Description = "Hidden phone display with the Unitron Remote Plus app";
    Service = {
      ExecStart = "${unitron}/bin/unitron serve";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
