# modules/nixos/boot.nix
# Paper for how the house starts - the boot loader
{ config, pkgs, ... }:
{
  # Use the systemd-boot EFI boot loader - from configuration.nix:29
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Newest mainline kernel instead of NixOS' default LTS series, so every
  # `sudo update` also brings new major versions (amdgpu fixes for the
  # RX 9070 land there first; on 6.18 LTS the GPU hung twice: "ring sdma1
  # timeout" -> GPU reset -> Hyprland crashed). If a new kernel misbehaves,
  # pick the previous generation in the boot menu.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # ── v4l2loopback kernel module ─────────────────────────
  # Grep for this block if a build dies with "conflicting subpath" or
  # "collision" on a modules.dep / modules.alias path:
  #
  #   error: pkgs.buildEnv error: two given paths contain a conflicting
  #   subpath:
  #     '/nix/store/...-v4l2loopback-0.15.4/lib/modules/<kernel>/modules.alias'
  #     '/nix/store/...-linux-<kernel>-modules/lib/modules/<kernel>/modules.alias'
  #
  # Cause: nix-citizen (modules/nixos/star-citizen.nix) puts v4l2loopback
  # into boot.extraModulePackages. The nixpkgs package ships its own depmod
  # index - modules.dep, modules.alias, modules.symbols, modules.builtin* -
  # inside lib/modules/<version>/, the same place the kernel's own "modules"
  # output keeps its index. Nix will not merge two different files under one
  # path, so system.modulesTree fails to build.
  #
  # Fix: strip the pre-generated index from the v4l2loopback output below.
  # Safe - the aggregator regenerates the real index with depmod, and that
  # index already covers v4l2loopback. This is an upstream nixpkgs bug, so
  # the workaround stays until nixpkgs stops shipping the index.
  # See README.md -> Troubleshooting.
  # Applied to both the default and the latest kernel set (boot.kernelPackages
  # above), whichever is in use.
  nixpkgs.overlays = [
    (final: prev:
      let
        stripIndex = kp: kp.extend (self: super: {
          v4l2loopback = super.v4l2loopback.overrideAttrs (old: {
            postInstall = (old.postInstall or "") + ''
              rm -f $out/lib/modules/*/modules.*
            '';
          });
        });
      in {
        linuxPackages = stripIndex prev.linuxPackages;
        linuxPackages_latest = stripIndex prev.linuxPackages_latest;
      })
  ];

}
