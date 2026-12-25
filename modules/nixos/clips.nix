# modules/nixos/clips.nix
# System side of the "clip the last 10 minutes" replay buffer
# (modules/home/clips.nix).
#
# gpu-screen-recorder captures monitors through KMS, which needs a small
# helper (gsr-kms-server) with extra capabilities. This installs it as a
# setcap wrapper in /run/wrappers/bin, so recording starts without a
# password prompt.
{ ... }:

{
  programs.gpu-screen-recorder.enable = true;
}
