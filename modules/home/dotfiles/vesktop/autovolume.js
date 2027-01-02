/* modules/home/dotfiles/vesktop/autovolume.js
 *
 * Even voices in Discord calls, per user. Two parts:
 *
 * 1. "Auto-Ausgleich", switched in a call user's right-click menu: per
 *    person ("für <name>", their own setting, remembered), and a default
 *    for everyone without one ("Standard (alle)", on). Switching a person
 *    to the same as the default drops their own setting. When on, that
 *    user's sound runs through
 *      - a slow leveller (AGC): while they speak, their level of the last
 *        ~20 s is compared with TARGET_DB; more than AGC_DEADBAND off, it
 *        moves at most AGC_RATE dB per second, AGC_MAX dB either way:
 *        someone quiet for a while gets a bit louder, someone loud for a
 *        while a bit quieter. Slow and with a dead band on purpose, so a
 *        voice never audibly goes up and down;
 *      - a compressor: a sudden shout (CS match) is turned down within
 *        milliseconds and let go slowly; normal talk is barely touched.
 *    Their Discord volume slider still applies on top.
 *
 * 2. "Lautstärke angleichen" (one click): sets that user's Discord volume
 *    slider from how they sounded over the whole call so far: typical level
 *    (70th percentile of speech) to TARGET_DB, spikes (98th percentile) not
 *    above PEAK_MAX_DB, inside Discord's 5..200 %. With Auto-Ausgleich on,
 *    the leveller's current correction is taken off, so they don't add up.
 *    Fewer than MIN_SPEECH_S seconds of speech: nothing is changed.
 *
 * How: Discord plays every user through their own Web Audio chain
 * (MediaEngineStore -> connection.outputs[userId]: streamSourceNode ->
 * gainNode = their slider). The chain is cut there and our nodes go in
 * between: source -> agc -> compressor -> trim -> gainNode. Anything going
 * wrong while cutting puts Discord's own connection back. The browser's
 * compressor adds its own make-up gain; `trim` takes it off again
 * (measured once offline), so normal speech keeps its loudness.
 *
 * Measuring: an AnalyserNode on streamSourceNode (before all of the above)
 * reads the user's own loudness every SAMPLE_MS (RMS, dBFS). The whole call
 * is kept per user as a histogram of their speech levels (BIN_DB steps, a
 * few hundred numbers, however long the call). Someone who left (or
 * everyone, after I left) is forgotten FORGET_MS later; back before that,
 * their history goes on. Reloading the script keeps the history.
 *
 * Runs inside Discord's page, loaded by the Vesktop bridge
 * (streamcontroller/discord-deafen/vesktop/vencord-bridge.js) from
 * ~/.config/vesktop/vc-renderer/ (modules/home/vesktop.nix). Uses
 * Vencord's runtime API only, so no Vencord build. Running it again
 * replaces the old copy.
 */
(() => {
  const SAMPLE_MS = 100;
  const SCAN_MS = 2_000;
  const FORGET_MS = 5 * 60_000; // history of someone no longer in my call
  const GATE_DB = -45;      // quieter = not speaking
  const BIN_DB = 0.5;       // histogram step
  const BINS = Math.ceil(-GATE_DB / BIN_DB);
  const TARGET_DB = -22;    // typical speech level everyone gets (normal
                            // speech measured -20..-23 here, 2026-12-28)
  const PEAK_MAX_DB = -6;   // spikes stay below this (manual button)
  const MIN_SPEECH_S = 3;
  const MIN_VOL = 5;
  const MAX_VOL = 200;      // Discord's slider ends here
  // Auto-Ausgleich
  // Calm on purpose (owner: no voice going up and down all the time):
  const AGC_WINDOW_MS = 20_000; // judged by the last ~20 s of their speech
  const AGC_DEADBAND = 3;       // dB off target before it moves at all
  const AGC_MAX = 6;            // dB, the most it raises or lowers
  const AGC_RATE = 0.3;         // dB per second, so changes are not heard
  // only real shouts: soft knee from -13 dBFS, slow release, no pumping
  const COMP = { threshold: -8, knee: 10, ratio: 3, attack: 0.01, release: 0.5 };
  const AUTO_KEY = "vc-autovolume-auto";
  const USERS_KEY = "vc-autovolume-users";
  const ITEM_ID = "vc-auto-volume";

  const previous = window.__autoVolume;
  if (previous) previous.stop();

  // userId -> { analyser, source, gain, chain, short, agcDb } while in my call
  const meters = new Map();
  // userId -> { bins: Uint32Array, speech: count, goneSince: time | null }
  const history = (previous && previous.history) || new Map();
  const buf = new Float32Array(4096);
  let timers = [];
  let patched = null;
  let trimGain = null;      // 1 / compressor make-up, null until measured
  // Saved in Vencord's DataStore (Discord has no localStorage), read in start().
  let auto = true;          // default for everyone
  let overrides = {};       // userId -> true/false: own setting of that person
  const enabled = id => (id in overrides ? overrides[id] : auto);

  const W = () => window.Vencord && window.Vencord.Webpack;
  const fromDb = db => 10 ** (db / 20);

  const connection = () => {
    const store = W().Common.MediaEngineStore;
    const engine = store && store.getMediaEngine();
    for (const c of (engine && engine.connections) || []) {
      if (!c.destroyed && c.context !== "stream" && c.outputs) return c;
    }
    return null;
  };

  // -- compressor make-up gain, measured once -------------------------------

  const compressor = ctx => {
    const c = ctx.createDynamicsCompressor();
    c.threshold.value = COMP.threshold;
    c.knee.value = COMP.knee;
    c.ratio.value = COMP.ratio;
    c.attack.value = COMP.attack;
    c.release.value = COMP.release;
    return c;
  };

  const measureMakeup = async () => {
    // a quiet tone (below the threshold) only gets the make-up gain
    const rate = 48_000;
    const ctx = new OfflineAudioContext(1, rate, rate);
    const osc = ctx.createOscillator();
    const level = ctx.createGain();
    level.gain.value = fromDb(-40);
    osc.connect(level).connect(compressor(ctx)).connect(ctx.destination);
    osc.start();
    const out = (await ctx.startRendering()).getChannelData(0).subarray(rate / 2);
    let sum = 0;
    for (const x of out) sum += x * x;
    const rms = Math.sqrt(sum / out.length);
    const makeup = rms / (fromDb(-40) / Math.SQRT2);
    trimGain = makeup > 0.5 && makeup < 20 ? 1 / makeup : 1;
    console.log(`[autovolume] compressor make-up ${(20 * Math.log10(makeup)).toFixed(1)} dB, trimmed`);
  };

  // -- our nodes in Discord's chain ----------------------------------------

  const attach = m => {
    if (m.chain || trimGain === null) return;
    const ctx = m.source.context;
    try {
      m.source.disconnect(m.gain);            // throws if not connected like that
    } catch (e) {
      if (!m.warned) console.warn("[autovolume] chain not as expected, leaving it", e);
      m.warned = true;
      return;
    }
    try {
      const agc = ctx.createGain();
      agc.gain.value = fromDb(m.agcDb);
      const comp = compressor(ctx);
      const trim = ctx.createGain();
      trim.gain.value = trimGain;
      m.source.connect(agc);
      agc.connect(comp).connect(trim).connect(m.gain);
      m.chain = { agc, comp, trim };
    } catch (e) {
      console.error("[autovolume] could not insert, Discord's chain restored", e);
      try { m.source.connect(m.gain); } catch (e2) { /* nothing left to do */ }
    }
  };

  const detach = m => {
    if (!m.chain) return;
    try { m.source.disconnect(m.chain.agc); } catch (e) { /* source gone */ }
    try { m.chain.trim.disconnect(); } catch (e) { /* already */ }
    try { m.source.connect(m.gain); } catch (e) { /* source gone */ }
    m.chain = null;
  };

  const drop = id => {
    const m = meters.get(id);
    if (!m) return;
    detach(m);
    try { m.source.disconnect(m.analyser); } catch (e) { /* already gone */ }
    meters.delete(id);
  };

  const scan = () => {
    const now = Date.now();
    const c = connection();
    const outputs = (c && c.outputs) || {};
    for (const id of [...meters.keys()]) {
      const o = outputs[id];
      const m = meters.get(id);
      if (!o || o.streamSourceNode !== m.source || o.gainNode !== m.gain) drop(id);
    }
    for (const [id, o] of Object.entries(outputs)) {
      if (meters.has(id) || !o.streamSourceNode || !o.gainNode || !o.audioContext) continue;
      const analyser = o.audioContext.createAnalyser();
      analyser.fftSize = buf.length;
      o.streamSourceNode.connect(analyser);
      meters.set(id, { analyser, source: o.streamSourceNode, gain: o.gainNode,
        chain: null, short: null, agcDb: 0 });
      if (!history.has(id)) history.set(id, { bins: new Uint32Array(BINS), speech: 0, goneSince: null });
    }
    apply();
    for (const [id, h] of history) {
      if (meters.has(id)) h.goneSince = null;
      else if (h.goneSince === null) h.goneSince = now;
      else if (now - h.goneSince > FORGET_MS) history.delete(id);
    }
  };

  const sample = () => {
    const step = (AGC_RATE * SAMPLE_MS) / 1000;
    for (const [id, m] of meters) {
      m.analyser.getFloatTimeDomainData(buf);
      let sum = 0;
      for (let i = 0; i < buf.length; i++) sum += buf[i] * buf[i];
      const db = 10 * Math.log10(sum / buf.length + 1e-12);
      if (db <= GATE_DB) continue;            // not speaking: everything holds
      const h = history.get(id);
      if (h) {
        h.bins[Math.min(BINS - 1, Math.floor((db - GATE_DB) / BIN_DB))]++;
        h.speech++;
      }
      m.short = m.short === null ? db : m.short + (db - m.short) * (SAMPLE_MS / AGC_WINDOW_MS);
      if (m.chain) {
        const off = TARGET_DB - m.short;
        const want = Math.abs(off - m.agcDb) <= AGC_DEADBAND ? m.agcDb
          : Math.max(-AGC_MAX, Math.min(AGC_MAX, off));
        m.agcDb += Math.max(-step, Math.min(step, want - m.agcDb));
        m.chain.agc.gain.setTargetAtTime(fromDb(m.agcDb), m.source.context.currentTime, 0.1);
      }
    }
  };

  // -- manual button -------------------------------------------------------

  const quantile = (h, q) => {
    const want = q * h.speech;
    let seen = 0;
    for (let i = 0; i < BINS; i++) {
      seen += h.bins[i];
      if (seen >= want) return GATE_DB + (i + 0.5) * BIN_DB;
    }
    return 0;
  };
  const seconds = id => {
    const h = history.get(id);
    return h ? Math.round((h.speech * SAMPLE_MS) / 1000) : 0;
  };
  const spoken = id => {
    const s = seconds(id);
    return s < 120 ? `${s} s` : `${Math.round(s / 60)} min`;
  };

  const adjust = user => {
    const { Common } = W();
    const name = user.globalName || user.username;
    const h = history.get(user.id);
    if (!h || seconds(user.id) < MIN_SPEECH_S) {
      Common.showToast(`${name} hat im Call noch zu wenig gesprochen (${spoken(user.id)})`, 2);
      return;
    }
    const m = meters.get(user.id);
    const agcDb = m && m.chain ? m.agcDb : 0;
    const level = quantile(h, 0.7);
    const peak = quantile(h, 0.98);
    const gain = Math.min(TARGET_DB - level, PEAK_MAX_DB - peak) - agcDb;
    const volume = Math.max(MIN_VOL, Math.min(MAX_VOL, Math.round(100 * fromDb(gain))));
    const before = Math.round(Common.MediaEngineStore.getLocalVolume(user.id));
    W().findByProps("setLocalVolume").setLocalVolume(user.id, volume);
    const note = volume === MAX_VOL ? " (Maximum)" : "";
    Common.showToast(`${name}: ${before} % → ${volume} %${note}`, 1);
    console.log(`[autovolume] ${name}: level ${level.toFixed(1)} dB, peak ${peak.toFixed(1)} dB, ` +
      `agc ${agcDb.toFixed(1)} dB, ${spoken(user.id)} speech, ${before} -> ${volume} %`);
  };

  const save = (key, value) =>
    window.Vencord.Api.DataStore.set(key, value).catch(e => console.error("[autovolume] could not save", e));
  const apply = () => { for (const [id, m] of meters) (enabled(id) ? attach : detach)(m); };

  // the default for everyone; people with their own setting keep theirs
  const setAuto = on => {
    auto = on;
    save(AUTO_KEY, on);
    apply();
    W().Common.showToast(on ? "Auto-Ausgleich Standard: an" : "Auto-Ausgleich Standard: aus", 1);
  };

  // one person; the same as the default = no own setting any more
  const setUser = (user, on) => {
    if (on === auto) delete overrides[user.id];
    else overrides[user.id] = on;
    save(USERS_KEY, { ...overrides });
    apply();
    const name = user.globalName || user.username;
    W().Common.showToast(`Auto-Ausgleich für ${name}: ${on ? "an" : "aus"}`, 1);
  };

  const menuPatch = (children, props) => {
    const user = props && props.user;
    if (!user || !history.has(user.id)) return;   // only people in (or just left) my call
    const { React, Menu } = W().Common;
    const m = meters.get(user.id);
    const on = enabled(user.id);
    const own = user.id in overrides ? "eigene Einstellung" : "wie Standard";
    const now = m && m.chain ? `, jetzt ${m.agcDb >= 0 ? "+" : ""}${m.agcDb.toFixed(1)} dB` : "";
    const name = user.globalName || user.username;
    const items = [
      React.createElement(Menu.MenuItem, {
        id: ITEM_ID,
        label: "Lautstärke angleichen",
        subtext: `im Call: ${spoken(user.id)} gesprochen`,
        action: () => adjust(user),
      }),
      React.createElement(Menu.MenuCheckboxItem, {
        id: `${ITEM_ID}-user`,
        label: `Auto-Ausgleich für ${name}`,
        subtext: own + (on ? now : ""),
        checked: on,
        action: () => setUser(user, !on),
      }),
      React.createElement(Menu.MenuCheckboxItem, {
        id: `${ITEM_ID}-auto`,
        label: "Auto-Ausgleich Standard (alle)",
        subtext: "für alle ohne eigene Einstellung",
        checked: auto,
        action: () => setAuto(!auto),
      }),
    ];
    const group = window.Vencord.Api.ContextMenu.findGroupChildrenByChildId("user-volume", children);
    if (group) group.push(...items);
    else children.push(React.createElement(Menu.MenuGroup, null, ...items));
  };

  const start = () => {
    const w = W();
    if (!w || !w.Common.MediaEngineStore || !w.Common.Menu || !w.Common.showToast) return false;
    window.Vencord.Api.ContextMenu.addContextMenuPatch("user-context", menuPatch);
    patched = menuPatch;
    timers.push(setInterval(scan, SCAN_MS), setInterval(sample, SAMPLE_MS));
    measureMakeup().catch(e => {
      console.error("[autovolume] make-up measuring failed, no trim", e);
      trimGain = 1;
    }).then(scan);
    Promise.all([
      window.Vencord.Api.DataStore.get(AUTO_KEY),
      window.Vencord.Api.DataStore.get(USERS_KEY),
    ]).then(([savedAuto, savedUsers]) => {
      if (savedAuto === false) auto = false;
      if (savedUsers && typeof savedUsers === "object") overrides = { ...savedUsers };
      apply();
    }).catch(() => { /* keep the defaults */ });
    scan();
    return true;
  };

  const stop = () => {
    timers.forEach(clearInterval);
    timers = [];
    if (patched) window.Vencord.Api.ContextMenu.removeContextMenuPatch("user-context", patched);
    patched = null;
    for (const id of [...meters.keys()]) drop(id);
  };

  window.__autoVolume = { stop, meters, history, adjust, setAuto, setUser };

  // Discord loads its modules after the page: wait for them.
  if (!start()) {
    const wait = setInterval(() => { if (start()) clearInterval(wait); }, 2_000);
    timers.push(wait);
  }
  return "autovolume loaded";
})();
