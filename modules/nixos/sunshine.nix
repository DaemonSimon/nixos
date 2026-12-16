# modules/nixos/sunshine.nix
# Sunshine - game streaming host (Moonlight-Client)
{ ... }:
{
  services.sunshine = {
    enable = true;
    autoStart = false;
    capSysAdmin = true;
    openFirewall = true;
  };
}
