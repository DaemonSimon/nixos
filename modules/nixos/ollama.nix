# modules/nixos/ollama.nix
# Ollama - runs language models on this PC, without any online service.
#
# Used by the Reddit userscript in ~/Claude-Projekte/reddit, which asks it to
# sort posts. Listens on 127.0.0.1:11434 only, so nothing else on the network
# can reach it. A model sits in the graphics memory only while it is in use;
# the userscript lets it go after 3 minutes.
#
# Workaround: pinned to 0.40.21. ollama-vulkan 0.40.26 in nixpkgs tries to
# download shaderc during the build, which the Nix sandbox blocks, so the whole
# system update failed. Once https://github.com/NixOS/nixpkgs/pull/606755 is in
# nixos-unstable: remove `pinned` and go back to pkgs.ollama-vulkan.
{ pkgs, ... }:

let
  # About 6.6 GB, kept in /var/lib/private/ollama/models. If it is missing there
  # (fresh install), it is downloaded in the background at full line speed:
  # switch the limiter in the bar on first (traffic-shaping.nix). Progress:
  # journalctl -fu ollama-model-loader
  # The userscript has the same name in AI_MODEL: change both together.
  model = "huihui_ai/qwen3.5-abliterated:9b";

  # nixos-unstable from 2026-12-09, an older state with an Ollama that works.
  # It comes ready-made from cache.nixos.org. Only Ollama uses this.
  pinned = import (builtins.fetchTarball {
    url = "https://github.com/nixos/nixpkgs/archive/a349d4b3ce421fa2a68b233bf13609665ebf0884.tar.gz";
    sha256 = "sha256-CiN1yJeCXmymj87irCF6TEvUCqZU7dRwN0C91bQ5t/Y=";
  }) { inherit (pkgs.stdenv.hostPlatform) system; };
in
{
  services.ollama = {
    enable = true;
    # Vulkan works on the RX 9070 XT as it is and is much smaller than ROCm.
    package = pinned.ollama-vulkan;
    loadModels = [ model ];
    # Requests from a browser extension (Violentmonkey) are refused by default.
    # Websites stay locked out.
    environmentVariables.OLLAMA_ORIGINS = "moz-extension://*";
  };
}
