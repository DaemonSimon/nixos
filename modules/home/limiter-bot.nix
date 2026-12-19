# modules/home/limiter-bot.nix
# Discord bot that lets the brother book the anti-spike limiter
# (modules/nixos/traffic-shaping.nix) for a time window: `/limit von bis` (pick a
# suggested time or type digits like 19 / 1930 / 19:30, anything else is
# rejected), `/reaktivieren` turns it back
# on after an override. While a window is active the bar shows a lock; clicking
# it asks before overriding (bar/LimiterPopup.qml -> limiter-override), and the
# brother gets a DM when that happens. Bot code: scripts/limiter-bot.py.
#
# The bot is its own account from the Discord Developer Portal, not simon's.
# Secrets stay out of the Nix store (world-readable): the service only starts
# once ~/.config/limiter-bot/env exists (chmod 600):
#   DISCORD_TOKEN=<bot token>
#   BROTHER_ID=<brother's Discord user id>
#   OWNER_ID=<simon's Discord user id>
#   BROTHER_NAME=<name shown in desktop notifications, optional>
# A desktop notification pops up when a window is booked, starts, is
# reactivated or ends.
{ pkgs, ... }:
let
  stateDir = "$HOME/.local/state/limiter-bot"; # same paths as in limiter-bot.py

  bot = pkgs.writers.writePython3Bin "limiter-bot" {
    libraries = [ pkgs.python3Packages.discordpy ];
    flakeIgnore = [ "E501" ]; # long lines (messages) are fine
  } (builtins.readFile ../../scripts/limiter-bot.py);

  # called by the bar popup: mark the current window as overridden, then stop the limiter
  limiter-override = pkgs.writeShellScriptBin "limiter-override" ''
    set -u
    lock="${stateDir}/lock"
    [ -f "$lock" ] || exit 0
    ${pkgs.gnused}/bin/sed -n 2p "$lock" > "${stateDir}/override"
    /run/current-system/sw/bin/systemctl stop traffic-shaping
  '';
in
{
  home.packages = [ limiter-override ];

  systemd.user.services.limiter-bot = {
    Unit = {
      Description = "Discord bot: brother books the anti-spike limiter";
      ConditionPathExists = "%h/.config/limiter-bot/env";
      After = [ "network-online.target" ];
    };
    Service = {
      ExecStart = "${bot}/bin/limiter-bot";
      EnvironmentFile = "%h/.config/limiter-bot/env";
      Environment = [
        "SYSTEMCTL=/run/current-system/sw/bin/systemctl"
        "NOTIFY_SEND=${pkgs.libnotify}/bin/notify-send" # desktop popup when the brother books/starts
      ];
      Restart = "on-failure";
      RestartSec = 30;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
