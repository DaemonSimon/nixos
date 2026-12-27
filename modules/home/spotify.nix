# modules/home/spotify.nix
# Spotify with Spicetify and its Marketplace built in: a "Marketplace" entry
# inside Spotify where themes, extensions and CSS snippets are installed and
# configured by clicking. What is picked there is stored in Spotify's own app
# data (not here), so it survives rebuilds but not a reinstall: use the backup
# in the Marketplace settings (export / import) for that.
#
# Marketplace only installs themes when the built-in theme is called
# "marketplace", hence the empty placeholder theme below.
# Custom apps cannot be installed by clicking, they go into enabledCustomApps:
# https://gerg-l.github.io/spicetify-nix/custom-apps
{ pkgs, inputs, ... }:

let
  spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  # Same empty color scheme the official Marketplace installer creates.
  marketplaceTheme = pkgs.writeTextDir "color.ini" ''
    [Marketplace]
  '';
in
{
  imports = [ inputs.spicetify-nix.homeManagerModules.spicetify ];

  # Installs the patched Spotify itself - don't add pkgs.spotify anywhere.
  programs.spicetify = {
    enable = true;
    enabledCustomApps = [ spicePkgs.apps.marketplace ];
    theme = {
      name = "marketplace";
      src = marketplaceTheme;
    };
  };
}
