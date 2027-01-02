# modules/home/spotify.nix
# Spotify with Spicetify, plus two additions:
#
# - Marketplace: a "Marketplace" entry inside Spotify where themes, extensions
#   and CSS snippets are installed and configured by clicking. What is picked
#   there is stored in Spotify's own app data (not here), so it survives
#   rebuilds but not a reinstall: use the backup in the Marketplace settings
#   (export / import) for that.
# - AI Playlists (github.com/ganfay/spotify-ai): an AI agent for playlists, a
#   duplicate finder and looks (AI Playlists -> Appearance). Requests to the
#   agent leave the PC: by default through the author's server to Google Gemini
#   (or a fallback provider), with an own API key straight to that provider.
#
# Its installer only knows apt, so the files are taken from the repo directly.
# Left out on purpose:
# - its self-updater, which downloads new code and runs it inside Spotify.
#   Update by hand instead: new tag in `rev`, new `hash`.
# - its ad blocker, which also switches the client to a "premium" state.
#
# Marketplace only installs themes when the built-in theme is called
# "marketplace", so the AI Playlists theme (Spotify's stock colours until a look
# is chosen) goes by that name. A Marketplace theme replaces its stylesheet:
# use either a Marketplace theme or an Appearance look, not both.
# Custom apps cannot be installed by clicking, they go into enabledCustomApps:
# https://gerg-l.github.io/spicetify-nix/custom-apps
{ pkgs, inputs, ... }:

let
  spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  spotifyAi = pkgs.fetchFromGitHub {
    owner = "ganfay";
    repo = "spotify-ai";
    rev = "e09a97c6a78ce14a5a66fe5c6931b43df421754c"; # v0.4.3
    hash = "sha256-Qh7Gbk5C0aWqH9Lnf3tJNc+WUU+DhI/PVhH+CMaJNEA=";
  };
  release = "${spotifyAi}/agent/release";

  # Startup extension (looks, stage mode) with the updater's address blanked:
  # its check then fails silently and nothing is ever downloaded.
  spotifyAiCore = pkgs.runCommand "spotify-ai-core" { } ''
    mkdir $out
    substitute ${release}/spotify-ai-core.js $out/spotify-ai-core.js \
      --replace-fail "https://api.github.com/repos/" "about:blank#updater-off/"
  '';
in
{
  imports = [ inputs.spicetify-nix.homeManagerModules.spicetify ];

  # Installs the patched Spotify itself - don't add pkgs.spotify anywhere.
  programs.spicetify = {
    enable = true;
    enabledCustomApps = [
      spicePkgs.apps.marketplace
      {
        name = "ai-playlists";
        src = "${release}/ai-playlists";
      }
    ];
    enabledExtensions = [
      {
        name = "spotify-ai-core.js";
        src = spotifyAiCore;
      }
    ];
    theme = {
      name = "marketplace";
      src = "${release}/theme";
      injectThemeJs = false; # the theme has no script
    };
    colorScheme = "base";
  };
}
