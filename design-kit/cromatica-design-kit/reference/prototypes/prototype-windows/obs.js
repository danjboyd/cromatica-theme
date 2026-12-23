// Observatory: the project-register fixture from the Cromatica design history, rebuilt on baseline 1
// with the v0.9 chromatic architecture: register band, petrol table header, solid status pills, detail card.
{
const esc = K.esc;
const STATUS = { 'In review': 'saffron', Active: 'olive', Draft: 'aubergine', Blocked: 'cinnabar', Complete: 'petrol' };
const OWNERS = ['R. Vitali', 'M. Chen', 'A. Russo', 'S. Patel', 'L. Moretti', 'J. Okafor'];
const PRIORITY = ['Low', 'Normal', 'High', 'Urgent'];
let pid = 0;
const P_ = (name, owner, status, upd, priority, progress, desc, notes) => ({ id: ++pid, name, owner, status, upd, priority, progress, desc, notes, notify: true });
const projects = [
  P_('Observatory North', 'R. Vitali', 'In review', 'Dec 16', 'High', 68, 'Instrument upgrade and data pipeline for the north observatory.', 'Review instrumentation requirements and confirm data sources.\nSchedule validation with the analysis team.'),
  P_('Greenhouse', 'M. Chen', 'Active', 'Dec 15', 'Normal', 42, 'Climate sensors and irrigation schedule for the research greenhouse.', 'Sensor calibration done for bays 1–4.'),
  P_('Meridian', 'A. Russo', 'Draft', 'Dec 12', 'Low', 10, 'Survey of meridian transit timing across the network.', 'Draft scope; needs owner review.'),
  P_('Run 10', 'S. Patel', 'Blocked', 'Dec 11', 'Urgent', 55, 'Tenth calibration run of the spectrograph.', 'Blocked on detector firmware update.'),
  P_('Transit Analysis', 'L. Moretti', 'Active', 'Dec 11', 'Normal', 73, 'Light-curve analysis for the autumn transit set.', 'Second pass on outlier rejection.'),
  P_('Harbor Survey', 'J. Okafor', 'Complete', 'Dec 9', 'Normal', 100, 'Tide-gauge and seeing survey at the harbor site.', 'Final report filed.'),
  P_('Tide Gauge', 'R. Vitali', 'Active', 'Dec 8', 'Low', 31, 'Replacement of the harbor tide gauge.', 'Waiting on mounting bracket.'),
  P_('Lumen Archive', 'M. Chen', 'Draft', 'Dec 4', 'Normal', 5, 'Digitisation of the 1970s plate archive.', 'Estimate scanning time per box.'),
];
const HISTORY = [['Dec 16, 14:02', 'R. Vitali changed status to In review'], ['Dec 15, 09:40', 'Progress updated to 68%'], ['Dec 12, 16:18', 'M. Chen added a note'], ['Dec 3, 11:05', 'Project created']];
const S = { sel: projects[0], view: 'table', filterOwner: 'Everyone', filterStatus: 'Any status', q: '', side: 'All projects', draft: null };

const win = K.makeWindow({
  id: 'obs', title: 'Observatory', w: 1120, h: 840, idW: 210, menus: [
    { label: 'File', items: () => [{ label: 'New Project', key: 'Ctrl+N', action: newProject }, { sep: 1 }, { label: 'Export…', disabled: true }, { label: 'Close Window', key: 'Ctrl+W', disabled: true }] },
    { label: 'Edit', items: () => [{ label: 'Undo', key: 'Ctrl+Z', disabled: true }, { sep: 1 }, { label: 'Find', key: 'Ctrl+F', action: () => q.focus() }] },
    { label: 'View', items: () => [{ label: 'Table', checked: S.view === 'table', action: () => setView('table') }, { label: 'List', checked: S.view === 'list', action: () => setView('list') }] },
    { label: 'Project', items: () => [{ label: 'Mark as Complete', action: () => { S.sel.status = 'Complete'; S.sel.progress = 100; loadDraft(); draw(); }, disabled: !S.sel || S.sel.status === 'Complete' },
      { label: 'Archive…', disabled: true }] },
    { label: 'Help', items: () => [{ label: 'About Observatory', disabled: true }] },
  ]
});
win.setSubtitle(`Workspace, ${projects.length} records`);
const B = win.body; B.classList.add('obs');
B.innerHTML = `<nav class="side" aria-label="Workspace"></nav>
  <div class="main">
    <section class="pcard" aria-labelledby="obsTitle">
      <div class="pch"><div class="pct pf-olive"><h2 id="obsTitle">Projects</h2><span class="cnt"></span></div><div class="pcn tbar"></div></div>
      <div class="tbl" tabindex="0" role="grid" aria-label="Projects"></div>
    </section>
    <section class="card" aria-label="Project details">
      <div class="ch"><div class="cn pf-aubergine"><h3></h3></div><div class="cp pf-saffron"><span>Review progress</span><div class="bar"><i></i></div><b class="pv"></b></div></div>
      <div class="tabs"></div><div class="panel"></div>
      <div class="cf"><span class="note">Changes are saved to the project register.</span><span class="acts"></span></div>
    </section>
  </div>
  <div class="status"><span class="msg" aria-live="polite"></span><span class="total"></span></div>`;
const side = B.querySelector('.side'), tbar = B.querySelector('.tbar'), tbl = B.querySelector('.tbl'), cnt = B.querySelector('.cnt'), panel = B.querySelector('.panel'), msgEl = B.querySelector('.msg');
B.querySelector('.total').textContent = `${projects.length} projects`;

// sidebar
side.innerHTML = `<h4>Workspace</h4>${[['All projects', 'layers'], ['My projects', 'home'], ['Recently edited', 'clock'], ['Archive', 'archive']].map(([l, ic]) => `<button type="button" class="pl" data-s="${l}" style="--f:var(--petrol)"><span class="mk">${K.svg(ic, 18)}</span>${l}</button>`).join('')}
  <h4>Filters</h4><div class="flt"><span class="fl">Owner</span></div>`;
side.addEventListener('click', e => { const b = e.target.closest('[data-s]'); if (!b) return; S.side = b.dataset.s; if (S.side !== 'All projects') say(`${S.side} isn't part of this preview.`); drawSide(); });
function drawSide() { side.querySelectorAll('[data-s]').forEach(b => { const on = b.dataset.s === S.side; b.className = 'pl' + (on ? ' sel pf-petrol' : ''); on ? b.setAttribute('aria-current', 'page') : b.removeAttribute('aria-current'); }); }
const flt = side.querySelector('.flt');
const fOwner = K.dropdown({ win, name: 'Owner', options: ['Everyone', ...OWNERS], value: 'Everyone', W: 184, chevFam: 'saffron', onChange: v => { S.filterOwner = v; draw(); } });
const fStatus = K.dropdown({ win, name: 'Status', options: ['Any status', ...Object.keys(STATUS)], value: 'Any status', W: 184, chevFam: 'saffron', onChange: v => { S.filterStatus = v; draw(); } });
const fl2 = document.createElement('span'); fl2.className = 'fl'; fl2.textContent = 'Status';
flt.append(fOwner, fl2, fStatus);

// heading and toolbar
const newBtn = K.button({ win, fam: 'cinnabar', label: 'New project', H: 34, onClick: newProject });
const qb = document.createElement('label'); qb.className = 'sfield'; qb.style.width = '300px'; qb.innerHTML = `${K.svg('search', 16)}<input type="search" id="obsSearch" placeholder="Search projects" aria-label="Search projects">`;
const q = qb.querySelector('input'); q.addEventListener('input', () => { S.q = q.value.trim().toLowerCase(); draw(); });
const exp = K.button({ win, fam: 'ivory', label: 'Export', H: 34, onClick: () => say('Export isn’t part of this preview.') });
const viewSw = K.group({ win, role: 'radio', name: 'Layout', H: 34, pad: 22, selFam: 'petrol', sel: 0, regions: [{ label: 'Table' }, { label: 'List' }], onSelect: i => setView(i ? 'list' : 'table') });
tbar.append(exp, viewSw); win.tools.append(qb, Object.assign(document.createElement('span'), { style: 'flex:1' }), newBtn);
function setView(v) { S.view = v; viewSw.select(v === 'list' ? 1 : 0); draw(); }

// table
const pill = s => `<span class="pill pf-${STATUS[s]}">${esc(s)}</span>`;
function rows() {
  return projects.filter(p => (S.filterOwner === 'Everyone' || p.owner === S.filterOwner) && (S.filterStatus === 'Any status' || p.status === S.filterStatus) && (!S.q || p.name.toLowerCase().includes(S.q)));
}
function draw() {
  const r = rows(); cnt.textContent = `${r.length} of ${projects.length}`;
  if (!r.length) tbl.innerHTML = `<div class="empty"><p>No projects match these filters.</p><p class="hint">Change Owner or Status in the sidebar, or clear the search.</p></div>`;
  else if (S.view === 'table') {
    tbl.innerHTML = `<div class="th" role="row"><span role="columnheader">Project</span><span role="columnheader">Owner</span><span role="columnheader">Status</span><span role="columnheader">Updated</span></div>` +
      r.map(p => `<div class="tr${p === S.sel ? ' sel' : ''}" role="row" aria-selected="${p === S.sel}" data-id="${p.id}" id="pr${p.id}"><span role="gridcell">${esc(p.name)}</span><span role="gridcell">${esc(p.owner)}</span><span role="gridcell">${pill(p.status)}</span><span role="gridcell" class="num">${p.upd}</span></div>`).join('');
  } else {
    tbl.innerHTML = r.map(p => `<div class="li${p === S.sel ? ' sel' : ''}" role="row" aria-selected="${p === S.sel}" data-id="${p.id}" id="pr${p.id}"><div class="pn">${esc(p.name)}</div><div class="sub">${esc(p.owner)}, updated ${p.upd}</div>${pill(p.status)}<div class="bar"><i style="width:${p.progress}%"></i></div></div>`).join('');
  }
  if (S.sel) tbl.setAttribute('aria-activedescendant', 'pr' + S.sel.id);
  if (!S.draft || S.draft.id !== S.sel?.id) loadDraft();
  drawCard();
  win.renders.forEach(f => f());
}
function paintSel() { tbl.querySelectorAll('[data-id]').forEach(el => { const on = +el.dataset.id === S.sel.id; el.classList.toggle('sel', on); el.setAttribute('aria-selected', on); }); tbl.setAttribute('aria-activedescendant', 'pr' + S.sel.id); }
tbl.addEventListener('pointerdown', e => { const rw = e.target.closest('[data-id]'); if (rw) select(projects.find(p => p.id === +rw.dataset.id)); });
tbl.addEventListener('keydown', e => {
  const r = rows(), i = r.indexOf(S.sel);
  if (e.key === 'ArrowDown') { e.preventDefault(); select(r[Math.min(r.length - 1, i + 1)]); } if (e.key === 'ArrowUp') { e.preventDefault(); select(r[Math.max(0, i - 1)]); }
});
function select(p) { if (!p || p === S.sel) return; S.sel = p; loadDraft(); paintSel(); drawCard(); document.getElementById('pr' + p.id)?.scrollIntoView({ block: 'nearest' }); }

// detail card: aubergine name plane joined to a saffron progress band; tabs; fields edit a draft
let tab = 0;
const tabs = K.group({ win, role: 'tabs', name: 'Project sections', H: 32, pad: 20, selFam: 'petrol', sel: 0, regions: [{ label: 'Overview' }, { label: 'Notes' }, { label: 'History' }], onSelect: i => { tab = i; drawPanel(); } });
B.querySelector('.tabs').append(tabs);
const ov = document.createElement('div'); ov.className = 'ov';
ov.innerHTML = `<div class="fg"><label for="pName">Name</label><input class="fld" id="pName"><span class="lb">Owner</span><span class="dd" data-k="owner"></span>
  <span class="lb">Status</span><span class="dd" data-k="status"></span><span class="lb">Priority</span><span class="dd" data-k="priority"></span></div>
  <div class="dsc"><label for="pDesc">Description</label><textarea class="fld" id="pDesc" rows="3"></textarea><span class="nt"></span></div>`;
const fName = ov.querySelector('#pName'), fDesc = ov.querySelector('#pDesc');
const fStat = K.dropdown({ win, name: 'Status', options: Object.keys(STATUS), value: 'In review', W: 200, onChange: v => edit('status', v) });
const fOwn = K.dropdown({ win, name: 'Owner', options: OWNERS, value: 'R. Vitali', W: 200, onChange: v => edit('owner', v) });
const fPri = K.dropdown({ win, name: 'Priority', options: PRIORITY, value: 'High', W: 200, onChange: v => edit('priority', v) });
ov.querySelector('[data-k=status]').append(fStat); ov.querySelector('[data-k=owner]').append(fOwn); ov.querySelector('[data-k=priority]').append(fPri);
const fNotify = K.checkbox({ win, label: 'Notify project owner', checked: true, id: 'pNotify', onChange: v => edit('notify', v) });
ov.querySelector('.nt').append(fNotify);
fName.addEventListener('input', () => edit('name', fName.value)); fDesc.addEventListener('input', () => edit('desc', fDesc.value));
const cancel = K.button({ win, fam: 'ivory', label: 'Cancel', H: 36, W: 120, onClick: () => loadDraft(true) });
const saveB = K.button({ win, fam: 'petrol', label: 'Save changes', H: 36, W: 156, onClick: save });
B.querySelector('.acts').append(cancel, saveB);
function drawPanel() {
  panel.setAttribute('role', 'tabpanel');
  if (tab === 0) { panel.replaceChildren(ov); return; }
  panel.innerHTML = tab === 1 ? `<textarea id="obsNotes" class="notes-ta" aria-label="Notes">${esc(S.sel?.notes || '')}</textarea>`
    : `<ol class="hist">${HISTORY.map(([t, e]) => `<li><span>${t}</span>${esc(e)}</li>`).join('')}</ol>`;
  panel.querySelector('textarea')?.addEventListener('input', e => { if (S.sel) S.sel.notes = e.target.value; });
}
function loadDraft(reverted) { S.draft = S.sel ? { ...S.sel } : null; fillCard(); if (reverted === true) say('Changes discarded.'); }
function dirty() { const d = S.draft, p = S.sel; return d && p && ['name', 'status', 'owner', 'priority', 'desc', 'notify'].some(k => d[k] !== p[k]); }
function edit(k, v) { if (!S.draft) return; S.draft[k] = v; drawActs(); if (k === 'name') B.querySelector('.cn h3').textContent = v || 'Untitled project'; }
function drawActs() { const d = !dirty(); cancel.setDisabled(d); saveB.setDisabled(d); }
function save() { if (!dirty()) return; Object.assign(S.sel, S.draft, { upd: 'Dec 17' }); say(`Saved “${S.sel.name}”.`); loadDraft(); draw(); }
function fillCard() {
  const d = S.draft; if (!d) return;
  B.querySelector('.cn h3').textContent = d.name; B.querySelector('.pv').textContent = d.progress + '%'; B.querySelector('.cp i').style.width = d.progress + '%';
  fName.value = d.name; fDesc.value = d.desc; fStat.setValue(d.status); fOwn.setValue(d.owner); fPri.setValue(d.priority); fNotify.input.checked = d.notify;
  drawActs(); win.renders.forEach(f => f());
}
function drawCard() { fillCard(); drawPanel(); }
function newProject() {
  const p = P_('Untitled project', 'R. Vitali', 'Draft', 'Dec 17', 'Normal', 0, '', ''); projects.unshift(p);
  S.filterOwner = 'Everyone'; S.filterStatus = 'Any status'; fOwner.setValue('Everyone'); fStatus.setValue('Any status'); q.value = ''; S.q = '';
  S.sel = p; tab = 0; tabs.select(0); loadDraft(); draw(); fName.focus(); fName.select(); say('Project created. Name it, then save changes.');
  B.querySelector('.total').textContent = `${projects.length} projects`; win.setSubtitle(`Workspace, ${projects.length} records`);
}
let mt; function say(m) { msgEl.textContent = m; clearTimeout(mt); mt = setTimeout(() => msgEl.textContent = '', 8000); }

window.OBS = { win, draw };
drawSide(); loadDraft(); draw();
}
