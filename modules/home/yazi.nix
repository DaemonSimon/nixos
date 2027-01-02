# modules/home/yazi.nix
# Paper for yazi, the file manager
# yazi does NOT read $EDITOR - its built-in edit opener is hardcoded to "vi",
# so the opener has to be declared here. See `man 5 yazi-config`, [opener].
#
# "Open folder" (Prism Launcher, browsers, anything using xdg-open): the
# default app for inode/directory is yazi.desktop, which has Terminal=true.
# xdg-open (xdg-utils 1.2) ignores Terminal=true outside GNOME/KDE, so it
# started yazi with no terminal and yazi died at once ("Inappropriate ioctl
# for device") - no window ever appeared. The yazi.desktop below shadows the
# package's one (~/.local/share/applications is searched first) and opens
# yazi inside kitty, so mimeapps.list stays as it is.
# The kitty window skips kitty's "Close OS window?" prompt, which would
# otherwise ask every time because yazi counts as a running program.
{ config, pkgs, ... }:
let
  # kitty window class for folder windows (match it in Hyprland window rules)
  folderClass = "yazi";
in
{
  xdg.dataFile."applications/yazi.desktop".text = ''
    [Desktop Entry]
    Name=Yazi File Manager
    Icon=yazi
    Comment=Terminal file manager, opened in kitty
    Terminal=false
    Exec=${pkgs.kitty}/bin/kitty --class ${folderClass} -o confirm_os_window_close=0 ${config.programs.yazi.package}/bin/yazi %f
    Type=Application
    MimeType=inode/directory;
    Categories=System;FileManager;FileTools;
    Keywords=File;Manager;Explorer;Browser;Launcher;
  '';

  programs.yazi = {
    enable = true;

    # Open files with nvim instead of vi, taking over the terminal while it runs.
    # %s is yazi's placeholder for the selected file(s) - it is NOT shell "$@",
    # which the shell would expand to nothing and leave nvim on an empty buffer.
    # See `man 5 yazi-config`, [opener].
    settings.opener.edit = [
      {
        run = "nvim %s";
        desc = "nvim";
        for = "unix";
        block = true;
      }
    ];
  };
}
