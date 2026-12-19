# modules/nixos/update.nix
# installs the `update` command (scripts/update.sh) system-wide, lets simon
# run `sudo update` without a password, and a systemd unit so the quickshell
# bar can run it in the background
{ pkgs, ... }:
let
  update = pkgs.writeShellScriptBin "update" (builtins.readFile ../../scripts/update.sh);
in
{
  environment.systemPackages = [ update ];

  # `sudo update` (with or without -slim) runs without a password prompt.
  # Only this one command - everything else still asks.
  security.sudo.extraRules = [
    {
      users = [ "simon" ];
      commands = [
        {
          command = "/run/current-system/sw/bin/update";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  systemd.tmpfiles.rules = [ "f /var/log/nixos-update.log 0644 root root -" ];

  # started from the bar: systemctl start --no-block nixos-update (polkit asks for the password)
  systemd.services.nixos-update = {
    # switch-to-configuration must not stop the unit it is running in
    # (otherwise it kills itself mid-activation) - same as nixos-upgrade.service
    restartIfChanged = false;
    stopIfChanged = false;
    description = "NixOS system update (scripts/update.sh)";
    path = [ "/run/current-system/sw" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${update}/bin/update";
      StandardOutput = "truncate:/var/log/nixos-update.log";
      StandardError = "inherit";
      UMask = "0022";
      TimeoutStartSec = "infinity";
    };
  };
}
