# modules/home/packages.nix
# YOUR shopping list - all programs that are only for YOU (no boss key needed)
{ config, pkgs, inputs, ... }:

{
    home.packages = with pkgs; [
        prismlauncher
        # spotify is provided by programs.spicetify (see ./spotify.nix) - not here
        localsend
        onlyoffice-desktopeditors
        code
        grim
        slurp
        wl-clipboard
        jq
        playerctl
        steam
        libnotify
        vscode
        quickshell
        nerd-fonts.hack
        nerd-fonts.symbols-only
        jetbrains-mono
        brightnessctl
        hyprpaper # still launched from hypr autostart.lua
        gnome-themes-extra
        # neovim is provided by programs.lazyvim (see ./lazyvim.nix) - not here
        # yazi is provided by programs.yazi (see ./yazi.nix) - not here
        ripgrep
        fd
        gcc
        gnumake
        unzip
        lazygit
        fzf
        # rdtk (~/test) - local reddit tiktok feed: node runs it, chromium holds the login
        nodejs
        chromium
        awww
        moonlight-qt
    ];
}
