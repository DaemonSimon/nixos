// ==UserScript==
// @name           Floating menu
// @description    Opens and closes the floating URL bar + extensions menu.
// ==/UserScript==
//
// Loaded by fx-autoconfig (modules/home/firefox.nix, jsMenu = true).
// The look stays in userChrome.css; this script only decides WHEN the menu
// is shown, by setting attributes on #navigator-toolbox:
//
//   uc-menu-js    "the script is running" -> userChrome.css switches from the
//                 old :has(#urlbar[open]) logic to the attribute below.
//                 If this script ever breaks, the attribute is missing and
//                 the old CSS logic takes over again.
//   uc-menu-open  menu is visible (= Firefox's URL dropdown is open)
//
// Insert toggles the menu. Escape or clicking into the page closes it too.
// Firefox's own Ctrl+L still works as usual and opens it as well.

(function () {
  // ── Debug log ──────────────────────────────────────────────
  // true: every step goes to ~/.cache/firefox-menu.log (watch it with
  // `tail -f ~/.cache/firefox-menu.log`). Set to false once all is fine.
  const DEBUG = true;
  const LOG_FILE = PathUtils.join(
    Services.dirsvc.get("Home", Ci.nsIFile).path,
    ".cache",
    "firefox-menu.log"
  );
  let logQueue = Promise.resolve();
  const log = (...parts) => {
    if (!DEBUG) return;
    const line = `${new Date().toISOString().slice(11, 23)} ${parts.join(" ")}\n`;
    logQueue = logQueue
      .then(() => IOUtils.writeUTF8(LOG_FILE, line, { mode: "append" }))
      .catch(() => {});
  };
  const where = () =>
    `[url=${gBrowser?.currentURI?.spec ?? "?"} focus=${
      document.activeElement?.localName ?? "?"
    }${document.activeElement?.id ? "#" + document.activeElement.id : ""}]`;

  try {
    const toolbox = document.getElementById("navigator-toolbox");
    const urlbar = window.gURLBar;
    const input = urlbar?.inputField;
    if (!toolbox || !input) {
      log("ABORT: URL bar not found, CSS-only menu stays");
      return;
    }
    log("script loaded in new window");

    // The menu is shown exactly while Firefox's URL dropdown is open (the
    // "open" attribute on #urlbar). Only then does the dropdown paint the
    // surface that joins the pill and the URL bar into one piece. Showing it
    // on mere focus looked detached, e.g. after coming back to the window:
    // the bar gets focus again but Firefox does not reopen the dropdown.
    const isOpen = () => urlbar.hasAttribute("open");
    const sync = () => {
      const show = isOpen();
      if (show === toolbox.hasAttribute("uc-menu-open")) return;
      toolbox.toggleAttribute("uc-menu-open", show);
      log(show ? "menu OPEN" : "menu CLOSE", where());
    };
    new MutationObserver(sync).observe(urlbar, {
      attributes: true,
      attributeFilter: ["open"],
    });

    // Throw away half-typed text and give focus back to the page, which
    // closes the dropdown and with it the menu. Next tick, so Firefox
    // finishes its own handling of the key first (Escape: closing the
    // dropdown).
    const dismiss = () =>
      setTimeout(() => {
        urlbar.handleRevert?.();
        gBrowser.selectedBrowser.focus();
      }, 0);

    // Open: focus the URL bar the way Ctrl+L does. If the bar already had
    // focus (back from another window), that alone does not open the
    // dropdown, so ask Firefox for its suggestions explicitly.
    const show = () => {
      document.getElementById("Browser:OpenLocation").doCommand();
      setTimeout(() => {
        if (!isOpen()) urlbar.startQuery?.({ allowAutofill: false });
      }, 0);
    };

    input.addEventListener("keydown", (e) => {
      if (e.key === "Escape") dismiss();
    });

    // Insert toggles the menu. Caught in the capture phase on the window,
    // which sees the key before the web page does, also while the page has
    // focus. (A <key> shortcut through fx-autoconfig's Hotkeys API was tried
    // first: the log showed the key arriving but the shortcut never firing.)
    window.addEventListener(
      "keydown",
      (e) => {
        if (e.key !== "Insert" || e.ctrlKey || e.altKey || e.shiftKey || e.metaKey) return;
        e.preventDefault();
        e.stopPropagation();
        if (e.repeat) return; // holding the key must not flicker the menu
        const wasOpen = isOpen();
        log("Insert, menu was", wasOpen ? "open" : "closed", where());
        if (wasOpen) dismiss();
        else show();
      },
      true
    );

    // ── Panels (extension popups, puzzle menu, downloads) ──────
    // Firefox opens these next to the clicked button. Here they open right
    // where the menu is, centered on the pill, so clicking an extension
    // turns the menu into that extension's page instead of everything
    // vanishing and a popup appearing somewhere else.
    //
    // Firefox never shows extension popups as a subview inside another
    // menu (their panelview has "disallowSubView"), so instead of forcing
    // that, the extension's own panel gets Firefox's subview header
    // ("<- Name") and Back returns to the menu.
    const pill = document.getElementById("nav-bar-customization-target");
    const MENU_PANELS = [
      "customizationui-widget-panel", // extension popups
      "unified-extensions-panel", // puzzle piece: all extensions
      "downloadsPanel",
    ];

    window.ucMenu = {
      // Called by the PanelMultiView.openPopup wrapper below.
      place(panel, anchor, options) {
        log(
          `openPopup: panel=${panel.id} anchor=${anchor?.localName}` +
            `${anchor?.id ? "#" + anchor.id : ""} inToolbox=${toolbox.contains(anchor)}`
        );
        if (!MENU_PANELS.includes(panel.id) || !toolbox.contains(anchor)) {
          return [anchor, options];
        }
        panel.ucOrigAnchor = anchor;
        log("panel placed on menu:", panel.id);
        return [pill, { ...options, position: "topcenter topcenter" }];
      },
    };

    // PanelMultiView is shared by all windows: wrap it only once. Each
    // call asks the panel's own window (window.ucMenu) where to put it.
    const { PanelMultiView } = ChromeUtils.importESModule(
      "moz-src:///browser/components/customizableui/PanelMultiView.sys.mjs"
    );
    if (!PanelMultiView.ucMenuWrapped) {
      const original = PanelMultiView.openPopup;
      PanelMultiView.openPopup = function (panel, anchor, options, ...rest) {
        try {
          const place = panel?.ownerGlobal?.ucMenu?.place;
          if (place && anchor && typeof options === "object") {
            [anchor, options] = place(panel, anchor, options);
          }
        } catch (e) {
          console.error("menu.uc.js: placing panel failed", e);
        }
        return original.call(this, panel, anchor, options, ...rest);
      };
      PanelMultiView.ucMenuWrapped = true;
    }

    // Header with back button on extension popups, built like Firefox's own
    // subview header (PanelView.headerText in PanelMultiView.sys.mjs).
    const addBackHeader = (panel) => {
      if (panel.querySelector(".uc-menu-header")) return;
      const viewId = panel.getAttribute("viewId") ?? "";
      log(`popupshowing: ${panel.id} viewId=${viewId} placed=${!!panel.ucOrigAnchor}`);
      if (!viewId.startsWith("PanelUI-webext-")) return;
      // viewId is "PanelUI-webext-<widgetId>-BAV"; the widget knows the name.
      const widgetId = viewId.slice("PanelUI-webext-".length, -"-BAV".length);
      const name =
        CustomizableUI.getWidget(widgetId)?.forWindow(window)?.label ||
        document.getElementById(widgetId)?.getAttribute("label") ||
        "";

      const header = document.createXULElement("box");
      header.className = "panel-header uc-menu-header";
      const back = document.createXULElement("toolbarbutton");
      back.className = "subviewbutton subviewbutton-iconic subviewbutton-back";
      back.setAttribute("closemenu", "none");
      back.setAttribute("tabindex", "0");
      back.setAttribute("aria-label", "Zurück");
      back.addEventListener("command", () => {
        log("back to menu from", name);
        panel.hidePopup();
        setTimeout(show, 0);
      });
      const h1 = document.createElement("h1");
      const span = document.createElement("span");
      span.textContent = name;
      h1.append(span);
      header.append(back, h1);
      const separator = document.createXULElement("toolbarseparator");
      separator.classList.add("uc-menu-header");
      panel.prepend(header, separator);
    };

    document.getElementById("mainPopupSet").addEventListener("popupshowing", (e) => {
      if (e.target.id === "customizationui-widget-panel") addBackHeader(e.target);
    });

    toolbox.setAttribute("uc-menu-js", "");
    sync();
  } catch (e) {
    log("ERROR:", e, e?.stack ?? "");
  }
})();
