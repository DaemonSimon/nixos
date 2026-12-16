{ ... }:

{
  programs.firefox = {
    enable = true;
    profiles.default = {
      path = "3p3pbhcm.default";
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
