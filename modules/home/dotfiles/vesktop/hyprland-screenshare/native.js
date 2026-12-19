/* [hypr-share] HyprlandScreenShare - native side of the Vencord plugin.
 *
 * Appended to Vesktop's `vencordDesktopMain.js` by modules/home/screenshare.nix,
 * so it runs in Vesktop's main process next to Vencord's own plugin natives.
 * The UI half is plugin.js (appended to vencordDesktopRenderer.js).
 *
 * What it does on Hyprland, while the plugin is enabled:
 *  1. Vesktop asks desktopCapturer for sources before opening its Screen Share
 *     Picker. That call starts the portal and takes about a second. We answer it
 *     instantly with a placeholder, so the dialog opens at once.
 *  2. The dialog lists screens and windows through hyprctl (instant) and shows a
 *     grim preview.
 *  3. On Go Live the choice is written to $XDG_RUNTIME_DIR/vesktop-share-target
 *     and only then the real portal request runs. The portal picker
 *     (modules/home/screenshare.nix) reads that file, so no second dialog.
 *     The real source is copied into the placeholder Vesktop is holding.
 *
 * The functions are registered like a normal Vencord plugin native, so the
 * renderer reaches them as VencordNative.pluginHelpers.HyprlandScreenShare.
 *
 * @hyprctl@ and @grim@ are replaced with store paths when appended.
 */
try {
  const electron = require("electron");
  const { execFile } = require("child_process");
  const fsp = require("fs/promises");
  const path = require("path");

  const PLUGIN = "HyprlandScreenShare";
  const HYPRCTL = "@hyprctl@";
  const GRIM = "@grim@";
  const PENDING_ID = "hypr-share:pending";
  const PREFIX_SCREEN = "hypr-screen:";
  const PREFIX_WINDOW = "hypr-window:";

  const runtimeDir = process.env.XDG_RUNTIME_DIR;
  const onHyprland = process.platform === "linux" && !!process.env.HYPRLAND_INSTANCE_SIGNATURE && !!runtimeDir;
  const targetFile = path.join(runtimeDir || "/tmp", "vesktop-share-target");
  const lastChoiceFile = () => path.join(electron.app.getPath("userData"), "hyprland-share-last.json");

  let enabled = false;
  let pending = null; // placeholder source Vesktop is holding for the current request
  let monitors = [];
  let clients = [];

  const run = (cmd, args, encoding = "utf8") =>
    new Promise((resolve, reject) =>
      execFile(cmd, args, { encoding, maxBuffer: 64 * 1024 * 1024, timeout: 3000 }, (err, out) =>
        err ? reject(err) : resolve(out)
      )
    );
  const hyprctl = async what => JSON.parse(await run(HYPRCTL, ["-j", what]));

  // ---- 1. answer Vesktop's source request instantly --------------------------
  const capturer = electron.desktopCapturer;
  const realGetSources = capturer.getSources;

  capturer.getSources = function (options) {
    const thumb = options && options.thumbnailSize;
    // Vesktop's Wayland screen share request: types window+screen, 1920 wide thumbnail
    const isShareRequest =
      thumb && thumb.width === 1920 && Array.isArray(options.types) && options.types.includes("screen");

    if (enabled && onHyprland && isShareRequest) {
      pending = {
        id: PENDING_ID,
        name: "Hyprland",
        thumbnail: electron.nativeImage.createEmpty(),
        display_id: "",
        appIcon: null
      };
      return Promise.resolve([pending]);
    }
    return realGetSources.apply(this, arguments);
  };

  // ---- 2. plugin natives -------------------------------------------------------
  const natives = {
    setEnabled(_event, value) {
      enabled = !!value && onHyprland;
      return enabled;
    },

    // options come from the plugin settings (plugin.js), all optional
    async list(_event, options = {}) {
      const {
        showWindows = true,
        hideScratchpad = true,
        hiddenClasses = [],
        sortWindows = "recent",
        defaultSource = "last",
        mainMonitor = ""
      } = options || {};
      const hidden = new Set((hiddenClasses || []).map(c => String(c).toLowerCase()));

      const [allMonitors, allClients] = await Promise.all([hyprctl("monitors"), hyprctl("clients")]);
      monitors = allMonitors.filter(m => !m.disabled);
      // Scratchpad windows are left out by default: their titles would be
      // readable in the dropdown while you are live.
      clients = !showWindows
        ? []
        : allClients
            .filter(c => c.mapped && !c.hidden)
            .filter(c => !hideScratchpad || (c.workspace.id > 0 && !String(c.workspace.name).startsWith("special:")))
            .filter(c => !hidden.has(String(c.class).toLowerCase()) && !hidden.has(String(c.initialClass).toLowerCase()))
            .sort((a, b) =>
              sortWindows === "workspace"
                ? a.workspace.id - b.workspace.id || a.focusHistoryID - b.focusHistoryID
                : a.focusHistoryID - b.focusHistoryID
            );

      const sources = [
        ...monitors.map(m => ({
          id: PREFIX_SCREEN + m.name,
          name: `Screen · ${m.name} (${m.width}×${m.height})`
        })),
        ...clients.map(c => ({
          id: PREFIX_WINDOW + c.address,
          name: `Window · ${c.class || "unknown"} — ${c.title || "untitled"}`
        }))
      ];

      const exists = id => sources.some(s => s.id === id);
      let defaultId;
      if (defaultSource === "last") {
        try {
          const last = JSON.parse(await fsp.readFile(lastChoiceFile(), "utf8")).id;
          if (exists(last)) defaultId = last;
        } catch {}
      }
      if (!defaultId && defaultSource === "main" && mainMonitor && exists(PREFIX_SCREEN + mainMonitor)) {
        defaultId = PREFIX_SCREEN + mainMonitor;
      }
      if (!defaultId) {
        const focused = monitors.find(m => m.focused) || monitors[0];
        if (focused) defaultId = PREFIX_SCREEN + focused.name;
      }

      return { sources, defaultId };
    },

    // Small screenshot for the preview card. Windows only when they are on screen.
    async preview(_event, id, previewWidth = 960) {
      let args;
      let width;
      if (typeof id !== "string") return null;

      if (id.startsWith(PREFIX_SCREEN)) {
        const m = monitors.find(m => m.name === id.slice(PREFIX_SCREEN.length));
        if (!m) return null;
        args = ["-o", m.name];
        width = m.width;
      } else if (id.startsWith(PREFIX_WINDOW)) {
        const c = clients.find(c => c.address === id.slice(PREFIX_WINDOW.length));
        if (!c || !monitors.some(m => m.activeWorkspace.id === c.workspace.id)) return null;
        args = ["-g", `${c.at[0]},${c.at[1]} ${c.size[0]}x${c.size[1]}`];
        width = c.size[0];
      } else return null;

      const scale = Math.min(1, (Number(previewWidth) || 960) / Math.max(1, width));
      try {
        const png = await run(GRIM, ["-l", "0", "-s", scale.toFixed(3), ...args, "-"], "buffer");
        return "data:image/png;base64," + png.toString("base64");
      } catch (error) {
        console.error("[hypr-share] preview failed", error);
        return null;
      }
    },

    // Go Live: hand the choice to the portal picker, then run the real request.
    async choose(_event, id) {
      if (!pending) return false;
      const placeholder = pending;
      pending = null;

      let target = null;
      if (typeof id === "string" && id.startsWith(PREFIX_SCREEN)) target = "screen:" + id.slice(PREFIX_SCREEN.length);
      if (typeof id === "string" && id.startsWith(PREFIX_WINDOW)) target = "window-address:" + id.slice(PREFIX_WINDOW.length);

      try {
        // no target -> the portal picker falls back to the main monitor
        if (target) {
          await fsp.writeFile(targetFile, target + "\n", { mode: 0o600 });
          fsp.writeFile(lastChoiceFile(), JSON.stringify({ id })).catch(() => {});
        }
        const real = await realGetSources.call(capturer, {
          types: ["window", "screen"],
          thumbnailSize: { width: 0, height: 0 } // no thumbnail needed, the dialog is closing
        });
        if (!real || !real[0]) return false;
        Object.assign(placeholder, real[0]);
        return true;
      } catch (error) {
        console.error("[hypr-share] portal request failed", error);
        return false;
      } finally {
        fsp.rm(targetFile, { force: true }).catch(() => {});
      }
    }
  };

  // ---- 3. register like a Vencord plugin native ----------------------------------
  const { ipcMain } = electron;
  const methodMap = {};
  for (const [name, fn] of Object.entries(natives)) {
    const channel = `VencordPluginNative_${PLUGIN}_${name}`;
    ipcMain.handle(channel, fn);
    methodMap[name] = channel;
  }

  // Vencord answers this sync request with its map of plugin natives; add ours.
  const MAP_CHANNEL = "VencordGetPluginIpcMethodMap";
  const vencordListeners = ipcMain.listeners(MAP_CHANNEL);
  ipcMain.removeAllListeners(MAP_CHANNEL);
  ipcMain.on(MAP_CHANNEL, event => {
    let base = {};
    const capture = {
      get returnValue() {
        return base;
      },
      set returnValue(value) {
        base = value || {};
      }
    };
    for (const listener of vencordListeners) {
      try {
        listener(capture);
      } catch (error) {
        console.error("[hypr-share] Vencord map listener failed", error);
      }
    }
    event.returnValue = { ...base, [PLUGIN]: methodMap };
  });

  console.log(`[hypr-share] native side loaded (hyprland: ${onHyprland})`);
} catch (error) {
  console.error("[hypr-share] failed to load native side", error);
}
