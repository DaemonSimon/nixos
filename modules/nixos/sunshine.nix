# modules/nixos/sunshine.nix
# Sunshine - game streaming host (Moonlight-Client)
{ ... }:
{
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
  };
}
