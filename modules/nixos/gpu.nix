# modules/nixos/gpu.nix
# Keeps the RX 9070 from taking the whole desktop down.
#
# Problem (4x, 2026-12-20 to 12-26, kernels 6.18 and 7.4): the card's second copy
# engine hangs ("ring sdma1 timeout"), resetting only that engine fails, so
# the driver resets the whole GPU. The video memory is lost, and Hyprland
# and every app using the GPU crash. Hyprland cannot survive that.
#
# 1. Workaround: the kernel log names no program for these hangs, so the
#    stuck job came from the driver itself. On 6.18 the only such jobs on
#    sdma1 are GPU page table updates. vm_update_mode=3 lets the CPU do
#    those instead. Needs Resizable BAR on (it is). Likely, not proven, to be
#    the cure: if "ring sdma1 timeout" shows up again, remove it.
# 2. Evidence: the driver's crash dump disappears after about 5 minutes.
#    It is copied to /var/log/gpu-crash (root only, newest 5) for a bug
#    report at https://gitlab.freedesktop.org/drm/amd/-/issues
{ pkgs, ... }:

let
  dumpDir = "/var/log/gpu-crash";
  keep = 5; # number of dumps to keep

  # $1 = devcoredump device name, e.g. devcd1
  saveDump = pkgs.writeShellScript "gpu-crash-dump" ''
    set -eu
    dev="/sys/class/devcoredump/$1"
    driver=$(${pkgs.coreutils}/bin/basename "$(${pkgs.coreutils}/bin/readlink -f "$dev/failing_device/driver")")
    [ "$driver" = amdgpu ] || exit 0 # Wi-Fi etc. use the same mechanism

    name="${dumpDir}/$(${pkgs.coreutils}/bin/date +%Y-%m-%d_%H-%M-%S)"
    ${pkgs.coreutils}/bin/cat "$dev/data" > "$name.dump"
    ${pkgs.coreutils}/bin/sleep 10 # let the reset finish, so the log has it too
    ${pkgs.systemd}/bin/journalctl -k -b --since "-2min" --no-pager > "$name.log"

    for ext in dump log; do
      ${pkgs.coreutils}/bin/ls -1t ${dumpDir}/*."$ext" \
        | ${pkgs.coreutils}/bin/tail -n +${toString (keep + 1)} \
        | ${pkgs.findutils}/bin/xargs -r ${pkgs.coreutils}/bin/rm -f --
    done
  '';
in
{
  boot.kernelParams = [ "amdgpu.vm_update_mode=3" ];

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="devcoredump", TAG+="systemd", ENV{SYSTEMD_WANTS}+="gpu-crash-dump@%k.service"
  '';

  systemd.services."gpu-crash-dump@" = {
    description = "Save the GPU crash dump of %i";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${saveDump} %i";
      LogsDirectory = "gpu-crash";
      LogsDirectoryMode = "0700";
      UMask = "0077";
    };
  };
}
