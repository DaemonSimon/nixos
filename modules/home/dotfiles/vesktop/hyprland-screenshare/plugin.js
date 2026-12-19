/* [hypr-share] HyprlandScreenShare - Vencord plugin (renderer side).
 *
 * Appended to Vesktop's `vencordDesktopRenderer.js` by modules/home/screenshare.nix.
 * It registers itself in Vencord's plugin list (Settings -> Vencord -> Plugins,
 * search "Hyprland"), so it can be switched off there like any other plugin.
 *
 * It hooks into Vesktop's Screen Share Picker and adds a "Source" section at
 * the top of Stream Settings: every screen and window, read through hyprctl,
 * with a live preview in "What you're streaming". The native side (native.js)
 * makes the dialog open instantly and runs the portal only after Go Live.
 *
 * Nothing in Vesktop or Vencord is modified: Vesktop's own dialog component is
 * wrapped when it is rendered, everything else stays untouched.
 */
(() => {
  const PLUGIN = "HyprlandScreenShare";
  const PENDING_ID = "hypr-share:pending";

  try {
    const Vencord = window.Vencord;
    if (!Vencord || !Vencord.Plugins || !Vencord.Plugins.plugins || Vencord.Plugins.plugins[PLUGIN]) return;

    const native = () => window.VencordNative && window.VencordNative.pluginHelpers && window.VencordNative.pluginHelpers[PLUGIN];
    let active = false;
    let hooked = false; // only intercept Vesktop's request when the dialog hook is in place

    // ---- settings (shown in the plugin's info dialog) ----------------------------
    // Vencord's OptionType is a const enum, so its numbers are used directly.
    const OptionType = { STRING: 0, BOOLEAN: 3, SELECT: 4 };
    const DEFAULTS = {
      defaultSource: "last",
      mainMonitor: "DP-2",
      showWindows: true,
      hideScratchpad: true,
      hiddenClasses: "",
      sortWindows: "recent",
      showPreview: true,
      previewQuality: 960
    };
    const settingsDef = {
      defaultSource: {
        type: OptionType.SELECT,
        description: "Which source is preselected when the picker opens",
        options: [
          { label: "Last shared source", value: "last", default: true },
          { label: "Monitor that has focus", value: "focused" },
          { label: "Main monitor (below)", value: "main" }
        ]
      },
      mainMonitor: {
        type: OptionType.STRING,
        description: "Main monitor, as hyprctl names it (e.g. DP-2). Used by \"Main monitor\" above",
        default: DEFAULTS.mainMonitor
      },
      showWindows: {
        type: OptionType.BOOLEAN,
        description: "List single windows, not only whole screens",
        default: DEFAULTS.showWindows
      },
      hideScratchpad: {
        type: OptionType.BOOLEAN,
        description: "Hide windows on scratchpads (special workspaces), so their titles never show up while you are live",
        default: DEFAULTS.hideScratchpad
      },
      hiddenClasses: {
        type: OptionType.STRING,
        description: "Never list these apps: window classes, comma separated (e.g. keepassxc, signal)",
        default: DEFAULTS.hiddenClasses
      },
      sortWindows: {
        type: OptionType.SELECT,
        description: "Order of the windows in the list",
        options: [
          { label: "Recently used first", value: "recent", default: true },
          { label: "By workspace", value: "workspace" }
        ]
      },
      showPreview: {
        type: OptionType.BOOLEAN,
        description: "Show a preview of the selected source in \"What you're streaming\"",
        default: DEFAULTS.showPreview
      },
      previewQuality: {
        type: OptionType.SELECT,
        description: "Preview sharpness. Higher takes a little longer to load",
        options: [
          { label: "Low (480 px)", value: 480 },
          { label: "Medium (960 px)", value: 960, default: true },
          { label: "High (1920 px)", value: 1920 }
        ]
      }
    };

    let settings = null;
    try {
      settings = Vencord.Api.Settings.definePluginSettings(settingsDef);
      settings.pluginName = PLUGIN;
    } catch (error) {
      console.warn("[hypr-share] settings unavailable, using defaults", error);
    }
    const setting = key => {
      try {
        const value = settings && listed ? settings.store[key] : undefined;
        return value === undefined || value === null ? DEFAULTS[key] : value;
      } catch {
        return DEFAULTS[key];
      }
    };
    const listOptions = () => ({
      defaultSource: setting("defaultSource"),
      mainMonitor: String(setting("mainMonitor")).trim(),
      showWindows: !!setting("showWindows"),
      hideScratchpad: !!setting("hideScratchpad"),
      hiddenClasses: String(setting("hiddenClasses"))
        .split(",")
        .map(c => c.trim())
        .filter(Boolean),
      sortWindows: setting("sortWindows")
    });

    const plugin = {
      name: PLUGIN,
      description: "Choose which screen or window to share right inside Stream Settings, and open the picker without delay (Hyprland).",
      authors: [{ name: "simon", id: 0n }],
      enabledByDefault: true,
      requiresRestart: false,
      settings: settings || undefined,
      start() {
        active = true;
        injectStyle();
        native() && native().setEnabled(hooked);
      },
      stop() {
        active = false;
        native() && native().setEnabled(false);
      }
    };
    // Only list it when its PluginMeta entry exists (added by the guard in screenshare.nix):
    // Vencord's plugin info dialog crashes for plugins missing there. Without it the
    // plugin still runs, just without an entry in the plugin list.
    const listed = window.__hyprShareMeta === true;
    if (listed) Vencord.Plugins.plugins[PLUGIN] = plugin;
    else console.warn("[hypr-share] no PluginMeta entry, running without plugin list entry");

    const CSS = `
      .hypr-share-section { margin-bottom: 0.5em; }
      .hypr-share-preview > :not(.hypr-share-preview-host) { display: none !important; }
      .hypr-share-preview-host { display: flex; flex-direction: column; align-items: center; width: 100%; }
      .hypr-share-preview-host img { width: 60%; margin-bottom: 0.5em; }
      .hypr-share-placeholder {
        width: 60%; aspect-ratio: 16 / 9; margin-bottom: 0.5em;
        display: flex; align-items: center; justify-content: center;
        border-radius: 8px; background: var(--background-secondary, rgba(255, 255, 255, 0.04));
      }
    `;
    function injectStyle() {
      if (document.getElementById("hypr-share-style")) return;
      const style = document.createElement("style");
      style.id = "hypr-share-style";
      style.textContent = CSS;
      (document.head || document.documentElement).appendChild(style);
    }

    // Vesktop renders its picker with React.createElement(ModalComponent, { screens, submit, ... }).
    // We wrap exactly that call, once React is loaded and before anything renders.
    Vencord.Webpack.waitFor(["createElement", "useEffect"], React => {
      const createElement = React.createElement;

      const isVesktopPicker = (type, props) =>
        active &&
        typeof type === "function" &&
        props &&
        props.modalProps &&
        typeof props.submit === "function" &&
        typeof props.close === "function" &&
        "skipPicker" in props &&
        Array.isArray(props.screens) &&
        props.screens[0] &&
        props.screens[0].id === PENDING_ID;

      try {
        React.createElement = function (type, props) {
          if (isVesktopPicker(type, props)) return createElement(SharePicker, { Inner: type, innerProps: props });
          return createElement.apply(this, arguments);
        };
      } catch (error) {
        console.error("[hypr-share] cannot hook React.createElement", error);
        return;
      }
      if (React.createElement === createElement) {
        console.error("[hypr-share] React.createElement is read-only, plugin inactive");
        return;
      }
      hooked = true;
      if (!listed) plugin.start(); // not in the list, so Vencord will not start it
      else if (active && native()) native().setEnabled(true);

      const h = createElement;
      const { useState, useEffect, useRef } = React;

      function SharePicker({ Inner, innerProps }) {
        const { Heading, Paragraph, Margins } = Vencord.Components;
        const { Select, ReactDOM } = Vencord.Webpack.Common;

        const [sources, setSources] = useState(null);
        const [selected, setSelected] = useState(null);
        const [preview, setPreview] = useState(undefined); // undefined = loading, null = none
        const [hosts, setHosts] = useState(null);
        const selectedRef = useRef(null);
        const goingLive = useRef(false);
        selectedRef.current = selected;

        // source list (hyprctl, instant)
        useEffect(() => {
          native()
            .list(listOptions())
            .then(({ sources, defaultId }) => {
              setSources(sources);
              setSelected(defaultId || (sources[0] && sources[0].id) || null);
            })
            .catch(error => {
              console.error("[hypr-share] listing sources failed", error);
              setSources([]);
            });
        }, []);

        // preview, loaded after the dialog is already open
        const showPreview = !!setting("showPreview");
        useEffect(() => {
          if (!selected || !showPreview) return;
          let current = true;
          setPreview(undefined);
          native()
            .preview(selected, Number(setting("previewQuality")) || DEFAULTS.previewQuality)
            .then(url => current && setPreview(url || null))
            .catch(() => current && setPreview(null));
          return () => {
            current = false;
          };
        }, [selected]);

        // find the two cards of Vesktop's dialog and add our mount points
        useEffect(() => {
          let frame;
          let tries = 0;
          const created = [];
          const find = () => {
            const previewCard = document.querySelector(".vcd-screen-picker-preview");
            const settingsCard = Array.from(document.querySelectorAll(".vcd-screen-picker-card")).find(
              card => !card.classList.contains("vcd-screen-picker-preview")
            );
            if (!previewCard || !settingsCard) {
              if (tries++ < 120) frame = requestAnimationFrame(find);
              return;
            }
            const section = document.createElement("div");
            section.className = "hypr-share-section";
            settingsCard.insertBefore(section, settingsCard.firstChild);

            const previewHost = document.createElement("div");
            previewHost.className = "hypr-share-preview-host";
            previewCard.classList.add("hypr-share-preview");
            previewCard.appendChild(previewHost);

            created.push(section, previewHost);
            setHosts({ section, previewHost, previewCard });
          };
          find();
          return () => {
            cancelAnimationFrame(frame);
            created.forEach(node => node.remove());
          };
        }, []);

        // Go Live: let the portal run first, then hand over to Vesktop.
        const submit = value => {
          if (goingLive.current) return;
          goingLive.current = true;
          native()
            .choose(selectedRef.current)
            .then(ok => {
              if (ok) innerProps.submit(value);
            })
            .catch(error => console.error("[hypr-share] Go Live failed", error))
            .finally(() => {
              goingLive.current = false;
              innerProps.close();
            });
        };
        // Vesktop closes the dialog right after submit; wait until the stream is set up.
        const close = () => {
          if (!goingLive.current) innerProps.close();
        };

        const selectedSource = sources && sources.find(s => s.id === selected);

        const sourceSection = h(
          "section",
          null,
          h(Heading, { tag: "h5", className: Margins.bottom8 }, sources ? "Source" : "Loading Sources..."),
          sources &&
            h(Select, {
              options: sources.map(s => ({ label: s.name, value: s.id })),
              isSelected: value => value === selected,
              select: setSelected,
              serialize: String,
              popoutPosition: "bottom",
              renderOptionLabel: option => option.label
            })
        );

        const previewSection = h(
          React.Fragment,
          null,
          !showPreview
            ? null
            : preview
            ? h("img", { src: preview, alt: "" })
            : h(
                "div",
                { className: "hypr-share-placeholder" },
                h(Paragraph, null, preview === undefined ? "Loading preview…" : "No preview: window is not on screen")
              ),
          h(Paragraph, null, selectedSource ? selectedSource.name : "")
        );

        return h(
          React.Fragment,
          null,
          createElement(Inner, { ...innerProps, submit, close }),
          hosts && ReactDOM.createPortal(sourceSection, hosts.section),
          hosts && ReactDOM.createPortal(previewSection, hosts.previewHost)
        );
      }
    });

    console.log("[hypr-share] plugin registered");
  } catch (error) {
    console.error("[hypr-share] failed to register plugin", error);
  }
})();
