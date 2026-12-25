# modules/nixos/hibernate.nix
# Hibernation (RAM written to disk, PC off, everything open again after
# power on), used by modules/home/away-lock.nix: after 1 h away the PC goes
# to standby, and after 1 more hour in standby it hibernates
# (suspend-then-hibernate, HibernateDelaySec).
#
# Its own swap file, separate from the 8 GiB /swapfile in
# hosts/nixos/hardware-configuration.nix: 32 GiB, so all of the RAM (31 GiB)
# fits, and higher priority so systemd writes the image there.
#
# The boot has to find the image: resumeDevice is the btrfs root partition
# and resume_offset where the file starts on it. The offset changes whenever
# the file is created anew (e.g. other size): `hibernate-offset` (root,
# at boot) computes it and writes /run/hibernate-offset; if it does not match
# the kernel parameter below, /run/hibernate-ok is missing and away-lock only
# uses plain standby (and the log says so). Then put the new number here.
{ lib, pkgs, ... }:

let
  swapFile = "/var/lib/hibernate.swap";
  root = "/dev/disk/by-uuid/02b5e41e-9251-4a79-8e83-7d5e830cb604";
  resumeOffset = 269884127; # from /run/hibernate-offset (2026-12-24)
in
{
  swapDevices = [{
    device = swapFile;
    size = 32 * 1024; # MiB
    priority = 10;
  }];

  boot.resumeDevice = root;
  boot.kernelParams = lib.optional (resumeOffset != null) "resume_offset=${toString resumeOffset}";

  systemd.sleep.settings.Sleep.HibernateDelaySec = "1h";

  systemd.services.hibernate-offset = {
    description = "Check that the boot knows where the hibernation image goes";
    wantedBy = [ "multi-user.target" ];
    after = [ "swap.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      rm -f /run/hibernate-ok
      offset=$(${pkgs.btrfs-progs}/bin/btrfs inspect-internal map-swapfile -r ${swapFile})
      echo "$offset" > /run/hibernate-offset
      chmod 644 /run/hibernate-offset
      wanted=$(sed -n 's/.*resume_offset=\([0-9]*\).*/\1/p' /proc/cmdline)
      if [ "$offset" = "$wanted" ]; then
        touch /run/hibernate-ok
        echo "hibernation ready (offset $offset)"
      else
        echo "hibernation NOT ready: file at offset $offset, boot has '$wanted' (modules/nixos/hibernate.nix)"
      fi
    '';
  };
}
