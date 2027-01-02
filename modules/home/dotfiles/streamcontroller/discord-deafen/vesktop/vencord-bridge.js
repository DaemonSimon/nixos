/* Vesktop control bridge.
 *
 * Appended to a copy of Vesktop's `vencordDesktopMain.js` (which Vesktop
 * loads with `require()`), this starts a tiny HTTP server inside Vesktop's
 * main process. The endpoints click Discord's own mute/deafen buttons, so the
 * change is sent to Discord and is visible to everyone in the call.
 *
 * Endpoints (bound to 127.0.0.1:6459):
 *   GET /ping    -> "pong"
 *   GET /mute    -> toggles mute,   returns the button label that was clicked
 *   GET /deafen  -> toggles deafen, returns the button label that was clicked
 *   GET /active  -> tells Discord "the user is at the computer" (see below)
 *   GET /state   -> JSON {"mute": bool|null, "deafen": bool|null}, read from
 *                   the same buttons (null = button not found); the deck
 *                   keys poll it to show the current state
 *   GET /volume       -> JSON {"volume": 0..200|null}: Discord's own output
 *                        volume (Settings > Voice & Video, 100 = normal)
 *   GET /volume?set=N -> sets it (0..200) the way that slider does, so
 *                        Discord shows and keeps the new value; answers the
 *                        new value. Used by the Stream Deck volume menu
 *                        (dotfiles/streamcontroller/mixer).
 *
 * /active: Discord's web client (which Vesktop runs) only counts mouseup,
 * wheel and keypress events inside its own window as activity, so it goes
 * idle while you work in other windows. Synthetic wheel + keypress events on
 * `window` reset that timer, exactly like real input would. Called by
 * modules/home/vesktop-activity.nix while you use mouse or keyboard anywhere.
 *
 * Renderer scripts: every *.js in ~/.config/vesktop/vc-renderer/ (put there
 * by modules/home/vesktop.nix, e.g. the "Lautstärke angleichen" user menu
 * entry) runs inside Discord's page each time it has loaded. They use
 * Vencord's runtime API (window.Vencord), so no Vencord build is needed.
 *   GET /reload-renderer -> runs them again (after a rebuild, no restart)
 */
try {
  const { BrowserWindow, app } = require("electron");
  const http = require("http");
  const fs = require("fs");
  const os = require("os");
  const nodePath = require("path");

  const PORT = 6459;
  const RENDERER_DIR = nodePath.join(os.homedir(), ".config/vesktop/vc-renderer");

  const injectRenderer = async contents => {
    let files = [];
    try {
      files = fs.readdirSync(RENDERER_DIR).filter(f => f.endsWith(".js")).sort();
    } catch (error) {
      return "no-dir";
    }
    const done = [];
    for (const file of files) {
      try {
        const code = fs.readFileSync(nodePath.join(RENDERER_DIR, file), "utf8");
        await contents.executeJavaScript(code, true);
        done.push(file);
      } catch (error) {
        console.error(`[vc-bridge] renderer script ${file} failed`, error);
        done.push(`${file}: ${error}`);
      }
    }
    return done.join("\n") || "none";
  };

  const hook = win => {
    if (!win || !win.webContents || win.__vcRendererHooked) return;
    win.__vcRendererHooked = true;
    win.webContents.on("did-finish-load", () => injectRenderer(win.webContents));
  };
  app.on("browser-window-created", (_event, win) => hook(win));
  BrowserWindow.getAllWindows().forEach(hook);

  const click = async labels => {
    const win = BrowserWindow.getAllWindows().find(
      w => w.webContents && !w.webContents.isDestroyed()
    );
    if (!win) return "no-window";

    return win.webContents.executeJavaScript(
      `(() => {
        const labels = ${JSON.stringify(labels)};
        for (const label of labels) {
          const button = document.querySelector('button[aria-label="' + label + '"]');
          if (button) { button.click(); return label; }
        }
        return null;
      })()`,
      true
    );
  };

  // A button counts as "on" when Discord shows it as checked (current
  // clients: role="switch" aria-checked) or labels it "Unmute"/"Undeafen"
  // (older clients).
  const readState = async () => {
    const win = BrowserWindow.getAllWindows().find(
      w => w.webContents && !w.webContents.isDestroyed()
    );
    if (!win) return JSON.stringify({ mute: null, deafen: null });

    return win.webContents.executeJavaScript(
      `(() => {
        const read = (off, on) => {
          const b = document.querySelector(
            'button[aria-label="' + off + '"], button[aria-label="' + on + '"]'
          );
          if (!b) return null;
          return b.getAttribute("aria-label") === on || b.getAttribute("aria-checked") === "true";
        };
        return JSON.stringify({ mute: read("Mute", "Unmute"), deafen: read("Deafen", "Undeafen") });
      })()`
    );
  };

  const poke = async () => {
    const win = BrowserWindow.getAllWindows().find(
      w => w.webContents && !w.webContents.isDestroyed()
    );
    if (!win) return "no-window";

    return win.webContents.executeJavaScript(
      // Two of the three event types Discord listens to, so one dropped type
      // doesn't break it. Synthetic events never scroll or type anything.
      // (mouseup is left out: it could close an open menu.)
      `(() => {
        window.dispatchEvent(new WheelEvent("wheel"));
        window.dispatchEvent(new KeyboardEvent("keypress"));
        return "active";
      })()`
    );
  };

  // Discord's output volume, through Vencord's webpack helpers: read from
  // MediaEngineStore, set with the same Flux action the settings slider sends.
  const volume = async set => {
    const win = BrowserWindow.getAllWindows().find(
      w => w.webContents && !w.webContents.isDestroyed()
    );
    if (!win) return JSON.stringify({ volume: null, error: "no-window" });

    return win.webContents.executeJavaScript(
      `(() => {
        const W = window.Vencord && window.Vencord.Webpack;
        if (!W) return JSON.stringify({ volume: null, error: "no-vencord" });
        const store = W.findStore("MediaEngineStore");
        const set = ${set === null ? "null" : Number(set)};
        if (set !== null) {
          W.Common.FluxDispatcher.dispatch({ type: "AUDIO_SET_OUTPUT_VOLUME", volume: set });
        }
        return JSON.stringify({ volume: store.getOutputVolume() });
      })()`
    );
  };

  const server = http.createServer(async (req, res) => {
    const path = (req.url || "/").split("?")[0];
    const query = new URLSearchParams((req.url || "").split("?")[1] || "");
    let out = "ok";

    try {
      if (path === "/ping") out = "pong";
      else if (path === "/mute") out = await click(["Mute", "Unmute"]);
      else if (path === "/deafen") out = await click(["Deafen", "Undeafen"]);
      else if (path === "/active") out = await poke();
      else if (path === "/state") out = await readState();
      else if (path === "/reload-renderer") {
        const win = BrowserWindow.getAllWindows().find(
          w => w.webContents && !w.webContents.isDestroyed()
        );
        out = win ? await injectRenderer(win.webContents) : "no-window";
      }
      else if (path === "/volume") {
        const raw = query.get("set");
        const set = raw === null ? null : Math.max(0, Math.min(200, Number(raw)));
        if (Number.isNaN(set)) {
          res.writeHead(400);
          return res.end("bad set");
        }
        out = await volume(set);
      }
      else {
        res.writeHead(404);
        return res.end("not found");
      }
    } catch (error) {
      res.writeHead(500);
      return res.end(String(error));
    }

    res.writeHead(200, { "Content-Type": "text/plain" });
    res.end(String(out));
  });

  server.on("error", error => console.error("[vc-bridge] server error", error));
  server.listen(PORT, "127.0.0.1", () =>
    console.log(`[vc-bridge] listening on 127.0.0.1:${PORT}`)
  );
} catch (error) {
  console.error("[vc-bridge] failed to start", error);
}
