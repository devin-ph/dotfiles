"use strict";
/* Desktop theme receiver for Zen (theme ADR-0007, DESIGN.md §3.1, §4.2, §7).

   A privileged experiment API with no API of its own: at startup it listens on
   $XDG_RUNTIME_DIR/zen-theme/<profile>.sock. theme-update's "zen" reload builtin connects at
   the midpoint of an activation and sends one line, {"version":1,"request":"apply-palette"};
   the receiver then reads the palette output ($XDG_CONFIG_HOME/theme-generated/palette.json),
   gives every workspace a polarity-aware gradient made from it (Zen's own workspace theme,
   saved like a change made in Zen's theme picker), and fades each window's background from
   the old gradient to the new one in OKLab along what is left of the palette's 1.25 s
   ease-out transition clock. It answers one line:
   {"status":"applied"|"unchanged"|"skipped"|"error", ...}.

   The chrome colours (theme-generated/zen-colors.css: accent, selection, URL bar) are a user
   sheet registered through nsIStyleSheetService, not an @import in userChrome.css: on each
   request the receiver registers the file again under a fresh URI and drops the old sheet, so
   they change live with the gradient.

   When Zen starts (each new window) it applies the palette without a fade, so a theme
   changed while Zen was closed is caught up. Errors with no one to answer (startup) are
   appended to $XDG_STATE_HOME/theme/update.log as "<date> Zen receiver: ...".

   Built and installed by ~/.local/bin/install-zen-receiver, which also sets the
   preferences it needs (see that tool). */

const { setTimeout, clearTimeout } = ChromeUtils.importESModule("resource://gre/modules/Timer.sys.mjs");
const { NetUtil } = ChromeUtils.importESModule("resource://gre/modules/NetUtil.sys.mjs");

const PROTOCOL = 1;
const MAX_REQUEST_BYTES = 512;
const MAX_PALETTE_BYTES = 64 * 1024;
const REQUEST_TIMEOUT_MS = 2000;
// A fade shorter than this is not worth starting: the change is applied at once.
const MIN_FADE_MS = 40;
// Unified transition clock fallback (DESIGN.md §4.2: 1.25 s breathEase ease-out).
const DEFAULT_DURATION_MS = 1250;
const DEFAULT_BEZIER = [0.22, 1.0, 0.36, 1.0];
// Polarity-aware gradient dots, primary first: Zen infers light/dark chrome text from the
// primary dot's lightness. Light uses luminous ivory washi (background -> background_alt);
// Dark uses sumi washi (background -> surface_alt).
const GRADIENT_ROLES = {
  light: ["background", "background_alt"],
  dark: ["background", "surface_alt"],
};
// Shoji veil opacity bounds: Light matches Dark's airy translucent Shoji feel (0.68-0.80)
// while keeping dark ink crisp over blurred haze backgrounds.
const OPACITY_BOUNDS = {
  light: { min: 0.68, max: 0.80 },
  dark: { min: 0.25, max: 0.83 },
};
const HEX = /^#[0-9a-f]{6}$/i;

function env(name) {
  return Services.env.exists(name) ? Services.env.get(name) : "";
}

function paths() {
  const home = Services.dirsvc.get("Home", Ci.nsIFile).path;
  const config = env("XDG_CONFIG_HOME") || PathUtils.join(home, ".config");
  const state = env("XDG_STATE_HOME") || PathUtils.join(home, ".local", "state");
  const runtime = env("XDG_RUNTIME_DIR");
  // One socket per profile (only one Zen can run a profile at a time).
  const profile = PathUtils.filename(PathUtils.profileDir).replace(/[^A-Za-z0-9._-]+/g, "_").slice(0, 48);
  return {
    palette: PathUtils.join(config, "theme-generated", "palette.json"),
    colours: PathUtils.join(config, "theme-generated", "zen-colors.css"),
    log: PathUtils.join(state, "theme", "update.log"),
    directory: runtime ? PathUtils.join(runtime, "zen-theme") : "",
    socket: runtime ? PathUtils.join(runtime, "zen-theme", profile + ".sock") : "",
  };
}

function localFile(path) {
  const file = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
  file.initWithPath(path);
  return file;
}

function fail(reason) {
  throw new Error(reason);
}

function rgb(hex) {
  return [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16));
}

function clamp(value, low, high) {
  return Math.min(high, Math.max(low, value));
}

function srgbToLinear(channel) {
  const u = clamp(channel, 0, 255) / 255;
  return u <= 0.04045 ? u / 12.92 : ((u + 0.055) / 1.055) ** 2.4;
}

function linearToSrgb(value) {
  const v = clamp(value, 0, 1);
  const s = v <= 0.0031308 ? 12.92 * v : 1.055 * (v ** (1 / 2.4)) - 0.055;
  return Math.round(clamp(s, 0, 1) * 255);
}

/* Convert sRGB [r, g, b] to OKLab [L, a, b] (matches palette-interpreter.py). */
function rgbToOklab([r, g, b]) {
  const lr = srgbToLinear(r), lg = srgbToLinear(g), lb = srgbToLinear(b);
  const l = Math.cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb);
  const m = Math.cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb);
  const s = Math.cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb);
  return [
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  ];
}

/* Convert OKLab [L, a, b] back to sRGB [r, g, b]. */
function oklabToRgb([L, a, b]) {
  const l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3;
  const m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3;
  const s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3;
  return [
    linearToSrgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    linearToSrgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    linearToSrgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
  ];
}

/* Interpolate two sRGB [r, g, b] colours in OKLab so Light<->Dark transitions stay warm
   and luminous instead of dipping through muddy mid-grey. */
function mixOklabRgb(fromRgb, toRgb, weight) {
  const t = clamp(weight, 0, 1);
  if (t <= 0) return fromRgb.slice();
  if (t >= 1) return toRgb.slice();
  const a = rgbToOklab(fromRgb), b = rgbToOklab(toRgb);
  return oklabToRgb([
    a[0] + (b[0] - a[0]) * t,
    a[1] + (b[1] - a[1]) * t,
    a[2] + (b[2] - a[2]) * t,
  ]);
}

function dotLightness(c) {
  return Math.round(((Math.max(...c) + Math.min(...c)) / 2 / 255) * 100);
}

/* The palette's easing curve (CSS cubic-bezier) at time fraction x. */
function ease([x1, y1, x2, y2], x) {
  if (x <= 0) return 0;
  if (x >= 1) return 1;
  const cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx;
  const cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by;
  let low = 0, high = 1, t = x;
  for (let i = 0; i < 40; i++) {
    const value = ((ax * t + bx) * t + cx) * t;
    if (Math.abs(value - x) < 1e-7) break;
    if (value < x) low = t; else high = t;
    t = (low + high) / 2;
  }
  return ((ay * t + by) * t + cy) * t;
}

/* The parts of the palette output the receiver uses, validated. */
function parsePalette(text) {
  if (text.length > MAX_PALETTE_BYTES) fail("palette-too-large");
  let document;
  try {
    document = JSON.parse(text);
  } catch {
    fail("palette-invalid-json");
  }
  const rawPolarity = document?.polarity;
  if (rawPolarity !== undefined && rawPolarity !== "light" && rawPolarity !== "dark") {
    fail("palette-invalid-polarity");
  }
  const polarity = rawPolarity === "light" ? "light" : "dark";
  const roles = document?.roles, surface = document?.surface, glass = document?.glass, clock = document?.transition;
  const gradientRoles = GRADIENT_ROLES[polarity];
  for (const role of gradientRoles) {
    if (typeof roles?.[role] !== "string" || !HEX.test(roles[role])) fail("palette-missing-" + role);
  }
  const alpha = surface?.veil_alpha ?? glass?.veil_alpha ?? glass?.bg_alpha;
  if (typeof alpha !== "number" || !Number.isFinite(alpha) || alpha < 0 || alpha > 1) fail("palette-missing-veil_alpha");
  if (!clock || typeof clock !== "object") fail("palette-missing-transition");
  const start = clock.start;
  const duration = clock.duration_ms ?? DEFAULT_DURATION_MS;
  const bezier = clock.bezier ?? DEFAULT_BEZIER;
  if (!(start === null || (typeof start === "number" && Number.isFinite(start)))) fail("palette-invalid-transition");
  if (typeof duration !== "number" || !Number.isFinite(duration) || duration < 0) fail("palette-invalid-transition");
  if (!Array.isArray(bezier) || bezier.length !== 4 || !bezier.every(Number.isFinite) ||
      bezier[0] < 0 || bezier[0] > 1 || bezier[2] < 0 || bezier[2] > 1) fail("palette-invalid-transition");
  return {
    polarity,
    colours: gradientRoles.map(role => rgb(roles[role])),
    alpha,
    clock: { start, duration, bezier },
  };
}

/* Map the surface policy's Shoji veil_alpha to Zen's workspace gradient opacity.
   Light polarity uses veil_alpha in [0.68, 0.80] for airy Shoji translucency;
   Dark polarity uses [0.25, 0.83]. */
function gradientOpacity(alpha, polarity) {
  const bounds = OPACITY_BOUNDS[polarity === "light" ? "light" : "dark"];
  return Math.round(clamp(alpha, bounds.min, bounds.max) * 1000) / 1000;
}

function themeKey(theme) {
  const dots = (theme?.gradientColors || []).map(dot => [dot.isCustom ? String(dot.c) : dot.c, !!dot.isPrimary]);
  return JSON.stringify([dots, Math.round((theme?.opacity ?? -1) * 1000)]);
}

function extractRgbDots(theme) {
  const dots = theme?.gradientColors;
  if (!Array.isArray(dots) || !dots.length) return null;
  const colours = [];
  for (const dot of dots) {
    if (Array.isArray(dot?.c) && dot.c.length === 3 && dot.c.every(n => typeof n === "number" && Number.isFinite(n))) {
      colours.push(dot.c.slice());
    } else if (typeof dot?.c === "string" && HEX.test(dot.c)) {
      colours.push(rgb(dot.c));
    } else {
      return null;
    }
  }
  return colours;
}

this.desktopTheme = class extends ExtensionAPI {
  onStartup() {
    this.stopped = false;
    this.connections = new Set();
    this.serial = Promise.resolve();
    this.logChain = Promise.resolve();
    this.fades = new WeakMap();
    this.paths = paths();
    this.observer = { observe: () => this.catchUp() };
    this.sheet = null;
    this.sheetText = null;
    try {
      this.loadChromeColours(this.readSync(this.paths.colours));
    } catch (error) {
      this.log(`chrome colours not loaded (${error.message})`);
    }
    Services.obs.addObserver(this.observer, "browser-delayed-startup-finished");
    try {
      this.listen();
    } catch (error) {
      this.log(`not listening (${error.message}); Zen will not follow theme changes until it restarts`);
    }
    this.catchUp();
  }

  getAPI() {
    return { desktopTheme: {} };
  }

  log(message) {
    const now = new Date();
    const pad = value => String(value).padStart(2, "0");
    const date = `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())} ` +
      `${pad(now.getHours())}:${pad(now.getMinutes())}:${pad(now.getSeconds())}`;
    console.warn("Zen receiver:", message);
    this.logChain = this.logChain
      .then(() => IOUtils.writeUTF8(this.paths.log, `${date} Zen receiver: ${message}\n`, { mode: "appendOrCreate" }))
      .catch(() => {});
    return this.logChain;
  }

  readSync(path) {
    const file = localFile(path);
    if (!file.exists()) fail("colours-unreadable");
    const stream = Cc["@mozilla.org/network/file-input-stream;1"].createInstance(Ci.nsIFileInputStream);
    stream.init(file, 0x01, 0, 0);
    try {
      return NetUtil.readInputStreamToString(stream, stream.available(), { charset: "UTF-8" });
    } finally {
      stream.close();
    }
  }

  /* Register zen-colors.css as a user sheet (user !important beats Zen's author !important and
     its inline accent), replacing the previous one. The new sheet is registered before the old is
     dropped, so there is no frame without colours. Returns whether anything changed. */
  loadChromeColours(text) {
    if (!text.trim()) fail("colours-empty");
    if (/\$\{|\{\{/.test(text)) fail("colours-unexpanded");
    if (text === this.sheetText && this.sheet) return false;
    const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
    const uri = Services.io.newURI("data:text/css;charset=utf-8," + encodeURIComponent(text));
    sss.loadAndRegisterSheet(uri, sss.USER_SHEET);
    const old = this.sheet;
    this.sheet = uri;
    this.sheetText = text;
    if (old && sss.sheetRegistered(old, sss.USER_SHEET)) sss.unregisterSheet(old, sss.USER_SHEET);
    return true;
  }

  dropChromeColours() {
    if (!this.sheet) return;
    try {
      const sss = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
      if (sss.sheetRegistered(this.sheet, sss.USER_SHEET)) sss.unregisterSheet(this.sheet, sss.USER_SHEET);
    } catch {}
    this.sheet = null;
  }

  listen() {
    const { directory, socket } = this.paths;
    if (!socket) fail("XDG_RUNTIME_DIR is not set");
    const dir = localFile(directory);
    if (!dir.exists()) dir.create(Ci.nsIFile.DIRECTORY_TYPE, 0o700);
    if (dir.isSymlink() || !dir.isDirectory() || (dir.permissions & 0o777) !== 0o700) fail(`unsafe socket directory ${directory}`);
    // Left behind by a Zen that crashed: the profile lock means no live receiver owns it.
    const stale = localFile(socket);
    let present = false;
    try { present = stale.exists() || stale.isSymlink(); } catch {}
    if (present) stale.remove(false);
    this.server = Cc["@mozilla.org/network/server-socket;1"].createInstance(Ci.nsIServerSocket);
    this.server.initWithFilename(localFile(socket), 0o600, 4);
    this.ownsSocket = true;
    this.server.asyncListen(this);
  }

  enqueue(origin) {
    const task = this.serial.then(() => this.apply(origin));
    this.serial = task.catch(() => {});
    return task;
  }

  catchUp() {
    if (this.stopped) return;
    this.enqueue("startup").then(
      result => { if (result.status === "error") this.log(`startup catch-up failed (${result.reason})`); },
      error => this.log(`startup catch-up failed (${error.message})`));
  }

  /* A window whose workspaces are ready, or null (still starting, or only private windows). */
  async readyWindow() {
    for (const win of Services.wm.getEnumerator("navigator:browser")) {
      const spaces = win.gZenWorkspaces, picker = win.gZenThemePicker;
      if (win.closed || win.closing || !spaces || !picker || spaces.privateWindowOrDisabled) continue;
      if (typeof spaces.getWorkspaces !== "function" || typeof spaces.saveWorkspace !== "function" ||
          typeof picker.onWorkspaceChange !== "function" || typeof picker.calculateInitialPosition !== "function" ||
          !picker.browserBackgroundElement || !picker.toolbarBackgroundElement) fail("zen-api-incompatible");
      if (spaces.promiseInitialized) await spaces.promiseInitialized;
      if (picker.promiseInitialized) await picker.promiseInitialized;
      if (!win.closed && !win.closing) return win;
    }
    return null;
  }

  gradient(win, palette, previous) {
    const picker = win.gZenThemePicker;
    const dots = palette.colours.map((c, index) => {
      const position = picker.calculateInitialPosition(c);
      return {
        c, isCustom: false, algorithm: "floating", isPrimary: index === 0,
        lightness: dotLightness(c),
        position: { x: Math.round(position.x), y: Math.round(position.y) },
        type: "explicit-lightness",
      };
    });
    return {
      type: "gradient", gradientColors: dots, opacity: gradientOpacity(palette.alpha, palette.polarity),
      texture: Number.isFinite(previous?.texture) ? previous.texture : 0,
    };
  }

  async apply(origin) {
    try {
      if (this.stopped) return { status: "skipped", reason: "receiver-stopped" };
      let chrome = false;
      try {
        chrome = this.loadChromeColours(await IOUtils.readUTF8(this.paths.colours));
      } catch (error) {
        if (origin !== "startup") fail(error.message);
      }
      let text;
      try {
        text = await IOUtils.readUTF8(this.paths.palette);
      } catch {
        fail("palette-unreadable");
      }
      const palette = parsePalette(text);
      const win = await this.readyWindow();
      if (!win) return chrome ? { status: "applied", workspaces: 0, chrome } : { status: "skipped", reason: "no-window" };
      const spaces = win.gZenWorkspaces;
      const changed = [];
      const previousThemes = new Map();
      for (const workspace of spaces.getWorkspaces()) {
        const theme = this.gradient(win, palette, workspace.theme);
        if (themeKey(theme) === themeKey(workspace.theme)) continue;
        previousThemes.set(workspace.uuid, workspace.theme);
        const copy = win.structuredClone(workspace);
        copy.theme = theme;
        changed.push(copy);
      }
      if (!changed.length) return chrome ? { status: "applied", workspaces: 0, chrome } : { status: "unchanged" };
      for (const workspace of changed) spaces.saveWorkspace(workspace);
      // saveWorkspace hands the list to every window asynchronously.
      await new Promise(resolve => Services.tm.dispatchToMainThread(resolve));
      if (this.stopped) return { status: "skipped", reason: "receiver-stopped" };

      const { start, duration, bezier } = palette.clock;
      const now = Date.now();
      const end = start === null ? now : start + duration;
      const fadeMs = origin === "startup" || end - now < MIN_FADE_MS ? 0 : Math.round(end - now);
      const changedById = new Map(changed.map(workspace => [workspace.uuid, workspace]));
      const fading = [];
      for (const other of Services.wm.getEnumerator("navigator:browser")) {
        const active = other.gZenWorkspaces?.getActiveWorkspace?.();
        if (!other.closed && other.gZenThemePicker && active && changedById.has(active.uuid)) {
          this.fades.get(other)?.cancel();
          if (fadeMs) {
            const targetWorkspace = changedById.get(active.uuid);
            const fromTheme = previousThemes.get(active.uuid);
            const useOklab = typeof other.gZenThemePicker.getGradientForWorkspace === "function" &&
              !!extractRgbDots(fromTheme);
            if (!useOklab) {
              // Fallback: Zen keeps the old gradient underneath and reveals the new one via opacity.
              other.gZenThemePicker.previousBackgroundOpacity = 0;
            }
            fading.push({ win: other, fromTheme, targetWorkspace, useOklab });
          }
        }
      }
      for (const workspace of changed) win.gZenThemePicker.onWorkspaceChange(workspace);
      const progress = fraction => duration ? ease(bezier, fraction) : 1;
      const from = progress((now - (start ?? now)) / (duration || 1));
      for (const entry of fading) {
        this.fade(entry.win, start, duration, from, progress, entry.fromTheme, entry.targetWorkspace, entry.useOklab);
      }
      return { status: "applied", workspaces: changed.length, fade_ms: fadeMs, chrome, polarity: palette.polarity };
    } catch (error) {
      return { status: "error", reason: error.message };
    }
  }

  /* Interpolate the workspace gradient in OKLab along the remaining breathEase clock when
     Zen exposes getGradientForWorkspace, falling back cleanly to Zen's opacity crossfade. */
  fade(win, start, duration, from, progress, fromTheme, targetWorkspace, useOklab) {
    const picker = win.gZenThemePicker;
    const elements = [picker.browserBackgroundElement, picker.toolbarBackgroundElement];
    const rootStyle = win.document?.documentElement?.style;
    const setOpacity = value => elements.forEach(element => element.style.setProperty("--zen-background-opacity", String(value)));
    const fromColours = useOklab ? extractRgbDots(fromTheme) : null;
    const toTheme = targetWorkspace?.theme;
    const toColours = useOklab ? extractRgbDots(toTheme) : null;
    const fromOpacity = Number.isFinite(fromTheme?.opacity) ? fromTheme.opacity : (toTheme?.opacity ?? 0.85);
    const toOpacity = Number.isFinite(toTheme?.opacity) ? toTheme.opacity : fromOpacity;
    const oklabReady = !!(useOklab && rootStyle && fromColours && toColours && fromColours.length && toColours.length);

    let cancelled = false, timer = null;
    const applyOklabStep = value => {
      const dots = toTheme.gradientColors.map((dot, index) => {
        const src = fromColours[Math.min(index, fromColours.length - 1)];
        const dst = toColours[index];
        const mixed = mixOklabRgb(src, dst, value);
        return { ...dot, c: mixed, lightness: dotLightness(mixed) };
      });
      const stepTheme = {
        ...toTheme,
        gradientColors: dots,
        opacity: Math.round((fromOpacity + (toOpacity - fromOpacity) * value) * 1000) / 1000,
      };
      const gradient = picker.getGradientForWorkspace(stepTheme);
      if (typeof gradient !== "string" || !gradient) return false;
      rootStyle.setProperty("--zen-main-browser-background", gradient);
      rootStyle.setProperty("--zen-main-browser-background-toolbar", gradient);
      setOpacity(1);
      return true;
    };

    const finish = () => {
      cancelled = true;
      clearTimeout(timer);
      if (oklabReady && !win.closed && targetWorkspace) {
        try { picker.onWorkspaceChange(targetWorkspace); } catch {}
      }
      setOpacity(1);
      this.fades.delete(win);
    };
    const step = () => {
      if (cancelled || win.closed) return;
      const p = progress((Date.now() - start) / duration);
      const value = from >= 1 ? 1 : clamp((p - from) / (1 - from), 0, 1);
      if (value >= 1) { finish(); return; }
      const rounded = Math.round(value * 1000) / 1000;
      let applied = false;
      if (oklabReady) {
        try { applied = applyOklabStep(rounded); } catch {}
      }
      if (!applied) setOpacity(rounded);
      win.requestAnimationFrame(step);
    };
    // A throttled window (hidden, minimised) still ends on time.
    timer = setTimeout(finish, Math.max(0, start + duration - Date.now()) + 50);
    this.fades.set(win, { cancel: finish });
    win.requestAnimationFrame(step);
  }

  onSocketAccepted(server, transport) {
    if (this.stopped) {
      transport.close(Cr.NS_BINDING_ABORTED);
      return;
    }
    const input = transport.openInputStream(0, 0, 0);
    const output = transport.openOutputStream(0, 0, 0);
    const pump = Cc["@mozilla.org/network/input-stream-pump;1"].createInstance(Ci.nsIInputStreamPump);
    const state = { done: false, processing: false, bytes: "", transport, pump, timer: null };
    this.connections.add(state);
    const finish = async response => {
      if (state.done) return;
      state.done = true;
      clearTimeout(state.timer);
      try {
        // nsIOutputStream writes byte strings, so escape non-ASCII JSON characters.
        const wire = JSON.stringify(response).replace(/[^\x00-\x7f]/g,
          char => "\\u" + char.charCodeAt(0).toString(16).padStart(4, "0")) + "\n";
        const source = Cc["@mozilla.org/io/string-input-stream;1"].createInstance(Ci.nsIStringInputStream);
        source.setByteStringData(wire);
        await new Promise((resolve, reject) => NetUtil.asyncCopy(source, output, status => {
          if (Components.isSuccessCode(status)) resolve();
          else reject(new Error("reply-copy-failed:" + status));
        }));
      } catch (error) {
        console.warn("Zen receiver: reply not sent", error);
      }
      // The copy closed the output; the peer's EOF ends the pump. Clean up regardless.
      state.timer = setTimeout(() => {
        try { pump.cancel(Cr.NS_BINDING_ABORTED); } catch {}
        try { transport.close(Cr.NS_OK); } catch {}
        this.connections.delete(state);
      }, REQUEST_TIMEOUT_MS);
    };
    state.timer = setTimeout(() => finish({ status: "error", reason: "request-timeout" }), REQUEST_TIMEOUT_MS);
    pump.init(input, 0, 0, true);
    pump.asyncRead({
      QueryInterface: ChromeUtils.generateQI(["nsIStreamListener", "nsIRequestObserver"]),
      onStartRequest() {},
      onDataAvailable: (request, stream, offset, count) => {
        const reader = Cc["@mozilla.org/scriptableinputstream;1"].createInstance(Ci.nsIScriptableInputStream);
        reader.init(stream);
        if (state.done || state.processing || state.bytes.length + count > MAX_REQUEST_BYTES) {
          // The pump requires consuming the announced bytes even when rejecting.
          for (let left = count; left > 0; left -= MAX_REQUEST_BYTES) reader.read(Math.min(left, MAX_REQUEST_BYTES));
          if (!state.done && !state.processing) finish({ status: "error", reason: "request-too-large" });
          return;
        }
        state.bytes += reader.read(count);
        const newline = state.bytes.indexOf("\n");
        if (newline < 0) return;
        if (state.bytes.slice(newline + 1).length) {
          finish({ status: "error", reason: "single-line-required" });
          return;
        }
        let message;
        try {
          message = JSON.parse(state.bytes.slice(0, newline));
        } catch {
          finish({ status: "error", reason: "invalid-json" });
          return;
        }
        if (message?.version !== PROTOCOL || message?.request !== "apply-palette") {
          finish({ status: "error", reason: "unsupported-request" });
          return;
        }
        state.processing = true;
        this.enqueue("socket").then(finish, error => finish({ status: "error", reason: error.message }));
      },
      onStopRequest: () => {
        if (!state.done && !state.processing) finish({ status: "error", reason: "incomplete-request" });
        if (state.done) {
          clearTimeout(state.timer);
          this.connections.delete(state);
        }
      },
    }, null);
  }

  onStopListening() {}

  onShutdown() {
    this.stopped = true;
    this.dropChromeColours();
    Services.obs.removeObserver(this.observer, "browser-delayed-startup-finished");
    for (const connection of this.connections) {
      clearTimeout(connection.timer);
      try { connection.pump.cancel(Cr.NS_BINDING_ABORTED); } catch {}
      try { connection.transport.close(Cr.NS_BINDING_ABORTED); } catch {}
    }
    this.connections.clear();
    try { this.server?.close(); } catch {}
    if (this.ownsSocket) {
      try {
        const file = localFile(this.paths.socket);
        if (file.exists() && !file.isSymlink()) file.remove(false);
      } catch {}
    }
  }
};
