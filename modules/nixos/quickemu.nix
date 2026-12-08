{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.quickemu ];

  users.users."simon".extraGroups = [ "kvm" ];

  # Apple-Geräte (iPad/iPhone) per USB an die macOS-VM durchreichen dürfen
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="05ac", MODE="0660", GROUP="kvm"
  '';

  systemd.tmpfiles.rules = [
    "d /home/simon/VMs 0755 simon users -"
  ];
}
