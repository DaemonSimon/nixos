# modules/home/mpv.nix
# mpv video player, set up for looking closely at screen recordings (the
# clips from clips.nix): the mouse wheel zooms towards the mouse pointer,
# dragging with the left mouse button moves the zoomed picture, `r` resets.
# Uses mpv's built-in "positioning" script (mpv >= 0.39), no extra scripts.
# Seeking stays on the arrow keys (left/right 5 s, up/down 1 min).
{ ... }:

{
  programs.mpv = {
    enable = true;
    config = {
      keep-open = "yes";   # stay on the last frame instead of closing
      osd-level = 1;
    };
    bindings = {
      WHEEL_UP = "script-binding positioning/cursor-centric-zoom 0.1";
      WHEEL_DOWN = "script-binding positioning/cursor-centric-zoom -0.1";
      MBTN_LEFT = "script-binding positioning/drag-to-pan";
      r = "set video-zoom 0; set video-pan-x 0; set video-pan-y 0";
    };
  };
}
