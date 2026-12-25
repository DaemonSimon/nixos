# modules/home/firefox.nix
# Firefox profile, preferences and the floating menu (dotfiles/firefox).
#
# The menu (URL bar + extensions, opened with ^) is drawn by userChrome.css.
# With jsMenu = true, fx-autoconfig lets Firefox also run JavaScript from the
# profile's chrome/JS folder; dotfiles/firefox/JS/menu.uc.js then decides when
# the menu opens and closes. If the script fails, the CSS falls back to the
# old CSS-only behaviour on its own.
{ config, lib, pkgs, ... }:

let
  # true:  JS menu through fx-autoconfig.
  # false: back to the CSS-only menu exactly as before (also removes the
  #        loader from the Firefox package). Rebuild, then restart Firefox.
  jsMenu = true;

  profile = "3p3pbhcm.default";
  profileDir = "${config.programs.firefox.profilesPath}/${profile}";

  # fx-autoconfig: the userChrome.js loader. Pinned; to update, change rev
  # and set hash = lib.fakeHash once, the build error prints the real one.
  fxAutoconfig = pkgs.fetchFromGitHub {
    owner = "MrOtherGuy";
    repo = "fx-autoconfig";
    rev = "dfdab5684faffc112b76ccb1d8cab7f75da0102c"; # 2026-07-23
    hash = "sha256-bpOt/fD8zZiKbb2sRQHl7eobuGklY9c2QI/jmYi9WE4=";
  };

  # The loader finds JS/, CSS/ and resources/ relative to utils/chrome.manifest,
  # so all four live side by side in one store folder. That way the paths stay
  # right no matter whether Firefox follows the home-manager symlinks or not.
  chromeDir = pkgs.runCommand "firefox-chrome-js" { } ''
    mkdir -p $out/CSS $out/resources
    cp -r ${fxAutoconfig}/profile/chrome/utils $out/utils
    cp -r ${./dotfiles/firefox/JS} $out/JS
  '';
in
{
  home.file = lib.mkIf jsMenu {
    "${profileDir}/chrome/utils".source = "${chromeDir}/utils";
    "${profileDir}/chrome/JS".source = "${chromeDir}/JS";
    "${profileDir}/chrome/CSS".source = "${chromeDir}/CSS";
    "${profileDir}/chrome/resources".source = "${chromeDir}/resources";
  };

  programs.firefox = {
    enable = true;

    # Program-side half of fx-autoconfig: Firefox's autoconfig runs config.js
    # at startup, which boots the loader from the profile (see chromeDir).
    # The sandbox has to be off for that in release builds.
    package = lib.mkIf jsMenu (pkgs.firefox.override {
      extraPrefsFiles = [ "${fxAutoconfig}/program/config.js" ];
      extraAutoConfig = ''pref("general.config.sandbox_enabled", false);'';
    });

    profiles.default = {
      path = profile;
      isDefault = true;

      # Written to user.js, which Firefox re-applies on every start: anything
      # listed here wins over about:config. To change one of these for good,
      # change it here and rebuild. Prefs NOT listed here can still be changed
      # in about:config as usual and are kept in prefs.js.
      settings = {
        # ── userChrome / titlebar ──────────────────────────────
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
        "browser.tabs.inTitlebar" = false;
        "browser.tabs.drawInTitlebar" = false;
        "browser.chrome.toolbar_tips" = false;

        # ── Scrolling ──────────────────────────────────────────
        # Hold the middle mouse button and move the mouse to scroll.
        # Off by default on Linux.
        "general.autoScroll" = true;

        # ── Startup / new tab ──────────────────────────────────
        "browser.startup.homepage" = "chrome://browser/content/blanktab.html";
        "browser.newtabpage.enabled" = false;
        "browser.newtabpage.activity-stream.showSearch" = false;
        "browser.newtabpage.activity-stream.topSitesRows" = 4;
        "browser.newtabpage.activity-stream.newtabWallpapers.user.enabled" = true;
        "browser.newtabpage.activity-stream.newtabWallpapers.wallpaper" = "solid-color-picker-#000000";

        # Use the xdg portal (yazi) for file dialogs
        "widget.use-xdg-desktop-portal.file-picker" = 1;

        # ── Behaviour ──────────────────────────────────────────
        "browser.aboutConfig.showWarning" = false;
        "browser.link.open_newwindow" = 2;
        "browser.translations.automaticallyPopup" = false;
        "findbar.highlightAll" = true;
        "layout.css.prefers-color-scheme.content-override" = 0; # 0 = dark websites
        "sidebar.visibility" = "hide-launcher";
        "sidebar.main.tools" = "{446900e4-71c2-419f-a6a7-df9c091e268b},{b9db16a4-6edc-47ec-a1f4-b86292ed211d},passwords";

        # ── Media ──────────────────────────────────────────────
        "media.eme.enabled" = true; # DRM (Netflix, Spotify web, ...)
        "media.hevc.enabled" = false;

        # ── Privacy / forms / passwords ────────────────────────
        "browser.contentblocking.category" = "standard";
        "browser.privatebrowsing.forceMediaMemoryCache" = true;
        "network.dns.disablePrefetch" = true;
        "network.prefetch-next" = false;
        "network.http.speculative-parallel-limit" = 0;
        "privacy.clearOnShutdown_v2.formdata" = true;
        "dom.forms.autocomplete.formautofill" = true;
        "extensions.formautofill.creditCards.enabled" = false;
        "signon.rememberSignons" = false;
        "signon.management.page.breach-alerts.enabled" = false;

        # ── Devtools ───────────────────────────────────────────
        "devtools.chrome.enabled" = true;
        "devtools.debugger.remote-enabled" = true;
        "devtools.toolbox.host" = "right";
        "devtools.toolbox.splitconsole.enabled" = false;
        "devtools.accessibility.enabled" = false;
        "devtools.application.enabled" = false;
        "devtools.memory.enabled" = false;
        "devtools.performance.enabled" = false;
        "devtools.storage.enabled" = false;
      };

      userChrome = ./dotfiles/firefox/userChrome.css;
      userContent = ./dotfiles/firefox/userContent.css;
    };
  };
}
