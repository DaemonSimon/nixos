# modules/home/fish.nix
# Paper for your fish shell and shortcuts
{ config, pkgs, ... }:
{
  programs.fish = {
    enable = true;
    shellAbbrs = {
      rebuild = "sudo nixos-rebuild switch --flake /etc/nixos#nixos";
      rebuild-build = "nixos-rebuild build --flake /etc/nixos#nixos";
      gs = "git status";
      gp = "git push";
    };
    shellAliases = {
      ll = "ls -la";
    };
    interactiveShellInit = ''
      echo "Welcome back Simon!"
    '';
    functions = {
      gac = {
        description = "git add all and commit with message";
        body = "git add . && git commit -m \"$argv\"";
      };
      fullpush = {
        description = "git add, commit, push";
        body = "git add . && git commit -m \"$argv\" && git push";
      };
    };
  };
}
