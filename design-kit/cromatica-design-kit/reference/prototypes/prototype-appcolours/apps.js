// Five compact windows, one per type of app, for judging identity colour and the inactive treatment.
{
const esc = K.esc;
const ORDER = ['olive', 'petrol', 'aubergine', 'saffron'];
// a structural content colour never repeats the window's identity colour
const contentFam = (win, pref = ORDER) => pref.find(f => f !== K.appFam(win));
const menus = extra => [
  { label: 'File', items: () => [{ label: 'New', key: 'Ctrl+N' }, { label: 'Open…', key: 'Ctrl+O' }, { sep: 1 }, { label: 'Close Window', key: 'Ctrl+W' }] },
  { label: 'Edit', items: () => [{ label: 'Undo', key: 'Ctrl+Z' }, { sep: 1 }, { label: 'Copy', key: 'Ctrl+C' }, { label: 'Paste', key: 'Ctrl+V' }] },
  ...(extra || []),
  { label: 'Help', items: () => [{ label: 'Keyboard Shortcuts', key: 'Ctrl+?' }] },
];
const W = 560, H = 380;
const APPS = [];

// ---------- Browser: web and communication ----------
{
  const win = K.makeWindow({ id: 'web', title: 'Browser', w: W, h: H, idW: 150, category: 'web', menus: menus([{ label: 'History', items: () => [{ label: 'Back', key: 'Alt+Left' }] }]) });
  win.setSubtitle('Example Journal');
  const hist = K.group({ win, role: 'actions', H: 30, regions: [{ icon: 'back', title: 'Back' }, { icon: 'fwd', title: 'Forward', disabled: true }] });
  const url = document.createElement('label'); url.className = 'sfield url'; url.innerHTML = `${K.svg('doc', 14)}<input aria-label="Address" value="example.org/journal/winter">`;
  win.tools.append(url);
  win.body.innerHTML = `<div class="web"><div class="site">Example Journal</div><h3>Notes from a winter workshop</h3><p>Web content keeps its own design. The theme frames the page but never restyles it, so this page looks the same in any theme.</p><div class="img"></div><p>Sample content.</p></div>`;
  APPS.push(win);
}

// ---------- Ledger: spreadsheets and data ----------
{
  const win = K.makeWindow({ id: 'sheet', title: 'Ledger', w: W, h: H, idW: 150, category: 'data', menus: menus([{ label: 'Data', items: () => [{ label: 'Sort…' }, { label: 'Filter' }] }]) });
  win.setSubtitle('Budget.ods');
  const ref = document.createElement('span'); ref.className = 'fld ref'; ref.textContent = 'C5';
  const fx = document.createElement('label'); fx.className = 'sfield fx'; fx.innerHTML = `<b>fx</b><input aria-label="Formula" value="=SUM(C2:C4)">`;
  win.tools.append(ref, fx);
  const rows = [['', 'Item', 'Plan', 'Actual'], ['', 'Rent', '1,850', '1,850'], ['', 'Groceries', '620', '588'], ['', 'Utilities', '240', '261'], ['', 'Total', '2,710', '2,699'], ['', '', '', ''], ['', '', '', '']];
  win.body.innerHTML = `<div class="ledger"><div class="grid">${['', 'A', 'B', 'C', 'D', 'E'].map(c => `<span class="ch">${c}</span>`).join('')}${rows.map((r, i) => `<span class="rh">${i + 1}</span>${[1, 2, 3, 4, 5].map(j => `<span class="cell${j > 1 && i > 0 ? ' num' : ''}${i === 4 && j === 3 ? ' on' : ''}${i === 0 ? ' hd' : ''}">${esc(r[j] || '')}</span>`).join('')}`).join('')}</div><div class="tabsrow"></div></div>`;
  const tabs = K.group({ win, role: 'tabs', name: 'Sheets', H: 28, pad: 14, fontPx: 13, selFam: 'petrol', sel: 0, regions: [{ label: 'Budget' }, { label: 'Q1' }, { label: 'Q2' }] });
  win.body.querySelector('.tabsrow').append(tabs);
  win.renders.unshift(() => { tabs.cfg.selFam = contentFam(win, ['petrol', 'olive', 'aubergine', 'saffron']); });
  APPS.push(win);
}

// ---------- Observatory: data ----------
{
  const win = K.makeWindow({ id: 'obs', title: 'Observatory', w: W, h: H, idW: 168, category: 'data', menus: menus([{ label: 'Project', items: () => [{ label: 'Mark as Complete' }] }]) });
  win.setSubtitle('24 records');
  const q = document.createElement('label'); q.className = 'sfield'; q.innerHTML = `${K.svg('search', 14)}<input aria-label="Search projects" placeholder="Search projects">`;
  win.tools.append(q);
  const ST = { 'In review': 'saffron', Active: 'olive', Draft: 'aubergine', Blocked: 'cinnabar', Complete: 'petrol' };
  const P = [['Observatory North', 'In review'], ['Greenhouse', 'Active'], ['Meridian', 'Draft'], ['Run 10', 'Blocked'], ['Harbor Survey', 'Complete']];
  win.body.innerHTML = `<div class="obsm"><section class="pcard"><div class="pch"><div class="pct"><h2>Projects</h2><span class="cnt">5 of 24</span></div><div class="pcn"></div></div>
    <div class="tbl">${P.map(([n, s]) => `<div class="tr"><span>${n}</span><span><span class="pill pf-${ST[s]}">${s}</span></span></div>`).join('')}</div></section></div>`;
  const pct = win.body.querySelector('.pct');
  win.renders.unshift(() => { pct.className = 'pct pf-' + contentFam(win); });
  win.body.querySelector('.pcn').append(K.button({ win, fam: 'cinnabar', label: 'New project', H: 30, fontPx: 13 }));
  APPS.push(win);
}

// ---------- Scribe: documents and writing ----------
{
  const win = K.makeWindow({ id: 'doc', title: 'Scribe', w: W, h: H, idW: 132, category: 'documents', menus: menus([{ label: 'Format', items: () => [{ label: 'Bold', key: 'Ctrl+B' }, { label: 'Italic', key: 'Ctrl+I' }] }]) });
  win.setSubtitle('Notes.odt');
  const style = K.dropdown({ win, name: 'Paragraph style', options: ['Body', 'Heading 1', 'Heading 2', 'Quote'], value: 'Body', W: 98, H: 30 });
  const biu = K.group({ win, role: 'actions', H: 30, widths: [32, 30, 34], regions: [{ label: 'B', weight: 700 }, { label: 'I' }, { label: 'U' }] });
  win.tools.append(style, biu);
  win.renders.unshift(() => { style.cfg.regions[1].fam = contentFam(win, ['petrol', 'olive', 'aubergine', 'saffron']); });
  win.body.innerHTML = `<div class="docbg"><article class="page"><h3>Design notes</h3><p>Colour planes define regions. A title is the coloured top edge of the surface it names, and it never repeats the window's identity colour.</p><p>Inactive windows keep their app colour, muted and flat, so you can still find them on a crowded desktop.</p><p>Sample text.</p></article></div>`;
  APPS.push(win);
}

// ---------- Files: files and system ----------
{
  const win = K.makeWindow({ id: 'files', title: 'Files', w: W, h: H, idW: 130, category: 'files', menus: menus([{ label: 'Go', items: () => [{ label: 'Home', key: 'Alt+Home' }] }]) });
  win.setSubtitle('5 items');
  const hist = K.group({ win, role: 'actions', H: 30, regions: [{ icon: 'back', title: 'Back' }, { icon: 'fwd', title: 'Forward', disabled: true }] });
  const path = K.group({ win, role: 'path', name: 'Location', H: 30, pad: 12, fontPx: 13, regions: [{ label: 'Home', icon: 'home', fam: 'petrol' }, { label: 'Documents', fam: 'olive', weight: 600 }] });
  win.tools.append(path);
  const tile = (f, ic) => `<span class="mk pf-${f}">${K.svg(ic, 14, 1.6)}</span>`;
  const rowsF = [['Letters', 'Folder', 'olive', 'folder'], ['Household budget.ods', 'Spreadsheet', 'olive', 'list'], ['Reading list.txt', 'Plain text', 'petrol', 'doc'], ['Printer setup.pdf', 'PDF document', 'cinnabar', 'doc'], ['Invoice.pdf', 'PDF document', 'cinnabar', 'doc']];
  win.body.innerHTML = `<div class="fm"><nav class="side">${[['Home', 'petrol', 'home'], ['Documents', 'olive', 'doc'], ['Downloads', 'aubergine', 'download'], ['Pictures', 'saffron', 'image'], ['Trash', 'cinnabar', 'trash']].map(([l, f, ic]) => `<span class="pl${l === 'Documents' ? ' sel pf-olive' : ''}">${tile(f, ic)}${l}</span>`).join('')}</nav>
    <div class="lst"><div class="lh pf-olive"><span>Name</span><span>Kind</span></div>${rowsF.map(([n, k, f, ic], i) => `<div class="row${i === 1 ? ' sel' : ''}"><span class="c-name"><span class="kt pf-${f}">${K.svg(ic, 13, 1.6)}</span>${n}</span><span class="c-kind">${k}</span></div>`).join('')}</div></div>`;
  APPS.push(win);
}

window.APPS = APPS; window.contentFam = contentFam;
}
