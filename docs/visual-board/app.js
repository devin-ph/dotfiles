/* Washi, Shoji & Ink — Interactive Visual Board Controller */
(function () {
  'use strict';

  const {
    BUILTIN_WALLPAPERS,
    interpretPalette,
    blendPalettes,
    analyseImageBitmap,
    hexToRgbStr,
    hexToOklch,
    contrastRatio,
  } = window.WashiOKLCH;

  const state = {
    wallpapers: BUILTIN_WALLPAPERS.slice(),
    currentIdx: 0,
    threshold: 0.54,
    botanicalMode: 'zen',
    activeSysMetric: 'CPU',
    sysData: {
      CPU: { pct: 28, device: 'AMD Ryzen 7 7735HS', headline: '28% · 2.4 GHz', specs: [['Nhiệt độ', '46°C'], ['Luồng hoạt động', '6 cores'], ['Tải 1m', '0.72']], curve: 'M0,52 C36,48 58,36 92,40 C128,44 150,24 188,30 C224,36 254,42 300,28' },
      GPU: { pct: 8, device: 'AMD Radeon 680M (iGPU)', headline: '8% · dGPU ngủ', specs: [['Nhiệt độ', '41°C'], ['RTX 4060', 'Suspended'], ['Tần số', '144 Hz']], curve: 'M0,62 C44,60 76,58 118,54 C162,50 198,59 242,56 C268,54 284,58 300,57' },
      MEM: { pct: 42, device: 'LPDDR5 · 14.9 GiB', headline: '6.2 / 14.9 GiB', specs: [['Đang dùng', '6.2 GiB'], ['Bộ nhớ đệm', '2.8 GiB'], ['Swap', '0 MiB']], curve: 'M0,44 C48,43 88,41 136,40 C184,39 222,38 264,37 L300,36' },
      DSK: { pct: 19, device: 'NVMe SSD · /home', headline: '98 / 512 GiB', specs: [['Đọc', '12 MB/s'], ['Ghi', '3.4 MB/s'], ['Còn trống', '414 GiB']], curve: 'M0,60 C34,58 58,42 94,54 C132,64 166,34 206,50 C244,62 270,48 300,52' },
    },
    veilOffset: 0,
    blurOverride: null,
    grainOverride: null,
    radius: 16,
    playing: true,
    activeWs: 1,
    openSheet: null,
    launcherMode: 'apps',
    fixedDarkPreview: false,
    shownPalette: null,
    targetPalette: null,
    animFrame: null,
    wpLayerToggle: false,
  };

  // -- Helpers ------------------------------------------------------------------------------

  const $ = (id) => document.getElementById(id);
  const easeBreath = (t) => 1 - Math.pow(1 - t, 3.2);

  function applyPaletteToDom(pal) {
    const r = pal.roles;
    const s = pal.surface;
    const root = document.documentElement.style;
    const veilAlpha = Math.max(0.55, Math.min(0.98, s.veilAlpha + state.veilOffset));
    const washiAlpha = Math.max(0.70, Math.min(0.99, s.washiAlpha + state.veilOffset * 0.5));
    const blur = state.blurOverride !== null ? state.blurOverride : s.blur;
    const grain = state.grainOverride !== null ? state.grainOverride : s.grain;

    const map = {
      '--bg': r.background,
      '--bg-alt': r.background_alt,
      '--surface': r.surface,
      '--surface-alt': r.surface_alt,
      '--fg': r.foreground,
      '--fg-bright': r.foreground_bright,
      '--fg-muted': r.foreground_muted,
      '--accent': r.accent,
      '--accent-bright': r.accent_bright,
      '--accent-alt': r.accent_alt,
      '--border': r.border,
      '--border-active': r.border_active,
      '--selection': r.selection,
      '--success': r.success,
      '--warning': r.warning,
      '--error': r.error,
      '--info': r.info,
      '--on-accent': r.on_accent,
      '--on-selection': r.on_selection,
      '--on-error': r.on_error,
      '--art-tone': r.accent_alt,
      '--bg-rgb': hexToRgbStr(r.background),
      '--surface-rgb': hexToRgbStr(r.surface),
      '--fg-rgb': hexToRgbStr(r.foreground),
      '--accent-rgb': hexToRgbStr(r.accent),
      '--accent-alt-rgb': hexToRgbStr(r.accent_alt),
      '--art-tone-rgb': hexToRgbStr(r.accent_alt),
      '--border-rgb': hexToRgbStr(r.border),
      '--selection-rgb': hexToRgbStr(r.selection),
      '--shadow-rgb': hexToRgbStr(r.shadow),
      '--veil-alpha': veilAlpha.toFixed(3),
      '--washi-alpha': washiAlpha.toFixed(3),
      '--shadow-alpha': s.shadowAlpha.toFixed(3),
      '--scrim-alpha': s.scrimAlpha.toFixed(3),
      '--grain-opacity': grain.toFixed(4),
      '--haze-blur': `${blur}px`,
      '--squircle-win': `${state.radius}px`,
      '--squircle-sheet': `${state.radius + 2}px`,
    };
    for (const [k, v] of Object.entries(map)) root.setProperty(k, v);

    $('valVeil').textContent = veilAlpha.toFixed(2);
    $('valBlur').textContent = `${blur} px`;
    $('valGrain').textContent = `${(grain * 100).toFixed(1)}%`;
    $('valRadius').textContent = `${state.radius} px`;
  }

  function animateToPalette(nextPal, instant = false) {
    if (state.animFrame) cancelAnimationFrame(state.animFrame);
    state.targetPalette = nextPal;
    if (instant || !state.shownPalette) {
      state.shownPalette = nextPal;
      applyPaletteToDom(nextPal);
      renderInspector(nextPal);
      return;
    }
    const from = state.shownPalette;
    const start = performance.now();
    const duration = 1100;
    function tick(now) {
      const raw = Math.min(1, (now - start) / duration);
      const t = easeBreath(raw);
      state.shownPalette = blendPalettes(from, nextPal, t);
      applyPaletteToDom(state.shownPalette);
      if (raw < 1) {
        state.animFrame = requestAnimationFrame(tick);
      } else {
        state.shownPalette = nextPal;
        applyPaletteToDom(nextPal);
        renderInspector(nextPal);
      }
    }
    state.animFrame = requestAnimationFrame(tick);
    renderInspector(nextPal);
  }

  function setWallpaperImages(src) {
    const a = $('stageWpA'), b = $('stageWpB');
    const url = `url("${src}")`;
    if (!state.wpLayerToggle) {
      b.style.backgroundImage = url;
      b.style.opacity = '1';
      a.style.opacity = '0';
    } else {
      a.style.backgroundImage = url;
      a.style.opacity = '1';
      b.style.opacity = '0';
    }
    state.wpLayerToggle = !state.wpLayerToggle;
    $('pickerWp').style.backgroundImage = url;
    $('lockWp').style.backgroundImage = url;
  }

  function selectWallpaper(idx, instant = false) {
    state.currentIdx = Math.max(0, Math.min(state.wallpapers.length - 1, idx));
    const wp = state.wallpapers[state.currentIdx];
    const pal = interpretPalette(wp.analysis, state.threshold, { botanical: state.botanicalMode !== 'off' });
    setWallpaperImages(wp.src);
    animateToPalette(pal, instant);
    $('wpSubtitle').textContent = `${wp.name} · ${wp.subtitle || 'User wallpaper'}`;
    const icon = pal.polarity === 'light' ? '☀ Light' : '☾ Dark';
    $('polarityBadge').textContent = `${icon} · L ${pal.brightness.toFixed(2)}`;
    $('galleryPolarityCue').textContent = `${icon} · L ${pal.brightness.toFixed(2)}`;
    renderWallpaperStrips();
    renderGalleryDrops(pal);
  }

  function renderGalleryDrops(pal) {
    $('galleryDrops').innerHTML = pal.drops
      .map((hex) => `<span class="ink-drop" style="background:${hex};" title="${hex}"></span>`)
      .join('');
  }

  function renderWallpaperStrips(filter = '') {
    const q = filter.trim().toLowerCase();
    const strip = $('wpStrip');
    strip.innerHTML = '';
    const gThumbs = $('galleryThumbs');
    gThumbs.innerHTML = '';

    state.wallpapers.forEach((wp, i) => {
      const pal = interpretPalette(wp.analysis, state.threshold, { botanical: state.botanicalMode !== 'off' });
      const cue = pal.polarity === 'light' ? '☀' : '☾';

      const chip = document.createElement('button');
      chip.className = 'wp-chip' + (i === state.currentIdx ? ' active' : '');
      chip.innerHTML = `<img src="${wp.src}" alt="${wp.name}"><div class="wp-meta"><span>${wp.name}</span><span>${cue}</span></div>`;
      chip.addEventListener('click', () => selectWallpaper(i));
      strip.appendChild(chip);

      if (!q || wp.name.toLowerCase().includes(q)) {
        const gt = document.createElement('button');
        gt.className = 'gallery-thumb' + (i === state.currentIdx ? ' active' : '');
        gt.title = `${wp.name} (${pal.polarity}, L ${pal.brightness.toFixed(2)})`;
        gt.innerHTML = `<img src="${wp.src}" alt="${wp.name}">`;
        gt.addEventListener('click', () => selectWallpaper(i));
        gThumbs.appendChild(gt);
      }
    });
  }

  // -- 4. Bidirectional OKLCH & WCAG Contrast Inspector -------------------------------------

  function renderInspector(pal) {
    const r = pal.roles;
    const items = [
      ['background', r.background, r.foreground],
      ['background_alt', r.background_alt, r.foreground],
      ['surface', r.surface, r.foreground],
      ['surface_alt', r.surface_alt, r.foreground],
      ['foreground', r.foreground, r.background],
      ['foreground_bright', r.foreground_bright, r.background],
      ['foreground_muted', r.foreground_muted, r.background],
      ['accent', r.accent, r.on_accent],
      ['accent_alt', r.accent_alt, r.on_accent_alt],
      ['selection', r.selection, r.on_selection],
      ['border', r.border, r.background],
      ['border_active', r.border_active, r.background],
      ['success', r.success, r.on_success],
      ['warning', r.warning, r.on_warning],
      ['error', r.error, r.on_error],
      ['info', r.info, r.on_info],
    ];
    $('paletteGrid').innerHTML = items
      .map(([name, hex, ink]) => {
        const [L, C, h] = hexToOklch(hex);
        const refBg = name.startsWith('background') || name.startsWith('surface') ? r.foreground : r.background;
        const cr = contrastRatio(hex, refBg);
        const badge = name === 'border' ? '' : `${cr >= 4.5 ? '✓' : '·'} ${cr.toFixed(1)}:1`;
        return `
          <div class="swatch-card">
            <div class="swatch-chip" style="background:${hex};color:${ink};">
              <span>${hex}</span>
              <span>${badge}</span>
            </div>
            <div class="swatch-info">
              <strong>${name}</strong>
              <span>L ${L.toFixed(2)} · C ${C.toFixed(3)} · ${Math.round(h)}°</span>
            </div>
          </div>`;
      })
      .join('');
  }

  // -- Semi-Implicit Euler Spring (exact port of quickshell/Spring.qml) ---------------------

  function createEulerSpring(initial, spec, onUpdate) {
    let x = initial, v = 0, target = initial, raf = null, last = 0;
    function step(now) {
      if (!last) last = now;
      const dt = Math.min(0.05, Math.max(0, (now - last) / 1000));
      last = now;
      const n = Math.max(1, Math.ceil(dt / 0.004)), h = dt / n;
      for (let i = 0; i < n; i++) {
        v += (-spec.k * (x - target) - spec.c * v) * h;
        x += v * h;
      }
      onUpdate(x);
      if (Math.abs(x - target) < 0.02 && Math.abs(v) < 0.4) {
        x = target;
        v = 0;
        onUpdate(x);
        raf = null;
        last = 0;
      } else {
        raf = requestAnimationFrame(step);
      }
    }
    return {
      to(next) {
        target = next;
        if (!raf) raf = requestAnimationFrame(step);
      },
      jump(val) {
        if (raf) cancelAnimationFrame(raf);
        raf = null;
        last = 0;
        x = target = val;
        v = 0;
        onUpdate(x);
      },
    };
  }

  // -- Interactive Workspaces (Euler Spring Pebble Bloom) -----------------------------------

  const wsSprings = [];
  function initWorkspaces() {
    const row = $('wsRow');
    const occupied = [true, true, true, false, false];
    for (let i = 0; i < 5; i++) {
      const btn = document.createElement('button');
      btn.className = 'ws-dot' + (occupied[i] ? ' occupied' : '') + (i === state.activeWs ? ' active' : '');
      btn.setAttribute('aria-label', `Workspace ${i + 1}`);
      row.appendChild(btn);
      const sp = createEulerSpring(i === state.activeWs ? 24 : 7, { k: 210, c: 29 }, (w) => {
        btn.style.width = `${w.toFixed(1)}px`;
      });
      wsSprings.push({ btn, sp });
      btn.addEventListener('click', () => {
        state.activeWs = i;
        wsSprings.forEach((item, idx) => {
          item.btn.classList.toggle('active', idx === i);
          item.sp.to(idx === i ? 24 : 7);
        });
      });
    }
  }

  // -- Living System Pulse & Intuitive 4-Ring System Sheet ----------------------------------

  const RING_CIRC = 2 * Math.PI * 19;

  function renderSystemSheet() {
    const keys = ['CPU', 'GPU', 'MEM', 'DSK'];
    const row = $('sysRingsRow');
    row.innerHTML = keys
      .map((k) => {
        const d = state.sysData[k];
        const offset = RING_CIRC * (1 - d.pct / 100);
        const warn = d.pct >= 75 ? ' warn' : '';
        const active = state.activeSysMetric === k ? ' active' : '';
        return `
          <button class="sys-ring-btn${active}${warn}" data-sys-key="${k}">
            <div class="ring-wrap">
              <svg viewBox="0 0 48 48">
                <circle class="ring-track" cx="24" cy="24" r="19"/>
                <circle class="ring-arc" cx="24" cy="24" r="19" stroke-dasharray="${RING_CIRC.toFixed(1)}" stroke-dashoffset="${offset.toFixed(1)}"/>
              </svg>
              <span class="ring-val">${d.pct}%</span>
            </div>
            <span class="ring-lbl">${k}</span>
          </button>`;
      })
      .join('');

    row.querySelectorAll('[data-sys-key]').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.activeSysMetric = btn.dataset.sysKey;
        renderSystemSheet();
      });
    });

    const cur = state.sysData[state.activeSysMetric];
    $('sysDevName').textContent = cur.device;
    $('sysDevHeadline').textContent = cur.headline;
    $('sysLinePath').setAttribute('d', cur.curve);
    $('sysAreaPath').setAttribute('d', `${cur.curve} L300,72 L0,72 Z`);
    $('sysSpecsRow').innerHTML = cur.specs
      .map(([k, v]) => `<div class="sys-spec"><small>${k}</small><b>${v}</b></div>`)
      .join('');
    $('sysSummaryTag').textContent = state.sysData.CPU.pct > 65 ? 'Đang tải cao · 62°C' : 'Êm dịu · 46°C';
  }

  function initSystemPulse() {
    renderSystemSheet();
    setInterval(() => {
      const cpu = 20 + Math.round(Math.random() * 22);
      const gpu = 4 + Math.round(Math.random() * 12);
      const mem = 40 + Math.round(Math.random() * 8);
      const dsk = 16 + Math.round(Math.random() * 14);
      state.sysData.CPU.pct = cpu;
      state.sysData.CPU.headline = `${cpu}% · ${(2.1 + cpu / 40).toFixed(1)} GHz`;
      state.sysData.GPU.pct = gpu;
      state.sysData.GPU.headline = `${gpu}% · dGPU ngủ`;
      state.sysData.MEM.pct = mem;
      state.sysData.MEM.headline = `${((mem / 100) * 14.9).toFixed(1)} / 14.9 GiB`;
      state.sysData.DSK.pct = dsk;

      $('pCpu').style.height = `${5 + Math.round((cpu / 100) * 12)}px`;
      $('pGpu').style.height = `${4 + Math.round((gpu / 100) * 12)}px`;
      $('pMem').style.height = `${5 + Math.round((mem / 100) * 12)}px`;
      $('pDsk').style.height = `${4 + Math.round((dsk / 100) * 12)}px`;
      $('sysHint').textContent = `CPU ${cpu}% · GPU ${gpu}% · MEM ${mem}% · DSK ${dsk}%`;
      if (state.openSheet === 'system') renderSystemSheet();
    }, 2600);
  }

  // -- Sheets & Overlays --------------------------------------------------------------------

  const SHEET_MAP = {
    system: { el: 'sheetSystem', btn: 'btnSysPulse' },
    calendar: { el: 'sheetCalendar', btn: 'btnClock' },
    media: { el: 'sheetMedia', btn: 'btnMedia' },
    cc: { el: 'sheetCC', btn: 'btnCC' },
    notif: { el: 'sheetNotif', btn: 'btnNotif' },
  };

  function toggleSheet(name) {
    const next = state.openSheet === name ? null : name;
    state.openSheet = next;
    for (const [key, cfg] of Object.entries(SHEET_MAP)) {
      $(cfg.el).classList.toggle('open', key === next);
      $(cfg.btn).classList.toggle('selected', key === next);
    }
    const sysBtn = $('btnToggleSystem');
    if (sysBtn) sysBtn.classList.toggle('active', next === 'system');
  }

  function closeAllOverlays() {
    toggleSheet(null);
    $('launcherOverlay').classList.remove('open');
    $('polkitOverlay').classList.remove('open');
    $('powerOverlay').classList.remove('open');
    $('btnToggleLauncher').classList.remove('active');
    $('btnTogglePolkit').classList.remove('active');
  }

  // -- Calendar Month Grid ------------------------------------------------------------------

  function renderCalendar() {
    const days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    let html = days.map((d) => `<span class="wd">${d}</span>`).join('');
    html += `<span class="d dim">30</span>`;
    for (let d = 1; d <= 31; d++) {
      html += `<span class="d${d === 8 ? ' today' : ''}">${d}</span>`;
    }
    html += `<span class="d dim">1</span><span class="d dim">2</span><span class="d dim">3</span>`;
    $('calGrid').innerHTML = html;
  }

  // -- Notebook Launcher Modes --------------------------------------------------------------

  const APPS_SAMPLE = [
    ['Zen', '#5d7b93', 'Z'],
    ['Kitty', '#62735f', '›_'],
    ['VSCodium', '#5a6f8c', '{ }'],
    ['Yazi', '#9c7853', '▤'],
    ['Neovim', '#4e7a5b', 'N'],
    ['Zathura', '#8b5e58', '¶'],
    ['Spotify', '#467a56', '♫'],
    ['Discord', '#666b9c', '◈'],
    ['EasyEffects', '#7c6b86', '∿'],
    ['Capture', '#966b4c', '▢'],
  ];

  function renderLauncherBody(mode, query = '') {
    state.launcherMode = mode;
    const labels = { apps: 'Apps', files: 'Files', clipboard: 'Clipboard', emoji: 'Emoji' };
    $('launcherModeStamp').textContent = labels[mode];
    document.querySelectorAll('[data-lmode]').forEach((b) => b.classList.toggle('active', b.dataset.lmode === mode));
    const body = $('launcherBody');
    const q = query.trim().toLowerCase();

    if (mode === 'apps') {
      const list = APPS_SAMPLE.filter(([n]) => !q || n.toLowerCase().includes(q));
      body.innerHTML = `<div class="apps-grid-5">${list
        .map(
          ([name, bg, glyph], i) => `
          <button class="app-tile${i === 0 ? ' selected' : ''}">
            <div class="colloid-icon" style="background:${bg};">${glyph}</div>
            <span>${name}</span>
          </button>`
        )
        .join('')}</div>`;
    } else if (mode === 'files') {
      const files = [
        ['DESIGN.md', '~/dotfiles/docs'],
        ['palette-interpreter.py', '~/dotfiles/theme/.local/bin'],
        ['GLOSSARY-MAP.md', '~/dotfiles'],
        ['0013-polarity-from-wallpaper.md', '~/dotfiles/theme/.config/theme/docs/adr'],
      ].filter(([n]) => !q || n.toLowerCase().includes(q));
      body.innerHTML = files
        .map(
          ([name, dir], i) => `
          <div style="display:flex;justify-content:space-between;padding:10px 12px;border-radius:10px;background:${i === 0 ? 'rgba(var(--accent-rgb),0.11)' : 'transparent'};">
            <strong style="font-size:13px;color:var(--fg-bright);font-weight:500;">${name}</strong>
            <span style="font-size:11.5px;color:var(--fg-muted);font-family:var(--font-mono);">${dir}</span>
          </div>`
        )
        .join('');
    } else if (mode === 'clipboard') {
      body.innerHTML = `
        <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px;">
          <div class="washi-card"><div style="font-size:10.5px;color:var(--accent-bright);margin-bottom:4px;">Pinned · Text</div><div style="font-size:12px;">Washi, Shoji &amp; Ink — poetic organic desktop</div></div>
          <div class="washi-card"><div style="font-size:10.5px;color:var(--fg-muted);margin-bottom:4px;">Colour</div><div style="display:flex;align-items:center;gap:8px;"><span style="width:24px;height:24px;border-radius:7px;background:var(--accent);"></span><span style="font-family:var(--font-mono);font-size:11.5px;">OKLCH Seed</span></div></div>
          <div class="washi-card"><div style="font-size:10.5px;color:var(--fg-muted);margin-bottom:4px;">Code</div><div style="font-family:var(--font-mono);font-size:11px;">rounding_power = 3.3</div></div>
        </div>`;
    } else {
      body.innerHTML = `
        <div style="font-family:var(--font-serif);font-style:italic;font-size:13.5px;color:var(--accent-bright);margin-bottom:8px;">Nature &amp; Quiet Moments</div>
        <div style="display:grid;grid-template-columns:repeat(10,1fr);gap:6px;font-size:22px;text-align:center;">
          ${['🌿', '🍃', '☁️', '🌧️', '🌸', '🍵', '🕯️', '🌙', '☀️', '🌾', '🎐', '📜', '🖋️', '🏔️', '🌊', '🍂', '✨', '🫧', '🪴', '🕊️']
            .map((e, i) => `<div style="padding:8px;border-radius:10px;background:${i === 0 ? 'rgba(var(--accent-rgb),0.12)' : 'transparent'};">${e}</div>`)
            .join('')}
        </div>`;
    }
  }

  // -- 5. Motion Playground (New Silk vs Old Bounce vs Old Linear) --------------------------

  let springDir = false;
  function fireSpringComparison() {
    springDir = !springDir;
    const dist = Math.max(120, $('trackNew').clientWidth - 46);
    const target = springDir ? dist : 0;

    if (!window._spNew) {
      window._spNew = createEulerSpring(0, { k: 210, c: 29 }, (x) => {
        $('puckNew').style.transform = `translateX(${x.toFixed(1)}px)`;
      });
      window._spOld = createEulerSpring(0, { k: 520, c: 13 }, (x) => {
        $('puckOld').style.transform = `translateX(${x.toFixed(1)}px)`;
      });
    }
    window._spNew.to(target);
    window._spOld.to(target);

    const puckLin = $('puckLin');
    puckLin.style.transition = 'transform 420ms linear';
    puckLin.style.transform = `translateX(${target}px)`;
  }

  // -- Drag & Drop / File Upload of Real Wallpapers from ~/Pictures/Wallpapers/ -------------

  function loadUserFiles(fileList) {
    const files = Array.from(fileList).filter((f) => f.type.startsWith('image/'));
    if (!files.length) return;
    let firstAddedIdx = null;
    let remaining = files.length;
    files.forEach((file) => {
      const reader = new FileReader();
      reader.onload = () => {
        const img = new Image();
        img.onload = () => {
          const analysis = analyseImageBitmap(img);
          const cleanName = file.name.replace(/\.[^.]+$/, '').replace(/_/g, ' ');
          const idx = state.wallpapers.length;
          if (firstAddedIdx === null) firstAddedIdx = idx;
          state.wallpapers.push({
            id: `user-${Date.now()}-${idx}`,
            name: cleanName.slice(0, 32),
            subtitle: `Real wallpaper · mean L ${analysis.meanL.toFixed(2)}, med L ${analysis.medL.toFixed(2)}`,
            src: reader.result,
            analysis,
          });
          remaining--;
          if (remaining === 0) selectWallpaper(firstAddedIdx);
        };
        img.src = reader.result;
      };
      reader.readAsDataURL(file);
    });
  }

  // -- Wire All Controls --------------------------------------------------------------------

  function bindEvents() {
    // 3-step Botanical / Floral Experiment Switcher
    document.querySelectorAll('[data-bot-btn]').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.botanicalMode = btn.dataset.botBtn;
        document.body.dataset.botanical = state.botanicalMode;
        document.querySelectorAll('[data-bot-btn]').forEach((b) => b.classList.toggle('active', b === btn));
        selectWallpaper(state.currentIdx, false);
      });
    });

    // Font switcher C / A / B
    const fontNames = {
      C: 'Bộ C — Quiet Botanical (Lora + Be Vietnam Pro + Maple Mono)',
      A: 'Bộ A — Editorial Literary (Newsreader + Plus Jakarta Sans + Maple Mono)',
      B: 'Bộ B — Classical Gallery (Cormorant Garamond + Inter + JetBrains Mono)',
    };
    document.querySelectorAll('[data-font-btn]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const key = btn.dataset.fontBtn;
        document.body.dataset.font = key;
        document.querySelectorAll('[data-font-btn]').forEach((b) => b.classList.toggle('active', b === btn));
        $('fontPresetLabel').textContent = fontNames[key];
      });
    });

    // Calibration sliders
    $('slThreshold').addEventListener('input', (e) => {
      state.threshold = parseFloat(e.target.value);
      $('valThreshold').textContent = state.threshold.toFixed(2);
      selectWallpaper(state.currentIdx, false);
    });
    $('slVeil').addEventListener('input', (e) => {
      state.veilOffset = parseFloat(e.target.value);
      if (state.shownPalette) applyPaletteToDom(state.shownPalette);
    });
    $('slBlur').addEventListener('input', (e) => {
      state.blurOverride = parseInt(e.target.value, 10);
      if (state.shownPalette) applyPaletteToDom(state.shownPalette);
    });
    $('slGrain').addEventListener('input', (e) => {
      state.grainOverride = parseFloat(e.target.value);
      if (state.shownPalette) applyPaletteToDom(state.shownPalette);
    });
    $('slRadius').addEventListener('input', (e) => {
      state.radius = parseInt(e.target.value, 10);
      if (state.shownPalette) applyPaletteToDom(state.shownPalette);
    });
    $('btnResetTune').addEventListener('click', () => {
      state.threshold = 0.54;
      state.veilOffset = 0;
      state.blurOverride = null;
      state.grainOverride = null;
      state.radius = 16;
      $('slThreshold').value = '0.54';
      $('valThreshold').textContent = '0.54';
      $('slVeil').value = '0';
      $('slBlur').value = '24';
      $('slGrain').value = '0.036';
      $('slRadius').value = '16';
      selectWallpaper(state.currentIdx, false);
    });

    // Bar & Sheets
    $('btnSysPulse').addEventListener('click', () => toggleSheet('system'));
    $('btnToggleSystem').addEventListener('click', () => toggleSheet('system'));
    $('btnClock').addEventListener('click', () => toggleSheet('calendar'));
    $('btnMedia').addEventListener('click', () => toggleSheet('media'));
    $('btnCC').addEventListener('click', () => toggleSheet('cc'));
    $('btnNotif').addEventListener('click', () => toggleSheet('notif'));
    $('btnIme').addEventListener('click', () => {
      const tag = $('imeTag');
      const isVi = tag.classList.toggle('vi');
      tag.textContent = isVi ? 'VI' : 'EN';
    });
    $('btnPower').addEventListener('click', () => {
      toggleSheet(null);
      $('powerOverlay').classList.toggle('open');
    });
    $('powerOverlay').addEventListener('click', () => $('powerOverlay').classList.remove('open'));

    // Music toggle on Living Centrepiece
    $('btnToggleMusic').addEventListener('click', (e) => {
      state.playing = !state.playing;
      e.currentTarget.classList.toggle('active', state.playing);
      $('centerMediaWrap').classList.toggle('playing', state.playing);
      if (!state.playing && state.openSheet === 'media') toggleSheet(null);
    });

    // Control Centre interactive tiles & sliders (with Karesansui water-ink ripple in Zen mode)
    function spawnRipple(el, event) {
      if (state.botanicalMode !== 'zen') return;
      const rect = el.getBoundingClientRect();
      const size = Math.max(rect.width, rect.height);
      const rip = document.createElement('span');
      rip.className = 'zen-ripple';
      rip.style.width = `${size}px`;
      rip.style.height = `${size}px`;
      rip.style.left = `${event.clientX - rect.left}px`;
      rip.style.top = `${event.clientY - rect.top}px`;
      el.appendChild(rip);
      setTimeout(() => rip.remove(), 700);
    }

    $('tileWifi').addEventListener('click', (e) => {
      spawnRipple(e.currentTarget, e);
      e.currentTarget.classList.toggle('on');
    });
    $('tileBt').addEventListener('click', (e) => {
      spawnRipple(e.currentTarget, e);
      const on = e.currentTarget.classList.toggle('on');
      e.currentTarget.querySelector('small').textContent = on ? 'WH-1000XM5' : 'Off';
    });

    // Click either desktop window to feel Zen Focus Veil (soft stillness on unfocused window)
    ['winLeft', 'winRight'].forEach((id) => {
      $(id).addEventListener('click', () => {
        $('winLeft').classList.toggle('focused', id === 'winLeft');
        $('winRight').classList.toggle('focused', id === 'winRight');
      });
    });

    // Karesansui ripple on Launcher tiles & System ring buttons
    $('launcherBody').addEventListener('click', (e) => {
      const tile = e.target.closest('.app-tile');
      if (tile) {
        $('launcherBody').querySelectorAll('.app-tile').forEach((t) => t.classList.toggle('selected', t === tile));
        spawnRipple(tile, e);
      }
    });
    document.querySelectorAll('.cc-slider-track').forEach((track) => {
      track.addEventListener('click', (e) => {
        const rect = track.getBoundingClientRect();
        const pct = Math.max(5, Math.min(100, Math.round(((e.clientX - rect.left) / rect.width) * 100)));
        track.querySelector('.cc-slider-fill').style.width = `${pct}%`;
        track.querySelector('.val').textContent = `${pct}%`;
      });
    });

    // Stage overlays: Launcher, Polkit, OSD, Toast, Fixed-Dark
    $('btnToggleLauncher').addEventListener('click', (e) => {
      const open = !$('launcherOverlay').classList.contains('open');
      closeAllOverlays();
      if (open) {
        $('launcherOverlay').classList.add('open');
        e.currentTarget.classList.add('active');
        $('launcherInput').focus();
      }
    });
    $('launcherOverlay').addEventListener('click', (e) => {
      if (e.target === $('launcherOverlay')) closeAllOverlays();
    });
    document.querySelectorAll('[data-lmode]').forEach((btn) => {
      btn.addEventListener('click', () => renderLauncherBody(btn.dataset.lmode, $('launcherInput').value));
    });
    $('launcherInput').addEventListener('input', (e) => {
      const v = e.target.value;
      if (v.startsWith('/') && state.launcherMode === 'apps') renderLauncherBody('files', v.slice(1));
      else renderLauncherBody(state.launcherMode, v.replace(/^\//, ''));
    });

    $('btnTogglePolkit').addEventListener('click', (e) => {
      const open = !$('polkitOverlay').classList.contains('open');
      closeAllOverlays();
      if (open) {
        $('polkitOverlay').classList.add('open');
        e.currentTarget.classList.add('active');
      }
    });
    $('btnClosePolkit').addEventListener('click', closeAllOverlays);
    $('btnOkPolkit').addEventListener('click', closeAllOverlays);
    $('polkitOverlay').addEventListener('click', (e) => {
      if (e.target === $('polkitOverlay')) closeAllOverlays();
    });

    $('btnToggleOsd').addEventListener('click', (e) => {
      const on = $('osdPill').classList.toggle('open');
      e.currentTarget.classList.toggle('active', on);
    });
    $('btnToggleToast').addEventListener('click', (e) => {
      const on = $('toastCard').classList.toggle('open');
      e.currentTarget.classList.toggle('active', on);
    });
    $('btnToggleFixedDark').addEventListener('click', (e) => {
      state.fixedDarkPreview = !state.fixedDarkPreview;
      e.currentTarget.classList.toggle('active', state.fixedDarkPreview);
      const w = $('winRight');
      w.classList.toggle('fixed-dark-preview', state.fixedDarkPreview);
      w.classList.toggle('washi-doc', !state.fixedDarkPreview);
      $('winRightTitle').textContent = state.fixedDarkPreview
        ? 'discord / spotify · Fixed-dark consumer'
        : 'zen · Washi Reading Surface';
      $('winRightTag').textContent = state.fixedDarkPreview ? 'Dark tint + Seed accent' : 'Washi · Soft Shadow';
    });

    // Lock screen clock style toggle & Gallery filter
    $('btnLockHoriz').addEventListener('click', () => {
      $('lockClock').classList.remove('stacked');
      $('lockClock').innerHTML = '12 : 45';
      $('btnLockHoriz').classList.add('active');
      $('btnLockStack').classList.remove('active');
    });
    $('btnLockStack').addEventListener('click', () => {
      $('lockClock').classList.add('stacked');
      $('lockClock').innerHTML = '<span>12</span><span>45</span>';
      $('btnLockStack').classList.add('active');
      $('btnLockHoriz').classList.remove('active');
    });
    $('btnGalleryFilter').addEventListener('click', (e) => {
      const wrap = $('galleryFilterWrap');
      const on = wrap.classList.toggle('active');
      e.currentTarget.classList.toggle('active', on);
      if (on) $('galleryFilterInput').focus();
    });
    $('galleryFilterInput').addEventListener('input', (e) => renderWallpaperStrips(e.target.value));

    // Motion playground
    $('btnFireSprings').addEventListener('click', fireSpringComparison);

    // File upload + page-wide Drag & Drop
    $('wpFileInput').addEventListener('change', (e) => loadUserFiles(e.target.files));
    let dragCounter = 0;
    window.addEventListener('dragenter', (e) => { e.preventDefault(); dragCounter++; document.body.classList.add('drag-over'); });
    window.addEventListener('dragover', (e) => e.preventDefault());
    window.addEventListener('dragleave', () => { dragCounter = Math.max(0, dragCounter - 1); if (!dragCounter) document.body.classList.remove('drag-over'); });
    window.addEventListener('drop', (e) => {
      e.preventDefault();
      dragCounter = 0;
      document.body.classList.remove('drag-over');
      if (e.dataTransfer && e.dataTransfer.files) loadUserFiles(e.dataTransfer.files);
    });

    // Click empty desktop windows area closes sheets
    $('desktopStage').addEventListener('click', (e) => {
      if (e.target.closest('.shoji-bar') || e.target.closest('.sheet-layer') || e.target.closest('.overlay-scrim')) return;
      if (state.openSheet) toggleSheet(null);
    });
    window.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') closeAllOverlays();
    });
  }

  // -- Boot ---------------------------------------------------------------------------------

  initWorkspaces();
  initSystemPulse();
  renderCalendar();
  renderLauncherBody('apps');
  bindEvents();
  selectWallpaper(0, true);
})();
