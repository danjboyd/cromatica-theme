// Cromatica Files: a file manager with Nautilus's jobs, designed around Cromatica's planes and junctions.
// Location colour: every place has a family colour, shown in the sidebar mark, the path bar's place plane and folder tabs.
{
const NOW = new Date(2026, 11, 17, 16, 0);
let uid = 0;
const ext = n => { const m = /\.([a-z0-9]+)$/i.exec(n); return m ? m[1].toLowerCase() : ''; };
const KINDS = {
  md: ['Markdown', 'petrol'], txt: ['Plain text', 'petrol'], pdf: ['PDF document', 'cinnabar'], json: ['JSON', 'olive'], py: ['Python script', 'olive'],
  js: ['JavaScript', 'olive'], html: ['HTML page', 'olive'], png: ['PNG image', 'saffron'], jpg: ['JPEG image', 'saffron'], svg: ['SVG image', 'saffron'],
  webp: ['WebP image', 'saffron'], zip: ['ZIP archive', 'aubergine'], gz: ['Compressed archive', 'aubergine'], xlsx: ['Spreadsheet', 'olive'], ods: ['Spreadsheet', 'olive'],
  flac: ['FLAC audio', 'aubergine'], odt: ['Text document', 'petrol'],
};
const kindOf = n => n.type === 'folder' ? ['Folder', null] : KINDS[ext(n.name)] || ['Document', 'petrol'];
const day = d => new Date(2026, 11, d, 9 + (d * 7) % 9, (d * 13) % 60);
const F = (name, size, mod, x = {}) => ({ id: ++uid, name, type: 'file', size, mod, ...x });
const Dir = (name, mod, children = [], x = {}) => { const d = { id: ++uid, name, type: 'folder', mod, children, ...x }; children.forEach(c => c.parent = d); return d; };
function fromTree(arr, depth = 0) { // real Cromatica package
  return arr.map(([n, v], i) => Array.isArray(v) ? Dir(n, day(16 + (i % 2)), fromTree(v, depth + 1)) : F(n, v, day(n.startsWith('START') || n.includes('lab') ? 17 : 14 + (i % 4))));
}
const cromatica = Dir('Cromatica', day(17), fromTree(CROMATICA_TREE));
const projects = Dir('Projects', day(17), [cromatica,
  Dir('Garden plan', day(3), [F('Beds and paths.svg', 48210, day(3)), F('Seed order.ods', 12880, day(2))]),
  Dir('Website', day(9), [F('index.html', 8210, day(9)), F('style.css', 5120, day(9)), F('Logo sketch.png', 412300, day(8))]),
]);
const places = {
  home: { name: 'Home', icon: 'home', fam: 'petrol' }, documents: { name: 'Documents', icon: 'doc', fam: 'olive' },
  downloads: { name: 'Downloads', icon: 'download', fam: 'aubergine' }, pictures: { name: 'Pictures', icon: 'image', fam: 'saffron' },
  trash: { name: 'Trash', icon: 'trash', fam: 'cinnabar' },
};
const documents = Dir('Documents', day(15), [
  Dir('Letters', day(10), [F('Insurance renewal.odt', 31200, day(10)), F('Thank-you note.odt', 18400, day(6))]),
  Dir('Manuals', day(1), [F('Printer setup.pdf', 2405100, day(1)), F('Router guide.pdf', 3190400, day(1))]),
  F('Household budget.ods', 46120, day(15)), F('Reading list.txt', 2140, day(12)), F('Cromatica requirements printout.pdf', 1210400, day(16)),
], { place: 'documents' });
const downloads = Dir('Downloads', day(17), [
  F('Cromatica-context-reset.zip', 26396180, day(17), { starred: true }), F('SourceSans3-fonts.zip', 3102400, day(16)),
  F('gnustep-gui-0.31.1.tar.gz', 3584210, day(11)), F('Lato-fonts.zip', 2384000, day(16)), F('Invoice December.pdf', 88100, day(5)),
], { place: 'downloads' });
const pictures = Dir('Pictures', day(14), [
  Dir('Screenshots', day(14), [F('Theme lab, pass 1.png', 812300, day(17)), F('Theme lab, pass 2.png', 840120, day(17))]),
  F('Workbench.jpg', 3402100, day(9)), F('Garden in May.jpg', 4120400, day(2)), F('Harbour at dusk.jpg', 3890200, day(4)),
], { place: 'pictures' });
const home = Dir('Home', day(17), [
  Dir('Desktop', day(12), [F('Todo.txt', 820, day(12))]), documents, downloads,
  Dir('Music', day(1), [F('Field recording 01.flac', 24800300, day(1))]), pictures, projects,
], { place: 'home' });
const trash = Dir('Trash', day(17), [F('old-palette.json', 4210, day(13), { origin: cromatica }), F('Cromatica II board.png', 1520300, day(10), { origin: pictures })], { place: 'trash' });
// reference thumbnails come from the real images
const fill = n => { if (n.type === 'file' && THUMBS[n.name]) n.thumb = THUMBS[n.name]; n.children?.forEach(fill); };
fill(home);
cromatica.children.find(c => c.name === 'REQUIREMENTS.md').starred = true;
cromatica.children.find(c => c.name === 'START_HERE.md').starred = true;

// ---------- helpers ----------
const fmtSize = b => b < 1000 ? b + ' bytes' : b < 1e6 ? (b / 1e3).toFixed(1) + ' kB' : b < 1e9 ? (b / 1e6).toFixed(1) + ' MB' : (b / 1e9).toFixed(2) + ' GB';
const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const fmtDate = d => { const dd = Math.round((NOW - d) / 864e5 - .3); const t = d.toTimeString().slice(0, 5); return d.toDateString() === NOW.toDateString() ? t : dd <= 1 ? 'Yesterday' : `${MON[d.getMonth()]} ${d.getDate()}`; };
const pathOf = n => { const p = []; while (n) { p.unshift(n); n = n.parent; } return p; };
const placeOf = n => { for (const x of pathOf(n).reverse()) if (x.place) return x; return null; };
const famOf = n => n?.virtual ? null : places[placeOf(n)?.place]?.fam;
const countDeep = n => n.type === 'folder' ? n.children.reduce((a, c) => a + countDeep(c), 0) : 1;
const sizeDeep = n => n.type === 'folder' ? n.children.reduce((a, c) => a + sizeDeep(c), 0) : n.size;
const allFiles = n => n.type === 'folder' ? n.children.flatMap(allFiles) : [n];
const esc = K.esc;

// file icons, drawn as two planes (folder) or a page with a kind band
function bigIcon(n, fam) {
  if (n.thumb) return `<span class="thumb"><img src="${n.thumb}" alt=""></span>`;
  if (n.type === 'folder') {
    const F2 = { petrol: ['#195D6C', '#237F91'], olive: ['#3E6528', '#59893F'], aubergine: ['#623E5B', '#8A5F84'], saffron: ['#CD8502', '#E8A606'], cinnabar: ['#A42314', '#D3391E'] }[fam || 'petrol'];
    return `<svg class="fi" viewBox="0 0 56 48" width="56" height="48" aria-hidden="true"><defs><linearGradient id="fg${n.id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F6EAD0"/><stop offset="1" stop-color="#E3CFA4"/></linearGradient></defs>
      <path d="M5 8h15.5l4 4.5H51v28H5z" fill="${F2[0]}"/><path d="M5 8h15.5l4 4.5H51v3H5z" fill="${F2[1]}"/>
      <path d="M5 19.5C5 16.5 7 15 10.5 15H51v26.5c0 1.4-1 2.5-2.5 2.5H7.5C6 44 5 43 5 41.5z" fill="url(#fg${n.id})"/><path d="M5 19.5C5 16.5 7 15 10.5 15H51" stroke="rgba(255,252,242,.9)" fill="none"/></svg>`;
  }
  const [, kf] = kindOf(n), col = { petrol: '#195D6C', olive: '#3E6528', aubergine: '#623E5B', saffron: '#B87602', cinnabar: '#A42314' }[kf];
  return `<svg class="fi" viewBox="0 0 56 48" width="56" height="48" aria-hidden="true"><path d="M15 3h19l9 9v33H15z" fill="#FFFDF8" stroke="rgba(23,44,48,.28)"/><path d="M34 3v9h9" fill="#EFE8DA" stroke="rgba(23,44,48,.28)"/>
    <rect x="15" y="30" width="28" height="11" fill="${col}"/><text x="29" y="38.3" text-anchor="middle" font-size="7.5" font-weight="700" fill="#FFFDF6" font-family="Source Sans 3, sans-serif">${esc(ext(n.name) || 'file')}</text>
    <path d="M19 12h11M19 16h18M19 20h16M19 24h18" stroke="rgba(23,44,48,.22)" stroke-width="1.4"/></svg>`;
}
const smallIcon = (n, fam) => {
  if (n.type === 'folder') { const f = fam || 'petrol'; return `<svg class="si" viewBox="0 0 22 18" width="22" height="18" aria-hidden="true"><path d="M1 2h7l1.8 2H21v13H1z" style="fill:var(--${f})"/><path d="M1 7.5C1 6 2 5.3 3.4 5.3H21V16a1 1 0 0 1-1 1H2a1 1 0 0 1-1-1z" fill="#EAD7AA"/><path d="M1 7.5C1 6 2 5.3 3.4 5.3H21" stroke="#FFF8E6" fill="none" stroke-width=".8"/></svg>`; }
  const [, kf] = kindOf(n); return `<span class="kt pf-${kf}">${K.svg(kf === 'saffron' ? 'image' : kf === 'aubergine' ? 'archive' : kf === 'olive' ? 'list' : 'doc', 14, 1.6)}</span>`;
};
const FAMHEX = { petrol: '#195D6C', olive: '#3E6528', aubergine: '#623E5B', saffron: '#B87602', cinnabar: '#A42314', ivory: '#8A7D63' };

// ---------- state ----------
const S = { loc: cromatica, back: [], fwd: [], view: 'list', sort: { key: 'name', dir: 1 }, sel: new Set(), anchor: null, cursor: null, query: '', clip: null, undo: null, msg: '', renaming: null, bookmarks: [cromatica] };
const VIRTUAL = { recent: { virtual: 'recent', name: 'Recent', icon: 'clock' }, starred: { virtual: 'starred', name: 'Starred', icon: 'star' } };

function items() {
  let list;
  if (S.query) {
    const q = S.query.toLowerCase(), root = S.loc.virtual ? home : S.loc, out = [];
    const walk = n => n.children?.forEach(c => { if (c.name.toLowerCase().includes(q)) out.push(c); walk(c); });
    walk(root); list = out;
  } else if (S.loc.virtual === 'recent') list = allFiles(home).sort((a, b) => b.mod - a.mod).slice(0, 14);
  else if (S.loc.virtual === 'starred') { const out = []; const walk = n => n.children?.forEach(c => { if (c.starred) out.push(c); walk(c); }); walk(home); list = out; }
  else list = S.loc.children.slice();
  if (S.loc.virtual === 'recent' && !S.query) return list;
  const { key, dir } = S.sort;
  return list.sort((a, b) => (a.type === b.type ? 0 : a.type === 'folder' ? -1 : 1) ||
    dir * (key === 'size' ? (a.type === 'folder' ? countDeep(a) - countDeep(b) : a.size - b.size) : key === 'mod' ? a.mod - b.mod : key === 'kind' ? kindOf(a)[0].localeCompare(kindOf(b)[0]) : a.name.localeCompare(b.name, undefined, { numeric: true })));
}

// ---------- window ----------
const ctrl = 'Ctrl+';
const win = K.makeWindow({
  id: 'files', title: 'Files', w: 1000, h: 640, menus: [
    { label: 'File', items: () => [
      { label: 'New Folder', key: 'Shift+' + ctrl + 'N', action: newFolder, disabled: !writable() },
      { label: 'Open', key: 'Enter', action: () => openSel(), disabled: !S.sel.size },
      { sep: 1 }, { label: 'Bookmark This Location', key: ctrl + 'D', action: bookmark, disabled: !!S.loc.virtual || S.bookmarks.includes(S.loc) },
      { label: 'Properties', key: ctrl + 'I', action: properties, disabled: S.sel.size !== 1 },
      { sep: 1 }, { label: 'Close Window', key: ctrl + 'W', disabled: true }] },
    { label: 'Edit', items: () => [
      { label: S.undo ? 'Undo Move to Trash' : 'Undo', key: ctrl + 'Z', action: undo, disabled: !S.undo }, { sep: 1 },
      { label: 'Copy', key: ctrl + 'C', action: copy, disabled: !S.sel.size }, { label: 'Paste', key: ctrl + 'V', action: paste, disabled: !S.clip || !writable() },
      { sep: 1 }, { label: 'Select All', key: ctrl + 'A', action: selectAll }, { label: 'Rename…', key: 'F2', action: startRename, disabled: S.sel.size !== 1 || inTrash() },
      { label: 'Move to Trash', key: 'Delete', action: toTrash, disabled: !S.sel.size || inTrash() }] },
    { label: 'View', items: () => [
      { label: 'Grid', checked: S.view === 'grid', key: ctrl + '1', action: () => setView('grid') }, { label: 'List', checked: S.view === 'list', key: ctrl + '2', action: () => setView('list') },
      { sep: 1 }, ...[['name', 'Name'], ['size', 'Size'], ['mod', 'Modified'], ['kind', 'Kind']].map(([k, l]) => ({ label: 'Sort by ' + l, checked: S.sort.key === k, action: () => setSort(k, true) })),
      { label: 'Reversed Order', checked: S.sort.dir < 0, action: () => { S.sort.dir *= -1; draw(); } }] },
    { label: 'Go', items: () => [
      { label: 'Back', key: 'Alt+Left', action: goBack, disabled: !S.back.length }, { label: 'Forward', key: 'Alt+Right', action: goFwd, disabled: !S.fwd.length },
      { label: 'Enclosing Folder', key: 'Alt+Up', action: () => S.loc.parent && go(S.loc.parent), disabled: !S.loc.parent }, { sep: 1 },
      { label: 'Home', key: 'Alt+Home', action: () => go(home) }, { label: 'Documents', action: () => go(documents) }, { label: 'Downloads', action: () => go(downloads) },
      { label: 'Pictures', action: () => go(pictures) }, { label: 'Trash', action: () => go(trash) }, { sep: 1 }, { label: 'Search', key: ctrl + 'F', action: () => search.focus() }] },
    { label: 'Help', items: () => [{ label: 'Keyboard Shortcuts', key: ctrl + '?', action: shortcuts }] },
  ]
});
const B = win.body; B.classList.add('files');
B.innerHTML = `<nav class="side" aria-label="Places"></nav><div class="main"><div class="tbanner" hidden></div><div class="content" tabindex="0" role="listbox" aria-multiselectable="true" aria-label="Folder contents"></div></div><div class="status"><span class="msg" aria-live="polite"></span><span class="free"></span><span class="vs"></span></div>`;
const tb = win.tools, side = B.querySelector('.side'), content = B.querySelector('.content'), bar = B.querySelector('.tbanner'), msgEl = B.querySelector('.msg');
{ const USE = [['Pictures', 'saffron', 236], ['Music and video', 'aubergine', 214], ['Apps and code', 'olive', 132], ['Documents', 'petrol', 118], ['System', 'sys', 80], ['Trash', 'cinnabar', 6]];
  const fr = B.querySelector('.free'); fr.className = 'store';
  fr.innerHTML = `<span class="sb" role="img" aria-label="${USE.map(([l, , g]) => `${l} ${g} GB`).join(', ')}, 214 GB free">${USE.map(([l, f, g]) => `<i class="${f === 'sys' ? 'sys' : 'pf-' + f}" style="width:${g / 10}%" title="${l}: ${g} GB"></i>`).join('')}</span><span>214 GB free of 1 TB</span>`; }

// toolbar: history pair, path bar, search, view switch
const hist = K.group({ win, role: 'actions', H: 34, regions: [{ icon: 'back', title: 'Back' }, { icon: 'fwd', title: 'Forward' }], onActivate: i => i ? goFwd() : goBack() });
const path = K.group({ win, role: 'path', name: 'Location', H: 34, pad: 14, regions: [{ label: 'x' }], onActivate: i => { const segs = pathSegs(); segs[i].node && segs[i].node !== S.loc && go(segs[i].node); } });
const sbox = document.createElement('label'); sbox.className = 'sfield'; sbox.innerHTML = `${K.svg('search', 14)}<input type="search" id="filesSearch" placeholder="Search" aria-label="Search files">`;
const search = sbox.querySelector('input');
const viewSw = K.group({ win, role: 'radio', name: 'View', H: 26, selFam: 'petrol', sel: 1, regions: [{ icon: 'grid', title: 'Grid' }, { icon: 'list', title: 'List' }], onSelect: i => setView(i ? 'list' : 'grid') });
const sp = document.createElement('span'); sp.style.flex = '1';
tb.append(hist, path, sp, sbox); B.querySelector('.vs').append(viewSw);
search.addEventListener('input', () => { S.query = search.value.trim(); S.sel.clear(); draw(); });
search.addEventListener('keydown', e => { if (e.key === 'Escape') { search.value = ''; S.query = ''; draw(); content.focus(); } if (e.key === 'ArrowDown') { e.preventDefault(); content.focus(); } });

function pathSegs() {
  if (S.loc.virtual) return [{ label: S.loc.name, icon: S.loc.icon, node: S.loc, fam: 'ivory', weight: 600 }];
  const p = pathOf(S.loc), pl = placeOf(S.loc); let segs = p.map((n, i) => ({ label: n.name, icon: i === 0 ? places[n.place]?.icon : null, node: n, fam: n.place ? places[n.place].fam : 'ivory', weight: i === p.length - 1 ? 600 : 400 }));
  if (S.loc === trash) segs = [{ label: 'Trash', icon: 'trash', node: trash, fam: 'cinnabar', weight: 600 }];
  // collapse the middle when the path is long, keeping the place plane and the last two folders
  if (segs.length > 4) { const keep = new Set([0, ...segs.map((s, i) => s.fam !== 'ivory' ? i : 0), segs.length - 2, segs.length - 1]); const out = []; segs.forEach((s, i) => { if (keep.has(i)) out.push(s); else if (out[out.length - 1]?.label !== '…') out.push({ label: '…', node: segs[i].node, fam: 'ivory' }); }); segs = out; }
  return segs;
}

// sidebar
function drawSide() {
  const entry = (key, node, label, icon, fam) => {
    const on = S.loc === node;
    const pf = fam && fam !== 'ivory' ? fam : 'petrol', tile = fam && fam !== 'ivory' ? 'pf-' + fam : 'tf-ivory';
    return `<button type="button" class="pl${on ? ' sel pf-' + pf : ''}" data-k="${key}" ${on ? 'aria-current="location"' : ''}><span class="mk ${tile}">${K.svg(icon, 15, 1.6)}</span>${esc(label)}</button>`;
  };
  side.innerHTML = entry('recent', VIRTUAL.recent, 'Recent', 'clock', 'ivory') + entry('starred', VIRTUAL.starred, 'Starred', 'star', 'ivory') +
    '<div class="gap"></div>' + entry('home', home, 'Home', 'home', 'petrol') + entry('documents', documents, 'Documents', 'doc', 'olive') +
    entry('downloads', downloads, 'Downloads', 'download', 'aubergine') + entry('pictures', pictures, 'Pictures', 'image', 'saffron') + entry('trash', trash, 'Trash', 'trash', 'cinnabar') +
    `<h4>Bookmarks</h4>` + S.bookmarks.map((b, i) => entry('bm' + i, b, b.name, 'bookmark', famOf(b))).join('') +
    `<h4>Network</h4>` + entry('net', null, 'homelab (NFS)', 'network', 'ivory') + entry('other', null, 'Other Locations', 'disk', 'ivory');
}
const sideNode = k => ({ recent: VIRTUAL.recent, starred: VIRTUAL.starred, home, documents, downloads, pictures, trash }[k] || (k.startsWith('bm') ? S.bookmarks[+k.slice(2)] : null));
side.addEventListener('click', e => {
  const b = e.target.closest('.pl'); if (!b) return; const n = sideNode(b.dataset.k);
  if (n) go(n); else say(b.dataset.k === 'net' ? 'homelab is not reachable from this preview.' : 'Other Locations lists drives and servers; not part of this preview.');
});

// ---------- drawing ----------
function draw() {
  const segs = pathSegs();
  path.set(segs.map(s => ({ label: s.label, icon: s.icon, fam: s.fam, weight: s.weight })));
  hist.cfg.regions[0].disabled = !S.back.length; hist.cfg.regions[1].disabled = !S.fwd.length; hist.set(hist.cfg.regions);
  viewSw.select(S.view === 'grid' ? 0 : 1);
  drawSide();
  const list = items(), fam = famOf(S.loc) || 'petrol';
  content.className = 'content ' + S.view; content.dataset.fam = fam;
  // Trash banner
  bar.hidden = !(S.loc === trash && trash.children.length);
  if (!bar.hidden) {
    bar.innerHTML = `<span>Items in Trash stay here until you empty it.</span>`;
    bar.appendChild(K.button({ win, fam: 'cinnabar', label: 'Empty Trash', H: 26, onClick: emptyTrash }));
  }
  if (!list.length) {
    content.innerHTML = `<div class="empty">${K.svg(S.query ? 'search' : S.loc === trash ? 'trash' : 'folder', 40, 1.2)}<p>${S.query ? `No files match “${esc(S.query)}”.` : S.loc === trash ? 'Trash is empty.' : S.loc.virtual === 'starred' ? 'No starred files yet. Star a file to keep it here.' : 'This folder is empty.'}</p>${!S.query && writable() ? '<p class="hint">Use File › New Folder, or paste here.</p>' : ''}</div>`;
  } else if (S.view === 'list') {
    const col4 = S.query || S.loc.virtual ? 'Location' : 'Kind';
    const hd = [['name', 'Name'], ['size', 'Size'], ['mod', 'Modified'], ['kind', col4]].map(([k, l]) =>
      `<button type="button" class="hc c-${k}" data-sort="${k}" aria-sort="${S.sort.key === k ? (S.sort.dir > 0 ? 'ascending' : 'descending') : 'none'}">${l}${S.sort.key === k && !(S.loc.virtual === 'recent' && !S.query) ? `<span class="sa${S.sort.dir < 0 ? ' r' : ''}">${K.svg('chevdown', 12, 1.6)}</span>` : ''}</button>`).join('');
    content.innerHTML = `<div class="lh pf-${fam}" role="presentation">${hd}<span class="c-star"></span></div>` + list.map(n => {
      const [kind] = kindOf(n), sel = S.sel.has(n), loc = col4 === 'Location' ? (n.parent ? pathOf(n.parent).slice(1).map(x => x.name).join(' / ') || 'Home' : '') : kind;
      return `<div class="row${sel ? ' sel' : ''}${S.cursor === n ? ' cur' : ''}" role="option" aria-selected="${sel}" data-id="${n.id}" id="fr${n.id}">
        <span class="c-name">${smallIcon(n, famOf(n) || fam)}<span class="nm">${S.renaming === n ? '' : esc(n.name)}</span></span>
        <span class="c-size">${n.type === 'folder' ? countDeep(n) + (countDeep(n) === 1 ? ' item' : ' items') : fmtSize(n.size)}</span>
        <span class="c-mod">${fmtDate(n.mod)}</span><span class="c-kind" title="${esc(loc)}">${col4 === 'Location' ? `<span class="chip pf-${famOf(n) || 'petrol'}"></span>` : ''}${esc(loc)}</span>
        <button type="button" class="c-star${n.starred ? ' on' : ''}" data-star="${n.id}" aria-label="${n.starred ? 'Unstar' : 'Star'} ${esc(n.name)}" tabindex="-1">${K.svg('star', 14, 1.4)}</button></div>`;
    }).join('');
  } else {
    const sortBand = `<div class="gh pf-${fam}" role="presentation"><span>Sort by</span>${[['name', 'Name'], ['size', 'Size'], ['mod', 'Modified'], ['kind', 'Kind']].map(([k, l]) => `<button type="button" class="hc${S.sort.key === k ? ' on' : ''}" data-sort="${k}" aria-pressed="${S.sort.key === k}">${l}${S.sort.key === k ? `<span class="sa${S.sort.dir < 0 ? ' r' : ''}">${K.svg('chevdown', 12, 1.6)}</span>` : ''}</button>`).join('')}</div>`;
    content.innerHTML = sortBand + `<div class="gridw">` + list.map(n => `<div class="tile${S.sel.has(n) ? ' sel' : ''}${S.cursor === n ? ' cur' : ''}" role="option" aria-selected="${S.sel.has(n)}" data-id="${n.id}" id="fr${n.id}">
      <span class="ic">${bigIcon(n, famOf(n) || fam)}${n.starred ? `<span class="st">${K.svg('star', 12, 1.4)}</span>` : ''}</span><span class="nm">${S.renaming === n ? '' : esc(n.name)}</span></div>`).join('') + `</div>`;
  }
  if (S.cursor) content.setAttribute('aria-activedescendant', 'fr' + S.cursor.id); else content.removeAttribute('aria-activedescendant');
  if (S.renaming) mountRename();
  win.setSubtitle(S.query ? `Searching ${S.loc.name}` : `${S.loc.name}, ${list.length} item${list.length === 1 ? '' : 's'}`);
  status();
  win.renders.forEach(r => r());
}
function status() {
  if (S.msg) { msgEl.innerHTML = esc(S.msg) + (S.undo ? ' <button type="button" class="link" id="undoBtn">Undo</button>' : ''); return; }
  const list = items(), sel = [...S.sel];
  if (!sel.length) msgEl.textContent = S.query ? `${list.length} result${list.length === 1 ? '' : 's'} for “${S.query}”` : `${list.length} item${list.length === 1 ? '' : 's'}`;
  else if (sel.length === 1) msgEl.textContent = `“${sel[0].name}” selected (${sel[0].type === 'folder' ? countDeep(sel[0]) + ' items' : fmtSize(sel[0].size)})`;
  else msgEl.textContent = `${sel.length} items selected (${fmtSize(sel.reduce((a, n) => a + sizeDeep(n), 0))})`;
}
msgEl.addEventListener('click', e => { if (e.target.id === 'undoBtn') undo(); });
let msgT; function say(m, keepUndo) { S.msg = m; if (!keepUndo) S.undo = null; status(); clearTimeout(msgT); msgT = setTimeout(() => { S.msg = ''; S.undo = null; status(); }, 9000); }

// ---------- navigation ----------
const writable = () => !S.loc.virtual && S.loc !== trash && !S.query;
const inTrash = () => S.loc === trash;
function go(n, fromHist) {
  if (!fromHist) { S.back.push(S.loc); S.fwd = []; }
  const prev = S.loc; S.loc = n; S.sel.clear(); S.query = ''; search.value = ''; S.renaming = null;
  S.cursor = prev && prev.parent === n ? prev : null; if (S.cursor) S.sel.add(S.cursor);
  S.msg = ''; draw(); content.focus({ preventScroll: true });
}
function goBack() { if (!S.back.length) return; S.fwd.push(S.loc); go(S.back.pop(), true); }
function goFwd() { if (!S.fwd.length) return; S.back.push(S.loc); go(S.fwd.pop(), true); }
function setView(v) { S.view = v; draw(); }
function setSort(k, fromMenu) { if (S.sort.key === k && !fromMenu) S.sort.dir *= -1; else { S.sort.key = k; S.sort.dir = 1; } draw(); }
const APPS = { saffron: 'Image Viewer', aubergine: 'Archive Manager', cinnabar: 'Document Viewer', olive: 'Text Editor', petrol: 'Text Editor' };
function open(n) { if (n.type === 'folder') go(n); else say(`Opened “${n.name}” in ${APPS[kindOf(n)[1]]}.`); }
function openSel() { const s = [...S.sel]; if (s.length === 1) open(s[0]); else if (s.length) say(`Opened ${s.length} files.`); }

// ---------- selection and pointer ----------
const nodeById = id => { let f = null; const walk = n => { if (n.id === id) f = n; n.children?.forEach(walk); }; walk(home); walk(trash); return f; };
function selectTo(n, e) {
  const list = items();
  if (e.shiftKey && S.anchor) { const a = list.indexOf(S.anchor), b = list.indexOf(n); if (!(e.ctrlKey || e.metaKey)) S.sel.clear(); list.slice(Math.min(a, b), Math.max(a, b) + 1).forEach(x => S.sel.add(x)); }
  else if (e.ctrlKey || e.metaKey) { S.sel.has(n) ? S.sel.delete(n) : S.sel.add(n); S.anchor = n; }
  else { S.sel.clear(); S.sel.add(n); S.anchor = n; }
  S.cursor = n; S.msg = ''; paintSel();
}
function paintSel() { // update selection without rebuilding rows, so double-click and focus survive
  content.querySelectorAll('[data-id]').forEach(el => { const n = nodeById(+el.dataset.id), on = S.sel.has(n); el.classList.toggle('sel', on); el.classList.toggle('cur', S.cursor === n); el.setAttribute('aria-selected', on); });
  if (S.cursor) content.setAttribute('aria-activedescendant', 'fr' + S.cursor.id); status();
}
content.addEventListener('pointerdown', e => {
  if (e.button === 2) return; const hc = e.target.closest('[data-sort]'); if (hc) return;
  const st = e.target.closest('[data-star]'); if (st) return;
  const it = e.target.closest('[data-id]');
  if (!it) { if (!e.target.closest('input')) { S.sel.clear(); S.cursor = null; paintSel(); } return; }
  if (S.renaming) return; selectTo(nodeById(+it.dataset.id), e);
});
content.addEventListener('click', e => {
  const hc = e.target.closest('[data-sort]'); if (hc && !(S.loc.virtual === 'recent' && !S.query)) setSort(hc.dataset.sort === 'kind' && (S.query || S.loc.virtual) ? 'name' : hc.dataset.sort);
  const st = e.target.closest('[data-star]'); if (st) { const n = nodeById(+st.dataset.star); n.starred = !n.starred; say(n.starred ? `“${n.name}” starred.` : `“${n.name}” unstarred.`); draw(); }
});
content.addEventListener('dblclick', e => { const it = e.target.closest('[data-id]'); if (it && !S.renaming) open(nodeById(+it.dataset.id)); });
content.addEventListener('contextmenu', e => {
  e.preventDefault(); const it = e.target.closest('[data-id]'); const r = K.rel(win, content);
  const s = K.scale || 1, wr = win.el.getBoundingClientRect(), x = (e.clientX - wr.left) / s, y = (e.clientY - wr.top) / s;
  if (it) { const n = nodeById(+it.dataset.id); if (!S.sel.has(n)) { S.sel.clear(); S.sel.add(n); S.anchor = S.cursor = n; paintSel(); } }
  const one = [...S.sel][0];
  const itemsMenu = it ? (inTrash() ? [
    { label: 'Restore', action: restoreSel }, { sep: 1 }, { label: 'Delete Permanently…', action: () => deleteForever([...S.sel]) }] : [
    { label: 'Open', key: 'Enter', action: openSel }, { label: one?.type === 'folder' ? 'Open in New Window' : 'Open With…', disabled: true }, { sep: 1 },
    { label: 'Copy', key: ctrl + 'C', action: copy }, { label: 'Paste', key: ctrl + 'V', action: paste, disabled: !S.clip || !writable() }, { sep: 1 },
    { label: 'Rename…', key: 'F2', action: startRename, disabled: S.sel.size !== 1 }, { label: [...S.sel].every(n => n.starred) ? 'Unstar' : 'Star', action: toggleStar },
    { label: 'Move to Trash', key: 'Delete', action: toTrash }, { sep: 1 }, { label: 'Properties', key: ctrl + 'I', action: properties, disabled: S.sel.size !== 1 }])
    : [{ label: 'New Folder', key: 'Shift+' + ctrl + 'N', action: newFolder, disabled: !writable() }, { label: 'Paste', key: ctrl + 'V', action: paste, disabled: !S.clip || !writable() },
    { sep: 1 }, { label: 'Select All', key: ctrl + 'A', action: selectAll }, { sep: 1 },
    { label: 'Grid', checked: S.view === 'grid', action: () => setView('grid') }, { label: 'List', checked: S.view === 'list', action: () => setView('list') }];
  K.popup({ win, x, y, items: itemsMenu, owner: content, onClose: rs => rs && content.focus({ preventScroll: true }) });
});

// keyboard
content.addEventListener('keydown', e => {
  if (S.renaming) return;
  const list = items(), c = ctrl.startsWith('Ctrl') ? e.ctrlKey || e.metaKey : e.metaKey;
  const cols = S.view === 'grid' ? Math.max(1, Math.floor((content.clientWidth - 16) / 126)) : 1;
  const i = S.cursor ? list.indexOf(S.cursor) : -1;
  const moveTo = j => { j = Math.max(0, Math.min(list.length - 1, j)); const n = list[j]; if (!n) return; if (e.shiftKey) { if (!S.anchor) S.anchor = S.cursor || n; selectTo(n, { shiftKey: true }); } else { S.sel.clear(); S.sel.add(n); S.anchor = n; S.cursor = n; paintSel(); } document.getElementById('fr' + n.id)?.scrollIntoView({ block: 'nearest' }); };
  if (e.altKey && e.key === 'ArrowUp') { e.preventDefault(); S.loc.parent && go(S.loc.parent); }
  else if (e.altKey && e.key === 'ArrowDown') { e.preventDefault(); openSel(); }
  else if (e.key === 'ArrowDown') { e.preventDefault(); moveTo(i < 0 ? 0 : i + cols); }
  else if (e.key === 'ArrowUp') { e.preventDefault(); moveTo(i < 0 ? 0 : i - cols); }
  else if (e.key === 'ArrowRight' && S.view === 'grid' && !e.altKey) { e.preventDefault(); moveTo(i + 1); }
  else if (e.key === 'ArrowLeft' && S.view === 'grid' && !e.altKey) { e.preventDefault(); moveTo(i - 1); }
  else if (e.key === 'Home') { e.preventDefault(); moveTo(0); } else if (e.key === 'End') { e.preventDefault(); moveTo(list.length - 1); }
  else if (e.key === 'Enter') { e.preventDefault(); openSel(); }
  else if (e.key === 'Backspace' || (e.altKey && e.key === 'ArrowLeft')) { e.preventDefault(); goBack(); }
  else if (e.altKey && e.key === 'ArrowRight') { e.preventDefault(); goFwd(); }
  else if (e.altKey && e.key === 'ArrowUp') { e.preventDefault(); S.loc.parent && go(S.loc.parent); }
  else if (e.key === 'Delete') { e.preventDefault(); inTrash() ? deleteForever([...S.sel]) : toTrash(); }
  else if (e.key === 'F2') { e.preventDefault(); startRename(); }
  else if (c && e.key.toLowerCase() === 'a') { e.preventDefault(); selectAll(); }
  else if (c && e.key.toLowerCase() === 'c') { e.preventDefault(); copy(); }
  else if (c && e.key.toLowerCase() === 'v') { e.preventDefault(); paste(); }
  else if (c && e.key.toLowerCase() === 'z') { e.preventDefault(); undo(); }
  else if (c && e.key.toLowerCase() === 'f') { e.preventDefault(); search.focus(); }
  else if (c && e.key.toLowerCase() === 'i') { e.preventDefault(); properties(); }
  else if (c && e.shiftKey && e.key.toLowerCase() === 'n') { e.preventDefault(); newFolder(); }
  else if (c && e.key === '1') { e.preventDefault(); setView('grid'); } else if (c && e.key === '2') { e.preventDefault(); setView('list'); }
  else if (e.key === 'Escape') { S.sel.clear(); paintSel(); }
  else if (e.key.length === 1 && !c && !e.altKey && /\S/.test(e.key)) { search.focus(); } // type to search
});

// ---------- operations ----------
function selectAll() { items().forEach(n => S.sel.add(n)); paintSel(); }
function toggleStar() { const on = ![...S.sel].every(n => n.starred); S.sel.forEach(n => n.starred = on); say(on ? 'Starred.' : 'Unstarred.'); draw(); }
function uniqueName(dir, name) {
  const has = x => dir.children.some(c => c.name === x); if (!has(name)) return name;
  const m = /^(.*?)(\.[^.]+)?$/.exec(name); let k = 1, n;
  do { n = `${m[1]} (${k === 1 ? 'copy' : 'copy ' + k})${m[2] || ''}`; k++; } while (has(n)); return n;
}
function newFolder() {
  if (!writable()) return; const n = Dir(uniqueName(S.loc, 'Untitled folder'), new Date(NOW), []); n.parent = S.loc; S.loc.children.push(n);
  S.sel.clear(); S.sel.add(n); S.cursor = S.anchor = n; S.renaming = n; draw();
}
function startRename() { if (S.sel.size !== 1 || inTrash()) return; S.renaming = [...S.sel][0]; draw(); }
function mountRename() {
  const n = S.renaming, holder = content.querySelector(`#fr${n.id} .nm`); if (!holder) return;
  const inp = document.createElement('input'); inp.className = 'ren'; inp.value = n.name; inp.setAttribute('aria-label', 'New name'); holder.appendChild(inp);
  inp.focus(); const dot = n.type === 'file' ? n.name.lastIndexOf('.') : -1; inp.setSelectionRange(0, dot > 0 ? dot : n.name.length);
  const done = ok => {
    if (!S.renaming) return; const v = inp.value.trim(); S.renaming = null;
    if (ok && v && v !== n.name) { if (n.parent.children.some(c => c !== n && c.name === v)) { say(`“${v}” already exists here. Choose another name.`); } else { const old = n.name; n.name = v; say(`Renamed “${old}” to “${v}”.`); } }
    draw(); content.focus({ preventScroll: true });
  };
  inp.addEventListener('keydown', e => { e.stopPropagation(); if (e.key === 'Enter') done(true); if (e.key === 'Escape') done(false); });
  inp.addEventListener('blur', () => done(true));
}
function copy() { if (!S.sel.size) return; S.clip = [...S.sel]; say(S.clip.length === 1 ? `“${S.clip[0].name}” copied.` : `${S.clip.length} items copied.`); }
const clone = n => n.type === 'folder' ? Dir(n.name, new Date(NOW), n.children.map(clone)) : F(n.name, n.size, new Date(NOW), { thumb: n.thumb });
function paste() {
  if (!S.clip || !writable()) return; const dir = S.loc, queue = S.clip.slice(); let copied = 0, replaced = 0, all = null;
  const put = (src, mode) => {
    const ex = dir.children.find(c => c.name === src.name);
    if (!ex) { const n = clone(src); n.parent = dir; dir.children.push(n); copied++; return; }
    if (mode === 'skip') return;
    if (mode === 'replace') { ex.mod = new Date(NOW); if (src.type === 'file') ex.size = src.size; replaced++; return; }
    const n = clone(src); n.name = uniqueName(dir, src.name); n.parent = dir; dir.children.push(n); copied++;
  };
  const next = () => {
    while (queue.length) {
      const src = queue[0], ex = dir.children.find(c => c.name === src.name);
      if (ex && src !== ex && !all) { conflict(src, ex, queue.length > 1, (mode, applyAll) => { if (applyAll) all = mode; put(queue.shift(), mode); next(); }); return; }
      put(queue.shift(), ex ? all || 'keep' : null);
    }
    const parts = [copied && `${copied} item${copied > 1 ? 's' : ''} pasted`, replaced && `${replaced} replaced`].filter(Boolean); say(parts.length ? parts.join(', ') + '.' : 'Nothing pasted; the existing file was kept.'); draw();
  };
  next();
}
function conflict(src, ex, many, cb) {
  const what = src.type === 'folder' ? 'folder' : 'file';
  const sh = K.sheet({
    win, title: `Replace “${src.name}”?`,
    body: `A ${what} with this name already exists in ${esc(dir().name)}, modified ${fmtDate(ex.mod)}. Replacing it overwrites its contents.`,
    extra: many ? '<label class="all"><input type="checkbox" id="applyAll"> Apply this choice to all conflicts</label>' : '',
    actions: [
      { label: 'Skip', action: () => cb('skip', all()) },
      { label: 'Keep both', default: true, gap: true, action: () => cb('keep', all()) },
      { label: 'Replace', fam: 'cinnabar', action: () => cb('replace', all()) },
    ],
    onCancel: () => cb('skip', all()),
  });
  function all() { return !!document.getElementById('applyAll')?.checked; }
  function dir() { return S.loc; }
}
function toTrash() {
  if (!S.sel.size || inTrash()) return; const moved = [...S.sel].map(n => ({ n, parent: n.parent, i: n.parent.children.indexOf(n) }));
  moved.forEach(({ n, parent }) => { parent.children.splice(parent.children.indexOf(n), 1); n.origin = parent; n.parent = trash; trash.children.push(n); });
  S.sel.clear(); S.cursor = null; S.undo = moved;
  say(moved.length === 1 ? `“${moved[0].n.name}” moved to Trash.` : `${moved.length} items moved to Trash.`, true); draw();
}
function undo() {
  if (!S.undo) return; S.undo.slice().reverse().forEach(({ n, parent, i }) => { trash.children.splice(trash.children.indexOf(n), 1); n.parent = parent; parent.children.splice(i, 0, n); S.sel.add(n); });
  const k = S.undo.length; S.undo = null; say(k === 1 ? 'Restored from Trash.' : `${k} items restored from Trash.`); draw();
}
function restoreSel() {
  const k = S.sel.size; S.sel.forEach(n => { trash.children.splice(trash.children.indexOf(n), 1); const p = n.origin || home; n.name = uniqueName(p, n.name); n.parent = p; p.children.push(n); });
  S.sel.clear(); say(k === 1 ? 'Restored 1 item.' : `Restored ${k} items.`); draw();
}
function deleteForever(list) {
  if (!list.length) return;
  K.sheet({ win, title: list.length === 1 ? `Permanently delete “${list[0].name}”?` : `Permanently delete ${list.length} items?`, body: 'Deleted items can’t be restored.',
    actions: [{ label: 'Cancel', default: true }, { label: 'Delete', fam: 'cinnabar', gap: true, action: () => { list.forEach(n => trash.children.splice(trash.children.indexOf(n), 1)); S.sel.clear(); say(list.length === 1 ? 'Deleted 1 item.' : `Deleted ${list.length} items.`); draw(); } }] });
}
function emptyTrash() {
  const n = trash.children.length;
  K.sheet({ win, title: 'Empty Trash?', body: `All ${n} item${n === 1 ? '' : 's'} in Trash will be permanently deleted.`,
    actions: [{ label: 'Cancel', default: true }, { label: 'Empty Trash', fam: 'cinnabar', gap: true, action: () => { trash.children.length = 0; S.sel.clear(); say('Trash emptied.'); draw(); } }] });
}
function bookmark() { if (S.loc.virtual || S.bookmarks.includes(S.loc)) return; S.bookmarks.push(S.loc); say(`“${S.loc.name}” added to Bookmarks.`); draw(); }
function properties() {
  if (S.sel.size !== 1) return; const n = [...S.sel][0], [kind] = kindOf(n);
  K.sheet({ win, title: n.name, body: `<dl class="props"><dt>Kind</dt><dd>${esc(kind)}</dd><dt>Size</dt><dd>${n.type === 'folder' ? countDeep(n) + ' items, ' + fmtSize(sizeDeep(n)) : fmtSize(n.size)}</dd><dt>Location</dt><dd>${esc(pathOf(n.parent).map(x => x.name).join(' / '))}</dd><dt>Modified</dt><dd>${n.mod.toLocaleString('en-US', { dateStyle: 'medium', timeStyle: 'short' })}</dd></dl>`,
    actions: [{ label: 'Close', default: true, fam: 'ivory' }] });
}
function shortcuts() {
  K.sheet({ win, title: 'Keyboard shortcuts', body: `<dl class="props">${[['Open', 'Enter'], ['Back, forward', 'Alt+Left, Alt+Right'], ['Enclosing folder', 'Alt+Up'], ['Select all', 'Ctrl+A'], ['Copy, paste', 'Ctrl+C, Ctrl+V'], ['Rename', 'F2'], ['Move to Trash', 'Delete'], ['Undo', 'Ctrl+Z'], ['New folder', 'Shift+Ctrl+N'], ['Search', 'Ctrl+F or start typing'], ['Grid, list', 'Ctrl+1, Ctrl+2']].map(([a, b]) => `<dt>${a}</dt><dd>${b}</dd>`).join('')}</dl>`,
    actions: [{ label: 'Close', default: true }] });
}
win.el.addEventListener('keydown', e => { if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'd' && !e.target.closest('.sheet')) { e.preventDefault(); bookmark(); } });

window.FILES = { win, draw, go, S };
draw();
}
