# modules/nixos/ollama.nix
# Ollama - runs language models on this PC, without any online service.
#
# Used by the Reddit userscript in ~/Claude-Projekte/reddit, which asks it to
# sort posts. Listens on 127.0.0.1:11434 only, so nothing else on the network
# can reach it. A model sits in the graphics memory only while it is in use;
# the userscript lets it go after 3 minutes.
{ pkgs, ... }:

let
  # About 6.6 GB, kept in /var/lib/private/ollama/models. If it is missing there
  # (fresh install), it is downloaded in the background at full line speed:
  # switch the limiter in the bar on first (traffic-shaping.nix). Progress:
  # journalctl -fu ollama-model-loader
  # The userscript has the same name in AI_MODEL: change both together.
  model = "huihui_ai/qwen3.5-abliterated:9b";
in
{
  services.ollama = {
    enable = true;
    # Vulkan works on the RX 9070 XT as it is and is much smaller than ROCm.
    package = pkgs.ollama-vulkan;
    loadModels = [ model ];
    # Requests from a browser extension (Violentmonkey) are refused by default.
    # Websites stay locked out.
    environmentVariables.OLLAMA_ORIGINS = "moz-extension://*";
  };
}
