// Cromatica window kit: frames with the integrated menubar (option A), popup menus, sculpted controls
// drawn by render.js, flat fields, and a desktop that scales to fit. Uses approved baseline 1 (render.js DEFAULTS).
{
const K = window.K = {};
{ const r = document.documentElement.style;
  for (const f of Object.keys(FAM)) { const t = tokens(f), face = hexOf(t.face), top = hexOf(mix(t.face, t.lip, .6)), bot = hexOf(mix(t.face, t.shade, .3));
    r.setProperty(`--${f}`, face); r.setProperty(`--${f}-lip`, hexOf(t.lip)); r.setProperty(`--${f}-plane`, `linear-gradient(180deg, ${top} 0%, ${face} 55%, ${bot} 100%)`);
    r.setProperty(`--${f}-muted`, hexOf(mix(t.face, lin('#DDD9CF'), .55))); } }
const mctx = document.createElement('canvas').getContext('2d');
// app colours: a category default per type of app, overridable per category or per app
K.APPCOL = { categories: { files: 'petrol', data: 'olive', documents: 'aubergine', web: 'saffron' }, overrides: {} };
K.appFam = win => K.APPCOL.overrides[win.app] || K.APPCOL.categories[win.category] || 'petrol';
K.recolour = () => K.wins.forEach(w => w.applyColour());
K.textW = (s, px = 13, w = 400) => { mctx.font = fontStr(px, w); return mctx.measureText(s).width; };
K.esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// ---------- icons: 16×16 stroke paths, used both as inline SVG and on canvas ----------
const ICONS = {
  back: 'M10 3 5 8l5 5', fwd: 'M6 3l5 5-5 5', up: 'M3 10l5-5 5 5', chevdown: 'M4 6l4 4 4-4',
  home: 'M2.5 7.5 8 2.5l5.5 5M4 6.3v7.2h8V6.3',
  folder: 'M2 4h4.2l1.6 1.6H14V13H2z',
  doc: 'M4 1.8h5.4L12.5 5v9.2H4zM9.4 1.8V5h3.1',
  image: 'M2.5 3h11v10h-11zM2.5 11l3.5-3.5 3 3 2-2 2.5 2.5M10.5 5.2a1 1 0 1 0 .01 0',
  download: 'M8 2.5v8M4.5 7 8 10.5 11.5 7M3 13.5h10',
  trash: 'M3 4.5h10M6.5 4.5V3h3v1.5M4.5 4.5l.7 9h5.6l.7-9',
  clock: 'M8 2.5a5.5 5.5 0 1 0 .01 0M8 5v3.2l2.2 1.3',
  star: 'M8 2.2l1.75 3.6 3.95.55-2.85 2.8.7 3.9L8 11.2l-3.55 1.85.7-3.9L2.3 6.35l3.95-.55z',
  network: 'M2.5 3h11v4h-11zM2.5 9h11v4h-11zM5 5h.01M5 11h.01',
  grid: 'M3 3h4v4H3zM9 3h4v4H9zM3 9h4v4H3zM9 9h4v4H9z',
  list: 'M5.5 4h8M5.5 8h8M5.5 12h8M2.5 4h.01M2.5 8h.01M2.5 12h.01',
  search: 'M7 2.5a4.5 4.5 0 1 0 .01 0M10.3 10.3 13.5 13.5',
  plus: 'M8 3v10M3 8h10', check: 'M3.5 8.5l3 3 6-7',
  wmin: 'M4 10.5h8', wmax: 'M3.5 7.8C3.5 5.2 5.2 3.5 7.8 3.5H12.5V8.2C12.5 10.8 10.8 12.5 8.2 12.5H3.5Z', wclose: 'M4.5 4.5l7 7M11.5 4.5l-7 7',
  bookmark: 'M4.5 2.5h7v11L8 10.8l-3.5 2.7z', disk: 'M2.5 4.5h11v7h-11zM11 8h.01',
  layers: 'M8 2.5l6 3-6 3-6-3zM2 8.5l6 3 6-3M2 11.2l6 3 6-3', archive: 'M2.5 3h11v3h-11zM3.5 6v7.5h9V6M6.5 8.5h3',
  share: 'M5 8a2 2 0 1 0 .01 0M11 3.5a2 2 0 1 0 .01 0M11 12.5a2 2 0 1 0 .01 0M6.8 7l2.5-1.6M6.8 9l2.5 1.6',
};
K.svg = (name, size = 16, sw = 1.5) => `<svg aria-hidden="true" viewBox="0 0 16 16" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"><path d="${ICONS[name]}"/></svg>`;
const P2D = {};
K.iconFn = (name, w = 1.6) => (c, x, y, col) => {
  c.save(); c.translate(x - 8, y - 8); c.strokeStyle = col; c.lineWidth = w; c.lineCap = 'round'; c.lineJoin = 'round';
  c.shadowColor = 'transparent'; c.stroke(P2D[name] || (P2D[name] = new Path2D(ICONS[name]))); c.restore();
};

// ---------- keyed canvas drawing ----------
function draw(cv, key, W, H, m, fn) {
  const k2 = key + '|' + devicePixelRatio + '|' + (K.scale || 1);
  if (cv._k === k2) return; cv._k = k2; paint(cv, W, H, m, 1, fn);
}

// ---------- windows ----------
K.wins = [];
K.makeWindow = ({ id, title, w, h, menus, idW = 184, app = id, category = 'files' }) => {
  const el = document.createElement('section'); el.className = 'win'; el.id = id;
  el.style.width = w + 'px'; el.style.height = h + 'px'; el.setAttribute('aria-label', title + ' window');
  const HH = 60, pet = tokens('petrol'), plane = `M0 0H${idW + 34}C${idW + 34} 22 ${idW - 34} 38 ${idW - 34} ${HH}H0Z`;
  // window controls: an ivory plane at the opposite corner whose curve mirrors the identity plane
  const CW = 148; // junction triad: minimise | maximise | close, one silhouette with seams
  el.innerHTML = `<div class="frame"><div class="hdr">
    <button type="button" class="idb" aria-haspopup="menu" aria-expanded="false" aria-label="${K.esc(title)} menu" data-menuowner="${id}" style="width:${idW + 34}px;clip-path:path('${plane}')">
      <svg class="ident" width="${idW + 34}" height="${HH}" aria-hidden="true"><defs><linearGradient id="${id}-g" x1="0" y1="0" x2=".35" y2="1"><stop offset="0"/><stop offset=".55"/><stop offset="1"/></linearGradient></defs>
      <path class="pl0" d="${plane}" fill="url(#${id}-g)"/><path d="M${idW + 34} 0C${idW + 34} 22 ${idW - 34} 38 ${idW - 34} ${HH}" stroke="rgba(255,246,226,.35)" stroke-width="1.2" fill="none"/>
      <path class="fr" d="${plane}" fill="none" stroke="#FFFDF6" stroke-width="4"/></svg>
      <span class="idt" style="width:${idW - 30}px"><b>${K.esc(title)}<span class="chev">${K.svg('chevdown', 14, 2)}</span></b><small></small></span>
    </button>
    <div class="htools" style="left:${idW + 46}px;right:${CW + 24}px"></div>
    <div class="wctl"></div>
  </div><div class="body"></div></div>`;
  const win = { el, id, title, w, h, renders: [], inactive: false, body: el.querySelector('.body'), idW, tools: el.querySelector('.htools'), app, category };
  win.applyColour = () => {
    const f = K.appFam(win), t = tokens(f), st = el.querySelectorAll(`#${id}-g stop`);
    [hexOf(t.lip), hexOf(t.face), hexOf(mix(t.face, t.shade, .35))].forEach((c, i) => st[i].setAttribute('stop-color', c));
    el.style.setProperty('--app-plane', `var(--${f}-plane)`); el.style.setProperty('--app-muted', `var(--${f}-muted)`); el.dataset.fam = f;
    win.renders.forEach(r => r());
  };
  win.setSubtitle = t => { el.querySelector('.idt small').textContent = t; };
  win.setActive = a => { win.inactive = !a; el.classList.toggle('inactive', !a); win.renders.forEach(r => r()); };
  const triad = K.group({ win, role: 'actions', H: 30, widths: [42, 42, 50], regions: [
    { icon: 'wmin', title: 'Minimise' }, { icon: 'wmax', title: 'Maximise' },
    { icon: 'wclose', title: 'Close', get fam() { return win.inactive ? 'ivory' : 'cinnabar'; } }], onActivate: () => {} });
  el.querySelector('.wctl').append(triad);
  // the identity plane is the app menu: top-level menus stack in a left column, items on the right
  const idb = el.querySelector('.idb'), n = menus.length; let cur = 0;
  const cmds = [{ label: 'Hide', key: 'Ctrl+H' }, { label: 'Quit', key: 'Ctrl+Q' }];
  function openApp(i, focusRail) {
    K.closePopup(false); cur = i;
    idb.classList.add('open'); idb.setAttribute('aria-expanded', 'true');
    K.popup({
      win, x: 0, y: HH, attach: true, owner: idb, items: menus[i].items(), focusRail,
      rail: { labels: menus.map(m => m.label), cmds, sel: i, onSelect: (j, fr) => openApp(j, fr), onCmd: () => K.closePopup(true) },
      onClose: restore => { idb.classList.remove('open'); idb.setAttribute('aria-expanded', 'false'); if (restore) idb.focus({ preventScroll: true }); },
    });
  }
  idb.addEventListener('click', () => idb.classList.contains('open') ? K.closePopup(true) : openApp(cur));
  idb.addEventListener('keydown', e => { if (e.key === 'ArrowDown') { e.preventDefault(); openApp(cur); } });
  el.addEventListener('keydown', e => { if (e.key === 'F10' && !e.target.closest('.sheet')) { e.preventDefault(); openApp(cur); } });
  K.wins.push(win); win.applyColour();
  return win;
};
K.rel = (win, node) => { // node rect in window coordinates (undoes the desktop scale)
  const a = node.getBoundingClientRect(), b = win.el.getBoundingClientRect(), s = K.scale || 1;
  return { x: (a.left - b.left) / s, y: (a.top - b.top) / s, w: a.width / s, h: a.height / s };
};

// ---------- popup menus (menubar, dropdowns, context menus) ----------
let OPEN = null;
K.closePopup = restore => { if (!OPEN) return; const o = OPEN; OPEN = null; o.el.remove(); o.onClose?.(restore); };
K.popup = ({ win, x, y, items, attach, onClose, onNav, owner, minW = 0, listbox, head, rail, focusRail }) => {
  K.closePopup(false);
  const box = document.createElement('div'); box.className = 'menu' + (attach ? ' att' : '') + (head ? ' appm' : '') + (rail ? ' colm' : '');
  if (head) box.appendChild(head);
  let rl = null;
  if (rail) {
    rl = document.createElement('ul'); rl.className = 'rail'; rl.setAttribute('role', 'menu'); rl.tabIndex = -1; box.appendChild(rl);
    const ent = [...rail.labels.map((l, i) => ({ i, label: l })), { sep: 1 }, ...rail.cmds.map(c => ({ cmd: c, label: c.label }))];
    let ract = rail.sel;
    const paintRail = () => { rl.innerHTML = ent.map((e, j) => e.sep ? '<li class="sep" role="separator"></li>' :
      `<li role="menuitem" data-j="${j}" class="${e.cmd ? 'cmd' : ''}${e.i === rail.sel ? ' sel pf-petrol' : ''}${j === ract ? ' act' : ''}" ${e.cmd ? '' : 'aria-haspopup="menu"'} ${e.i === rail.sel ? 'aria-expanded="true"' : ''}><span>${K.esc(e.label)}</span><span class="kb">${e.cmd ? K.esc(e.cmd.key || '') : '<svg aria-hidden="true" viewBox="0 0 16 16" width="12" height="12" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M6 3.5l4.5 4.5-4.5 4.5"/></svg>'}</span></li>`).join(''); };
    paintRail();
    rl.addEventListener('pointermove', e => { const li = e.target.closest('li[data-j]'); if (!li) return; const en = ent[+li.dataset.j]; if (en.i !== undefined && en.i !== rail.sel) rail.onSelect(en.i, false); else if (en.cmd && ract !== +li.dataset.j) { ract = +li.dataset.j; paintRail(); } });
    rl.addEventListener('click', e => { const li = e.target.closest('li[data-j]'); if (!li) return; const en = ent[+li.dataset.j]; if (en.cmd) rail.onCmd(en.cmd); else ul.focus({ preventScroll: true }); });
    rl.addEventListener('keydown', e => {
      const step = d => { let j = ract; for (let k = 0; k < ent.length; k++) { j = (j + d + ent.length) % ent.length; if (!ent[j].sep) break; } const en = ent[j]; if (en.i !== undefined) rail.onSelect(en.i, true); else { ract = j; paintRail(); } };
      if (e.key === 'ArrowDown') { e.preventDefault(); step(1); } else if (e.key === 'ArrowUp') { e.preventDefault(); step(-1); }
      else if (e.key === 'ArrowRight' || e.key === 'Enter' || e.key === ' ') { e.preventDefault(); const en = ent[ract]; if (en.cmd) { if (e.key !== 'ArrowRight') rail.onCmd(en.cmd); } else { act = items.findIndex(it => !it.sep && !it.disabled); paintRows(); ul.focus({ preventScroll: true }); } }
      else if (e.key === 'Escape' || e.key === 'Tab') { e.preventDefault(); K.closePopup(true); }
    });
    onNav = d => { if (d < 0) rl.focus({ preventScroll: true }); };
  }
  const ul = document.createElement('ul'); ul.className = 'ml'; ul.setAttribute('role', listbox ? 'listbox' : 'menu'); ul.tabIndex = -1; box.appendChild(ul);
  box.style.minWidth = minW + 'px';
  let act = listbox ? items.findIndex(it => it.checked) : -1; if (act < 0 && !rail) act = items.findIndex(it => !it.sep && !it.disabled);
  const rowsHtml = () => items.map((it, i) => it.sep ? '<li class="sep" role="separator"></li>' :
    `<li role="${listbox ? 'option' : it.checked !== undefined ? 'menuitemcheckbox' : 'menuitem'}" data-i="${i}" class="${i === act ? 'act' : ''}" aria-disabled="${!!it.disabled}" ${it.checked !== undefined ? `aria-${listbox ? 'selected' : 'checked'}="${!!it.checked}"` : ''}>
      <span class="ck">${it.checked ? K.svg('check', 14, 1.7) : ''}</span><span>${K.esc(it.label)}</span><span class="kb">${it.key ? K.esc(it.key) : ''}</span></li>`).join('');
  const paintRows = () => { ul.innerHTML = rowsHtml(); };
  paintRows();
  const move = d => { let i = act; for (let n = 0; n < items.length; n++) { i = (i + d + items.length) % items.length; if (!items[i].sep && !items[i].disabled) break; } act = i; paintRows(); };
  const pick = i => { const it = items[i]; if (!it || it.sep || it.disabled) return; K.closePopup(true); it.action?.(); };
  ul.addEventListener('pointermove', e => { const li = e.target.closest('li[data-i]'); if (li && +li.dataset.i !== act) { act = +li.dataset.i; paintRows(); } });
  ul.addEventListener('click', e => { const li = e.target.closest('li[data-i]'); if (li) pick(+li.dataset.i); });
  box.addEventListener('contextmenu', e => e.preventDefault());
  ul.addEventListener('keydown', e => {
    if (e.key === 'ArrowDown') { e.preventDefault(); move(1); } else if (e.key === 'ArrowUp') { e.preventDefault(); move(-1); }
    else if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); pick(act); }
    else if (e.key === 'Escape' || e.key === 'Tab') { e.preventDefault(); K.closePopup(true); }
    else if (onNav && (e.key === 'ArrowRight' || e.key === 'ArrowLeft')) { e.preventDefault(); onNav(e.key === 'ArrowRight' ? 1 : -1); }
  });
  win.el.appendChild(box); head?.render?.();
  const w = box.offsetWidth, h = box.offsetHeight;
  box.style.left = Math.max(attach ? 0 : 4, Math.min(x, win.w - w - 4)) + 'px';
  box.style.top = (y + h > win.h - 4 && !attach ? Math.max(4, y - h) : y) + 'px';
  (focusRail && rl ? rl : ul).focus({ preventScroll: true });
  OPEN = { el: box, onClose, owner };
  return ul;
};
document.addEventListener('pointerdown', e => {
  if (!OPEN) return; if (OPEN.el.contains(e.target)) return;
  const own = e.target.closest?.('[data-menuowner]'); if (own && own === OPEN.owner) return;
  K.closePopup(false);
}, true);

// ---------- sculpted push button ----------
K.button = ({ win, fam = 'ivory', label, icon, H = 34, W, onClick, title, compact, disabled, fontPx = 14 }) => {
  const b = document.createElement('button'); b.type = 'button'; b.className = 'cb';
  b.innerHTML = `<span class="sr">${K.esc(title || label)}</span>`; if (title) b.title = title;
  const cv = document.createElement('canvas'); b.appendChild(cv); b.disabled = !!disabled;
  const s = { hover: false, down: false, key: false, focus: false };
  const iconFn = icon ? K.iconFn(icon) : null;
  const width = () => W || (label ? Math.max(Math.round(H * 2.4), Math.ceil(K.textW(label, fontPx, P.weight)) + 2 * Math.max(16, H * .48) + (icon ? 22 : 0)) : Math.round(H * 1.25));
  const render = () => {
    const w = width(), m = 6, st = b.disabled ? 'disabled' : (s.down && s.hover) || s.key ? 'pressed' : s.hover && !win.inactive ? 'hover' : 'normal';
    b.style.width = w + 'px'; b.style.height = H + 'px'; cv.style.left = cv.style.top = -m + 'px';
    const foc = s.focus && !b.disabled && !win.inactive;
    draw(cv, [fam, label, icon, st, foc, w, H, win.inactive, compact].join(), w, H, m,
      (c, k) => drawButton(c, k, { W: w, H, fam, st, label, iconFn, model: 'C', focus: foc, fontPx, inactive: win.inactive, compact, iconLabel: !!(icon && label) }));
  };
  b.addEventListener('pointerenter', () => { s.hover = true; render(); });
  b.addEventListener('pointerleave', () => { s.hover = false; render(); });
  b.addEventListener('pointerdown', e => { if (e.button === 0) { s.down = true; render(); } });
  addEventListener('pointerup', () => { if (s.down) { s.down = false; render(); } });
  b.addEventListener('keydown', e => { if (e.key === ' ') { s.key = true; render(); } if (e.key === 'Enter') { s.key = true; render(); setTimeout(() => { s.key = false; render(); }, 110); } });
  b.addEventListener('keyup', e => { if (e.key === ' ') { s.key = false; render(); } });
  b.addEventListener('focus', () => { s.focus = b.matches(':focus-visible'); render(); });
  b.addEventListener('blur', () => { s.focus = false; s.key = false; render(); });
  b.addEventListener('click', () => onClick?.());
  b.render = render; b.setDisabled = d => { b.disabled = d; render(); };
  win.renders.push(render); return b;
};

// ---------- junction group: one silhouette, seams, hit regions that follow the seams ----------
// role: 'actions' | 'radio' | 'tabs' | 'path' | 'dropdown'
K.group = cfg => {
  const { win } = cfg, wrap = document.createElement('div'); wrap.className = 'grp';
  const cv = document.createElement('canvas'); wrap.appendChild(cv);
  const s = { hover: -1, down: -1, focus: -1, sel: cfg.sel ?? -1 };
  let btns = [], geo = null;
  const tabsLike = cfg.role === 'radio' || cfg.role === 'tabs';
  if (tabsLike) { wrap.setAttribute('role', cfg.role === 'radio' ? 'radiogroup' : 'tablist'); wrap.setAttribute('aria-label', cfg.name); }
  if (cfg.role === 'path') { wrap.setAttribute('role', 'navigation'); wrap.setAttribute('aria-label', cfg.name); }
  function buildButtons() {
    btns.forEach(b => b.remove()); btns = [];
    const count = cfg.role === 'dropdown' ? 1 : cfg.regions.length;
    for (let i = 0; i < count; i++) {
      const r = cfg.regions[i], b = document.createElement('button'); b.type = 'button'; b.className = 'hid';
      b.textContent = cfg.role === 'dropdown' ? `${cfg.name}: ${cfg.regions[0].label}` : (r.label || r.title || '');
      if (tabsLike) b.setAttribute('role', cfg.role === 'radio' ? 'radio' : 'tab');
      if (cfg.role === 'dropdown') { b.setAttribute('aria-haspopup', 'listbox'); b.dataset.menuowner = 'dd'; }
      if (cfg.role === 'path' && i === count - 1) b.setAttribute('aria-current', 'location');
      if (r?.disabled) b.disabled = true;
      wrap.appendChild(b); btns.push(b);
      b.addEventListener('focus', () => { s.focus = b.matches(':focus-visible') ? i : -1; render(); });
      b.addEventListener('blur', () => { s.focus = -1; render(); });
      b.addEventListener('click', () => activate(i));
      b.addEventListener('keydown', e => {
        if (tabsLike && /Arrow(Left|Right)|Home|End/.test(e.key)) {
          e.preventDefault(); const n = cfg.regions.length; const j = e.key === 'Home' ? 0 : e.key === 'End' ? n - 1 : (s.sel + (e.key === 'ArrowRight' ? 1 : -1) + n) % n;
          activate(j); btns[j].focus();
        }
        if (cfg.role === 'dropdown' && (e.key === 'ArrowDown' || e.key === 'ArrowUp')) { e.preventDefault(); activate(0); }
      });
    }
    if (cfg.role === 'dropdown') btns[0].dataset.menuowner = 'dd';
  }
  function layout() {
    const H = cfg.H, pad = cfg.pad || 16, lean = Math.min(P.seamA * H, 18);
    const widths = cfg.widths || cfg.regions.map((r, i) => {
      const tw = r.label ? Math.ceil(K.textW(r.label, cfg.fontPx || 14, r.weight || (r.fam === 'ivory' ? 400 : P.weight))) : 0;
      return (r.label ? tw + 2 * pad + (r.icon ? 22 : 0) : Math.round(H * 1.2)) + (i > 0 ? lean * .9 : 0) + (i < cfg.regions.length - 1 ? lean * .3 : 0);
    });
    const seams = []; let x = 0; widths.forEach((w, i) => { x += w; if (i < widths.length - 1) seams.push(x); });
    const W = cfg.W || x; geo = { W, H, seams, m: 6 };
    wrap.style.width = W + 'px'; wrap.style.height = H + 'px'; cv.style.left = cv.style.top = -geo.m + 'px';
    let x0 = 0; btns.forEach((b, i) => {
      const w = cfg.role === 'dropdown' ? W : widths[i]; b.style.left = x0 + 'px'; b.style.width = w + 'px'; x0 += w;
      if (tabsLike) { b.setAttribute('aria-' + (cfg.role === 'radio' ? 'checked' : 'selected'), i === s.sel); b.tabIndex = i === s.sel ? 0 : -1; }
    });
  }
  function regionState(i) {
    const r = cfg.regions[i]; if (r.disabled) return 'disabled'; if (win.inactive) return 'normal';
    const dd = cfg.role === 'dropdown', hov = dd ? s.hover >= 0 : s.hover === i, down = dd ? s.down >= 0 : s.down === i;
    return down && hov ? 'pressed' : hov ? 'hover' : 'normal';
  }
  function render() {
    layout();
    const regions = cfg.regions.map((r, i) => ({
      fam: tabsLike ? (i === s.sel ? cfg.selFam : 'ivory') : r.fam || 'ivory', st: regionState(i), label: r.label, weight: r.weight,
      iconFn: r.icon ? K.iconFn(r.icon) : null, icon: r.chev ? 'chevron' : null, align: r.align, open: cfg.isOpen?.(),
    }));
    const fi = win.inactive || s.focus < 0 ? -1 : cfg.role === 'dropdown' ? 0 : s.focus;
    draw(cv, JSON.stringify([regions, fi, geo.W, geo.H, win.inactive]), geo.W, geo.H, geo.m,
      (c, k) => drawGroup(c, k, { W: geo.W, H: geo.H, model: 'B', seams: geo.seams, regions, focusIdx: fi, fontPx: cfg.fontPx || 14, inactive: win.inactive }));
  }
  function activate(i) {
    if (cfg.regions[i]?.disabled) return;
    if (tabsLike) { s.sel = i; render(); cfg.onSelect?.(i); }
    else cfg.onActivate?.(i);
  }
  const at = e => { const r = wrap.getBoundingClientRect(), z = r.width / geo.W; return hitRegion(geo.seams, geo.W, geo.H, (e.clientX - r.left) / z, (e.clientY - r.top) / z); };
  wrap.addEventListener('pointermove', e => { const i = at(e); if (i !== s.hover) { s.hover = i; render(); } });
  wrap.addEventListener('pointerleave', () => { s.hover = -1; render(); });
  wrap.addEventListener('pointerdown', e => { if (e.button) return; s.down = at(e); render(); });
  addEventListener('pointerup', e => {
    if (s.down < 0) return; const i = s.down; s.down = -1;
    if (e.target.closest?.('.grp') === wrap && at(e) === i) { e.preventDefault(); const j = cfg.role === 'dropdown' ? 0 : i; if (!btns[j]?.disabled) { btns[j].focus({ preventScroll: true }); activate(j); } }
    render();
  });
  wrap.addEventListener('click', e => { if (e.target === wrap) e.preventDefault(); });
  wrap.set = (regions, sel) => { cfg.regions = regions; if (sel !== undefined) s.sel = sel; buildButtons(); render(); };
  wrap.select = i => { s.sel = i; render(); };
  wrap.btns = () => btns; wrap.render = render; wrap.cfg = cfg;
  buildButtons(); win.renders.push(render);
  return wrap;
};

// dropdown: ivory field + petrol opener plane, attached listbox
K.dropdown = ({ win, name, options, value, W = 180, H = 32, onChange, chevFam = 'petrol' }) => {
  let open = false, cur = value;
  const g = K.group({
    win, role: 'dropdown', name, H, W, isOpen: () => open,
    widths: [W - 38, 38], regions: [{ label: cur, align: 'left', fam: 'ivory' }, { chev: true, fam: chevFam }],
    onActivate: () => {
      if (open) { K.closePopup(true); return; }
      open = true; g.render(); const r = K.rel(win, g);
      K.popup({
        win, x: r.x, y: r.y + r.h, minW: r.w, attach: true, listbox: true, owner: g.btns()[0],
        items: options.map(o => ({ label: o, checked: o === cur, action: () => { cur = o; g.cfg.regions[0].label = o; g.btns()[0].textContent = `${name}: ${o}`; onChange?.(o); } })),
        onClose: restore => { open = false; g.render(); if (restore) g.btns()[0].focus({ preventScroll: true }); },
      });
    },
  });
  g.value = () => cur; g.setValue = v => { cur = v; g.cfg.regions[0].label = v; g.btns()[0].textContent = `${name}: ${v}`; g.render(); };
  return g;
};

// compact checkbox
K.checkbox = ({ win, label, checked, onChange, id }) => {
  const lab = document.createElement('label'); lab.className = 'chk';
  lab.innerHTML = `<input type="checkbox" ${id ? `id="${id}"` : ''} ${checked ? 'checked' : ''}><canvas></canvas><span>${K.esc(label)}</span>`;
  const inp = lab.querySelector('input'), cv = lab.querySelector('canvas'), s = { hover: false, down: false, focus: false };
  const render = () => {
    const S = 16, m = 5, fam = inp.checked ? 'petrol' : 'ivory', st = s.down ? 'pressed' : s.hover && !win.inactive ? 'hover' : 'normal';
    draw(cv, [fam, st, s.focus, win.inactive].join(), S, S, m, (c, k) => {
      drawButton(c, k, { W: S, H: S, fam, st, compact: true, model: 'C', focus: s.focus && !win.inactive, inactive: win.inactive });
      if (inp.checked) drawCheck(c, 3.8, 4.4, 8.4, win.inactive ? '#172C30' : '#FFFDF6');
    });
  };
  lab.addEventListener('pointerenter', () => { s.hover = true; render(); }); lab.addEventListener('pointerleave', () => { s.hover = false; s.down = false; render(); });
  lab.addEventListener('pointerdown', () => { s.down = true; render(); }); addEventListener('pointerup', () => { if (s.down) { s.down = false; render(); } });
  inp.addEventListener('change', () => { render(); onChange?.(inp.checked); });
  inp.addEventListener('focus', () => { s.focus = inp.matches(':focus-visible'); render(); }); inp.addEventListener('blur', () => { s.focus = false; render(); });
  win.renders.push(render); lab.input = inp; return lab;
};

// sheet: attached to the window below its header, dims the body
K.sheet = ({ win, title, body, actions, onCancel, extra }) => {
  const scrim = document.createElement('div'); scrim.className = 'scrim';
  const sh = document.createElement('div'); sh.className = 'sheet'; sh.setAttribute('role', 'alertdialog'); sh.setAttribute('aria-modal', 'true');
  sh.innerHTML = `<h3 id="${win.id}-sh">${K.esc(title)}</h3><p>${body}</p>${extra || ''}<div class="acts"></div>`;
  sh.setAttribute('aria-labelledby', win.id + '-sh');
  const close = () => { scrim.remove(); sh.remove(); win.renders = win.renders.filter(r => !r._sheet); prev?.focus?.({ preventScroll: true }); };
  const acts = sh.querySelector('.acts'); let defBtn = null;
  actions.forEach(a => {
    const b = K.button({ win, fam: a.fam || 'ivory', label: a.label, H: 30, onClick: () => { close(); a.action?.(); } });
    b.render._sheet = true; if (a.gap) b.style.marginLeft = 'auto'; acts.appendChild(b); if (a.default) defBtn = b;
  });
  const prev = document.activeElement;
  sh.addEventListener('keydown', e => {
    if (e.key === 'Escape') { e.preventDefault(); close(); onCancel?.(); }
    if (e.key === 'Enter' && e.target.tagName !== 'BUTTON') { e.preventDefault(); defBtn?.click(); }
    if (e.key === 'Tab') { const f = [...sh.querySelectorAll('button,input')]; const i = f.indexOf(document.activeElement); if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); } }
  });
  win.el.querySelector('.frame').append(scrim, sh);
  win.renders.filter(r => r._sheet).forEach(r => r());
  (defBtn || acts.querySelector('button')).focus({ preventScroll: true });
  return { close };
};

// ---------- desktop ----------
K.desktop = ({ host, stage, W, H }) => {
  K.stageW = W; K.stageH = H;
  const fit = () => {
    const s = Math.min(1, host.clientWidth / W); K.scale = s;
    stage.style.transform = `scale(${s})`; host.style.height = H * s + 'px';
    K.wins.forEach(w => w.renders.forEach(r => r()));
  };
  new ResizeObserver(fit).observe(host); fit();
  stage.addEventListener('pointerdown', e => { const w = e.target.closest('.win'); if (w) K.focusWin(w.id); }, true);
  stage.addEventListener('focusin', e => { const w = e.target.closest('.win'); if (w) K.focusWin(w.id); });
};
let zTop = 10;
K.focusWin = id => {
  for (const w of K.wins) {
    const a = w.id === id; if (a) w.el.style.zIndex = ++zTop;
    if (w.inactive === a) w.setActive(a);
  }
};
}
