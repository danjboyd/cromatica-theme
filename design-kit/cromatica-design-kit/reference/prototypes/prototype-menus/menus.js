// Menu stress test engine. Both concepts share one panel implementation (rows, cascades, edge flipping,
// scrolling, keyboard), so the only difference between them is how top-level menus are reached.
{
const esc = K.esc;
const CHEV = '<svg aria-hidden="true" viewBox="0 0 16 16" width="12" height="12" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M6 3.5l4.5 4.5-4.5 4.5"/></svg>';
const MAXH = 372;

// ---------- one menu panel; cascades open to the side and flip at the screen edge ----------
function Panel(screen, items, o) {
  const el = document.createElement('div'); el.className = 'mp' + (o.host ? ' embedded' : ' cascade');
  const ul = document.createElement('ul'); ul.setAttribute('role', 'menu'); ul.tabIndex = -1; ul.className = 'ml'; ul.style.maxHeight = (o.maxH || MAXH) + 'px';
  el.appendChild(ul); (o.host || screen).appendChild(el);
  let act = o.act ?? -1, child = null, hoverT;
  const base = () => typeof o.path === 'function' ? o.path() : (o.path || []);
  const rows = () => items.map((it, i) => it.sep ? `<li class="sep${it.foot ? ' foot' : ''}" role="separator"></li>` :
    `<li role="${it.checked !== undefined ? 'menuitemcheckbox' : 'menuitem'}" data-i="${i}" class="${i === act ? 'act' : ''}${it.sub ? ' hs' : ''}${it.cmd ? ' cmd' : ''}" ${it.sub ? 'aria-haspopup="menu"' : ''} ${it.checked !== undefined ? `aria-checked="${!!it.checked}"` : ''}>
      <span class="ck">${it.checked ? K.svg('check', 13, 1.7) : ''}</span><span class="lb">${esc(it.label)}</span><span class="kb">${it.sub ? CHEV : it.key ? esc(it.key) : ''}</span></li>`).join('');
  const paint = () => { ul.innerHTML = rows(); const a = ul.querySelector('.act'); if (a) { const top = a.offsetTop, bot = top + a.offsetHeight; if (top < ul.scrollTop) ul.scrollTop = top - 4; else if (bot > ul.scrollTop + ul.clientHeight) ul.scrollTop = bot - ul.clientHeight + 4; } };
  paint();
  const closeChild = () => { if (child) { child.destroy(); child = null; } };
  function openChild(i, focus) {
    closeChild(); const it = items[i]; if (!it?.sub) return;
    const sr = screen.getBoundingClientRect(), z = sr.width / screen.offsetWidth || 1;
    const li = ul.querySelector(`[data-i="${i}"]`), lr = li.getBoundingClientRect(), er = el.getBoundingClientRect();
    child = Panel(screen, it.sub, { level: (o.level || 0) + 1, path: [...base(), it.label], onPick: o.onPick, onLeft: () => { closeChild(); ul.focus({ preventScroll: true }); }, parentRect: er });
    const cw = child.el.offsetWidth, ch = child.el.offsetHeight, W = screen.offsetWidth, H = screen.offsetHeight;
    let x = (er.right - sr.left) / z - 3, y = (lr.top - sr.top) / z - 5, flipped = false;
    if (x + cw > W - 2) { x = (er.left - sr.left) / z - cw + 3; flipped = true; }
    if (x < 2) x = 2; if (y + ch > H - 2) y = Math.max(2, H - ch - 2);
    child.el.style.left = x + 'px'; child.el.style.top = y + 'px'; child.el.classList.toggle('flip', flipped);
    if (focus) child.setAct(child.first(), true);
  }
  const first = () => items.findIndex(it => !it.sep && !it.disabled);
  function setAct(i, focus, openSub) { act = i; paint(); if (focus) ul.focus({ preventScroll: true }); if (openSub && items[i]?.sub) openChild(i, false); else if (!items[i]?.sub) closeChild(); }
  const move = d => { if (!items.length) return; let i = act; for (let n = 0; n < items.length; n++) { i = (i + d + items.length) % items.length; if (!items[i].sep) break; } setAct(i, false); closeChild(); };
  function pick(i) { const it = items[i]; if (!it || it.sep) return; if (it.sub) { openChild(i, true); return; } o.onPick?.([...base(), it.label], it); }
  ul.addEventListener('pointermove', e => {
    const li = e.target.closest('li[data-i]'); if (!li) return; const i = +li.dataset.i; if (i === act) return;
    act = i; paint(); clearTimeout(hoverT);
    if (items[i].sub) hoverT = setTimeout(() => openChild(i, false), 140); else hoverT = setTimeout(closeChild, 140);
  });
  ul.addEventListener('click', e => { const li = e.target.closest('li[data-i]'); if (li) pick(+li.dataset.i); });
  ul.addEventListener('keydown', e => {
    if (e.key === 'ArrowDown') { e.preventDefault(); move(1); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); move(-1); }
    else if (e.key === 'Home') { e.preventDefault(); setAct(first(), false); }
    else if (e.key === 'End') { e.preventDefault(); let i = items.length - 1; while (i > 0 && items[i].sep) i--; setAct(i, false); }
    else if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); pick(act); }
    else if (e.key === 'ArrowRight') { e.preventDefault(); if (items[act]?.sub) openChild(act, true); else o.onRight?.(); }
    else if (e.key === 'ArrowLeft') { e.preventDefault(); o.onLeft?.(); }
    else if (e.key === 'Escape') { e.preventDefault(); (o.level ? o.onLeft : o.onEscape)?.(); }
  });
  return {
    el, ul, setAct, first, openChild, focus: () => ul.focus({ preventScroll: true }), get act() { return act; },
    setItems(next, a) { closeChild(); items = next; act = a ?? -1; paint(); ul.scrollTop = 0; },
    destroy() { closeChild(); clearTimeout(hoverT); el.remove(); },
  };
}

// ---------- shared window slice ----------
function windowSlice(screen, sc, x, win) {
  const w = document.createElement('div'); w.className = 'wslice'; w.style.left = x + 'px'; w.style.width = sc.win + 'px';
  const idW = 150, pet = tokens('petrol'), plane = `M0 0H${idW + 34}C${idW + 34} 22 ${idW - 34} 38 ${idW - 34} 60H0Z`;
  w.innerHTML = `<div class="whd"><svg width="${idW + 34}" height="60" aria-hidden="true"><defs><linearGradient id="g${screen.id}" x1="0" y1="0" x2=".35" y2="1"><stop offset="0" stop-color="${hexOf(pet.lip)}"/><stop offset=".55" stop-color="${hexOf(pet.face)}"/><stop offset="1" stop-color="${hexOf(mix(pet.face, pet.shade, .35))}"/></linearGradient></defs><path d="${plane}" fill="url(#g${screen.id})" style="filter:brightness(.86)"/></svg>
    <span class="wt"><b>${esc(sc.app)}<span class="up">${K.svg('chevdown', 13, 2)}</span></b></span><span class="tri"></span></div>
    <div class="wbody">${Array.from({ length: 12 }, (_, i) => `<div class="ln" style="width:${55 + (i * 37) % 40}%"></div>`).join('')}</div>`;
  screen.appendChild(w);
  w.querySelector('.tri').append(K.group({ win, role: 'actions', H: 30, widths: [42, 42, 50], regions: [{ icon: 'wmin', title: 'Minimise' }, { icon: 'wmax', title: 'Maximise' }, { icon: 'wclose', title: 'Close', fam: 'cinnabar' }], onActivate: () => { } }));
  return w;
}
const tabWidths = (labels, H, pad, px) => { const lean = Math.min(P.seamA * H, 18); return labels.map((l, i) => Math.ceil(K.textW(l, px, 400)) + 2 * pad + (i > 0 ? lean * .9 : 0) + (i < labels.length - 1 ? lean * .3 : 0)); };

// ---------- concept A: horizontal strip with a More tab ----------
function buildStrip(screen, sc, x, out, metrics) {
  const win = { renders: [], inactive: false }; windowSlice(screen, sc, x, win);
  const H = 30, pad = 13, px = 13.5, n = sc.menus.length, maxW = Math.min(480, sc.win - 24);
  const all = tabWidths(sc.menus.map(m => m.label), H, pad, px), sum = all.reduce((a, b) => a + b, 0);
  let vis = n;
  if (sum > maxW) { vis = 0; while (vis < n) { const wv = tabWidths([...sc.menus.slice(0, vis + 1).map(m => m.label), sc.more + ' ›'], H, pad, px).reduce((a, b) => a + b, 0); if (wv > maxW) break; vis++; } }
  const labels = [...sc.menus.slice(0, vis).map(m => m.label), ...(vis < n ? [sc.more + ' ›'] : [])], widths = tabWidths(labels, H, pad, px);
  const box = document.createElement('div'); box.className = 'mA'; box.style.left = x + 'px'; screen.appendChild(box);
  const foot = [{ sep: 1, foot: 1 }, ...sc.cmds.map(c => ({ ...c, cmd: 1 }))];
  const itemsFor = i => i < vis ? [...sc.menus[i].items, ...foot] : [...sc.menus.slice(vis).map(m => ({ label: m.label, sub: m.items })), ...foot];
  let cur = 0, panel;
  const tabs = K.group({ win, role: 'tabs', name: sc.app + ' menus', H, pad, fontPx: px, selFam: 'petrol', sel: 0, widths, regions: labels.map(l => ({ label: l })), onSelect: i => show(i < vis ? i : vis, true) });
  tabs.classList.add('mtabs'); box.appendChild(tabs);
  const pick = (path) => out.textContent = `Chose ${path.join(' › ')}.`;
  panel = Panel(screen, itemsFor(0), { host: box, path: () => cur < vis ? [sc.menus[cur].label] : [], onPick: pick, onLeft: () => show((cur - 1 + n) % n, true, true), onRight: () => show((cur + 1) % n, true, true), onEscape: () => out.textContent = 'Menu closed (Escape).' });
  function show(i, focus, kb) {
    cur = i; const onMore = i >= vis; tabs.select(onMore ? vis : i);
    panel.setItems(itemsFor(onMore ? vis : i), onMore ? i - vis : (kb ? panel.first() : -1));
    if (onMore && kb) panel.openChild(i - vis, false);
    if (focus) panel.focus();
  }
  // Left and Right (onLeft/onRight above) walk every menu in order, including the ones under More
  win.renders.forEach(r => r());
  requestAnimationFrame(() => {
    metrics.textContent = `Menu ${Math.round(box.offsetWidth)} × ${Math.round(box.offsetHeight)} pt. ${vis === n ? `All ${n} menus on the strip.` : `${vis} of ${n} menus on the strip, ${n - vis} under ${sc.more}.`}`;
  });
  return { win, focus: () => panel.focus() };
}

// ---------- concept B: two columns, top-level menus stacked on the left ----------
function buildRail(screen, sc, x, out, metrics) {
  const win = { renders: [], inactive: false }; windowSlice(screen, sc, x, win);
  const box = document.createElement('div'); box.className = 'mB'; box.style.left = x + 'px'; screen.appendChild(box);
  const rail = document.createElement('ul'); rail.className = 'rail'; rail.setAttribute('role', 'menu'); rail.tabIndex = -1; rail.style.maxHeight = MAXH + 'px';
  const entries = [...sc.menus.map((m, i) => ({ m: i, label: m.label })), { sep: 1 }, ...sc.cmds.map(c => ({ cmd: c, label: c.label }))];
  box.appendChild(rail);
  const listHost = document.createElement('div'); listHost.className = 'list'; box.appendChild(listHost);
  let sel = 0, ract = 0;
  const pick = (path) => out.textContent = `Chose ${path.join(' › ')}.`;
  const panel = Panel(screen, sc.menus[0].items, { host: listHost, path: () => [sc.menus[sel].label], onPick: pick, onLeft: () => { rail.focus({ preventScroll: true }); }, onEscape: () => out.textContent = 'Menu closed (Escape).' });
  const paintRail = () => {
    rail.innerHTML = entries.map((e, i) => e.sep ? '<li class="sep" role="separator"></li>' :
      `<li role="menuitem" data-i="${i}" class="${e.cmd ? 'cmd' : ''}${e.m === sel ? ' sel pf-petrol' : ''}${i === ract ? ' act' : ''}" ${e.cmd ? '' : 'aria-haspopup="menu"'} ${e.m === sel ? 'aria-expanded="true"' : ''}><span class="lb">${esc(e.label)}</span><span class="kb">${e.cmd ? esc(e.cmd.key || '') : CHEV}</span></li>`).join('');
    const a = rail.querySelector('.act'); if (a) { if (a.offsetTop < rail.scrollTop) rail.scrollTop = a.offsetTop - 4; else if (a.offsetTop + a.offsetHeight > rail.scrollTop + rail.clientHeight) rail.scrollTop = a.offsetTop + a.offsetHeight - rail.clientHeight + 4; }
  };
  function choose(i) { ract = i; const e = entries[i]; if (e.m !== undefined && e.m !== sel) { sel = e.m; panel.setItems(sc.menus[sel].items, -1); } paintRail(); }
  paintRail();
  rail.addEventListener('pointermove', e => { const li = e.target.closest('li[data-i]'); if (li && +li.dataset.i !== ract) choose(+li.dataset.i); });
  rail.addEventListener('click', e => { const li = e.target.closest('li[data-i]'); if (!li) return; const en = entries[+li.dataset.i]; if (en.cmd) pick([en.label]); else { choose(+li.dataset.i); panel.setAct(panel.first(), true); } });
  rail.addEventListener('keydown', e => {
    const step = d => { let i = ract; for (let n = 0; n < entries.length; n++) { i = (i + d + entries.length) % entries.length; if (!entries[i].sep) break; } choose(i); };
    if (e.key === 'ArrowDown') { e.preventDefault(); step(1); } else if (e.key === 'ArrowUp') { e.preventDefault(); step(-1); }
    else if (e.key === 'ArrowRight' || e.key === 'Enter' || e.key === ' ') { e.preventDefault(); const en = entries[ract]; if (en.cmd) { if (e.key !== 'ArrowRight') pick([en.label]); } else panel.setAct(panel.first(), true); }
    else if (e.key === 'Escape') { e.preventDefault(); out.textContent = 'Menu closed (Escape).'; }
  });
  win.renders.forEach(r => r());
  requestAnimationFrame(() => {
    const scrolls = rail.scrollHeight > rail.clientHeight + 1;
    metrics.textContent = `Menu ${Math.round(box.offsetWidth)} × ${Math.round(box.offsetHeight)} pt. ${scrolls ? `The left column scrolls: ${sc.menus.length} menus and ${sc.cmds.length} commands don't fit ${MAXH}pt.` : `All ${sc.menus.length} menus and ${sc.cmds.length} commands visible on the left.`}`;
  });
  return { win, focus: () => rail.focus(), get sel() { return sel; } };
}

window.MENUS = { buildStrip, buildRail };
}
