# hosts/nixos/default.nix
# This is the front door of your house.
# It says: "I am house nixos" and lists which boxes to load.
{ config, pkgs, inputs, lib, ... }:
let
  # GPT partition names. scripts/einrichtung.sh creates them with exactly
  # these names, so a fresh install boots without touching any config. UUIDs
  # (what hardware-configuration.nix uses) change with every reformat.
  rootPart = "/dev/disk/by-partlabel/root";
  efiPart = "/dev/disk/by-partlabel/EFI";
in
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/nixos
  ];

  # Mount by partition name instead of the generated UUIDs (that file is
  # never hand-edited, so the devices are overridden here).
  fileSystems."/".device = lib.mkForce rootPart;
  fileSystems."/home".device = lib.mkForce rootPart;
  fileSystems."/nix".device = lib.mkForce rootPart;
  fileSystems."/boot".device = lib.mkForce efiPart;

  # Host name - same as before: networking.hostName = "nixos"
  networking.hostName = "nixos";

  hardware.bluetooth.enable = true;

  # Do NOT change this - from configuration.nix:157
  system.stateVersion = "26.05";
}
