// Cromatica optical lab — renderer.
// Units: logical points (pt), y down. Every specimen is drawn by a function (ctx, k) where ctx is
// already scaled to pt and k is device pixels per pt. Model A is a port of the v0.12 height-field
// optics (engineering/v0.12/REVISION_12.md). Model B is the chromatic-plane hypothesis.

// ---------- colour (linear-light sRGB arrays) ----------
const hex2rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);
const toLin = c => c <= .04045 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4;
const toSrgb = c => { c = Math.min(1, Math.max(0, c)); return c <= .0031308 ? 12.92 * c : 1.055 * c ** (1 / 2.4) - .055; };
const lin = h => hex2rgb(h).map(toLin);
const css = (l, a = 1) => `rgba(${l.map(c => Math.round(toSrgb(c) * 255)).join(',')},${a})`;
const hexOf = l => '#' + l.map(c => Math.round(toSrgb(c) * 255).toString(16).padStart(2, '0')).join('').toUpperCase();
function oklab([r, g, b]) {
  const l = Math.cbrt(.4122214708 * r + .5363325363 * g + .0514459929 * b),
    m = Math.cbrt(.2119034982 * r + .6806995451 * g + .1073969566 * b),
    s = Math.cbrt(.0883024619 * r + .2817188376 * g + .6299787005 * b);
  return [.2104542553 * l + .7936177850 * m - .0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + .4505937099 * s, .0259040371 * l + .7827717662 * m - .8086757660 * s];
}
function unoklab([L, a, b]) {
  const l = (L + .3963377774 * a + .2158037573 * b) ** 3, m = (L - .1055613458 * a - .0638541728 * b) ** 3, s = (L - .0894841775 * a - 1.2914855480 * b) ** 3;
  return [4.0767416621 * l - 3.3077115913 * m + .2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - .3413193965 * s, -.0041960863 * l - .7034186147 * m + 1.7076147010 * s].map(c => Math.max(0, c));
}
const mix = (A, B, t) => { const a = oklab(A), b = oklab(B); return unoklab(a.map((v, i) => v + (b[i] - v) * t)); };
const shiftL = (c, d) => { const o = oklab(c); o[0] += d; return unoklab(o); };
const lum = c => .2126 * c[0] + .7152 * c[1] + .0722 * c[2];
const contrast = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); };

// Families. "brief" = START_HERE primitives (v0.12). "orig" = sampled from references/core/01-original.png
// (hover = face colour in the original's hover column; face at lower-left of the face plane, lip in the top-left crescent, shade in the bottom-right crescent);
// ivory sampled from 03-junctions.png. Model B needs all three; model A uses only the face.
const FAM = {
  cinnabar: { name: 'Cinnabar', brief: '#C83210', orig: { face: '#A42314', lip: '#D3391E', shade: '#571008', hover: '#F44C1B' }, label: 'light' },
  petrol: { name: 'Petrol', brief: '#08616D', orig: { face: '#195D6C', lip: '#237F91', shade: '#0C262C', hover: '#4BA6B4' }, label: 'light' },
  saffron: { name: 'Saffron', brief: '#E4A009', orig: { face: '#CD8502', lip: '#E8A606', shade: '#714001', hover: '#FAC105' }, label: 'light', hoverLabel: 'dark' },
  olive: { name: 'Olive', brief: '#52732D', orig: { face: '#3E6528', lip: '#59893F', shade: '#182A10', hover: '#7BAD78' }, label: 'light' },
  aubergine: { name: 'Aubergine', brief: '#74436F', orig: { face: '#623E5B', lip: '#734A6D', shade: '#2C1C2A', hover: '#A27A98' }, label: 'light' },
  ivory: { name: 'Ivory', brief: '#E9DFCA', orig: { face: '#F2E6D5', lip: '#FEF9EF', shade: '#C5B298', hover: '#FEF9EF' }, label: 'dark' },
};
// Lip and shade for the brief palette keep the original's OKLab offsets from its face.
function tokens(fam) {
  const T = FAM[fam], o = T.orig;
  if (P.palette === 'original') return { face: lin(o.face), lip: lin(o.lip), shade: lin(o.shade) };
  const f0 = oklab(lin(o.face)), fb = oklab(lin(T.brief)), off = h => { const x = oklab(lin(h)); return unoklab(fb.map((v, i) => v + x[i] - f0[i])); };
  return { face: lin(T.brief), lip: off(o.lip), shade: off(o.shade) };
}
const INK = '#172C30', FOCUS = '#163E45';
const STATES = ['normal', 'hover', 'pressed', 'focused', 'selected', 'disabled'];

// ---------- parameters ----------
const GEO_PRESETS = {
  original: { oTLx: .62, oTLy: .56, oBRx: .50, oBRy: .48, fTLx: .84, fTLy: .70, fBRx: .96, fBRy: .80 },
  v012: { oTLx: .44, oTLy: .40, oBRx: .44, oBRy: .40, fTLx: .88, fTLy: .74, fBRx: .88, fBRy: .74 },
};
const DEFAULTS = {
  palette: 'original', faceCap: .38,
  ...GEO_PRESETS.original, small: 2.2, iMax: 1.4, jMax: 3.2, pressI: .18, pressJ: .70,
  lip: 1, lipReach: .30, shadeStart: .7, shade: .85, satin: .055, sheen: .08, contact: .35, edge: .30,
  depth: 1, bevel: 1.8, bevelL: .55, bevelD: 0, curve: .16,
  hoverMix: .75, hoverL: .03, pressL: .075, selL: .03, pressInner: .45,
  shA: .32, shBlur: 2.8, shY: 1.7, textSh: .22,
  aRelief: 1, aSpec: 1, aHair: 1,
  seamA: .40, seamS: .33, seamShadow: .30, seamLight: .22,
  focusW: 1.5, focusGap: 1.6, focusInset: 0,
  font: 'Source Sans 3', weight: 600,
};
const P = { ...DEFAULTS };

// ---------- geometry ----------
function geom(W, H, st, compact) {
  let O, i, j;
  if (compact) {
    const r = Math.min(2.6, W / 4, H / 4);
    O = { tl: [r, r], br: [r, r], s: r }; i = Math.min(.8, .045 * H); j = Math.min(1.1, .09 * H);
  } else {
    O = { tl: [Math.min(P.oTLx * H, .30 * W), Math.min(P.oTLy * H, .45 * W)], br: [Math.min(P.oBRx * H, .30 * W), Math.min(P.oBRy * H, .45 * W)], s: Math.min(P.small, W / 4, H / 4) };
    i = Math.min(P.iMax, .045 * H); j = Math.min(P.jMax, .09 * H);
  }
  if (st === 'pressed') { i += P.pressI; j *= P.pressJ; }
  const Wf = W - i - j, Hf = H - i - j;
  const F = compact ? { tl: O.tl, br: O.br, s: O.s } : {
    tl: [Math.min(P.fTLx * Hf, .30 * Wf), Math.min(P.fTLy * Hf, .45 * Wf)],
    br: [Math.min(P.fBRx * Hf, P.faceCap * Wf), Math.min(P.fBRy * Hf, .45 * Wf)], s: Math.min(P.small, Wf / 4, Hf / 4)
  };
  return { outer: { x: 0, y: 0, w: W, h: H, ...O }, face: { x: i, y: i, w: Wf, h: Hf, ...F } };
}
function shapePath(g, grow = 0) {
  const x = g.x - grow, y = g.y - grow, w = g.w + 2 * grow, h = g.h + 2 * grow;
  const tx = Math.max(.01, g.tl[0] + grow), ty = Math.max(.01, g.tl[1] + grow), bx = Math.max(.01, g.br[0] + grow), by = Math.max(.01, g.br[1] + grow), s = Math.max(.01, g.s + grow);
  const p = new Path2D();
  p.moveTo(x + tx, y); p.lineTo(x + w - s, y); p.arc(x + w - s, y + s, s, -Math.PI / 2, 0);
  p.lineTo(x + w, y + h - by); p.ellipse(x + w - bx, y + h - by, bx, by, 0, 0, Math.PI / 2);
  p.lineTo(x + s, y + h); p.arc(x + s, y + h - s, s, Math.PI / 2, Math.PI);
  p.lineTo(x, y + ty); p.ellipse(x + tx, y + ty, tx, ty, 0, Math.PI, 1.5 * Math.PI); p.closePath();
  return p;
}

// ---------- canvas harness ----------
function paint(cv, W, H, m, zoom, fn) {
  const dpr = Math.min(3, window.devicePixelRatio || 1), k = zoom * dpr;
  const pw = Math.ceil((W + 2 * m) * k), ph = Math.ceil((H + 2 * m) * k);
  if (cv.width !== pw || cv.height !== ph) { cv.width = pw; cv.height = ph; }
  cv.style.width = (W + 2 * m) * zoom + 'px'; cv.style.height = (H + 2 * m) * zoom + 'px';
  const c = cv.getContext('2d');
  c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, pw, ph);
  c.setTransform(k, 0, 0, k, m * k, m * k);
  fn(c, k, m);
}
function scratch(c) { // offscreen canvas with the same pixel size and transform
  const o = document.createElement('canvas'); o.width = c.canvas.width; o.height = c.canvas.height;
  const x = o.getContext('2d', { willReadFrequently: true }); x.setTransform(c.getTransform()); return x;
}
function alphaOf(c, draw) { const x = scratch(c); x.fillStyle = '#fff'; draw(x); return x.getImageData(0, 0, x.canvas.width, x.canvas.height).data; }

// ---------- signed distance (Felzenszwalb EDT) ----------
const INF = 1e20;
function edt(mask, w, h, target) { // squared distance from each px to nearest px where mask==target
  const n = Math.max(w, h), f = new Float64Array(n), d = new Float64Array(n), v = new Int32Array(n), z = new Float64Array(n + 1);
  const g = new Float64Array(w * h);
  for (let i = 0; i < w * h; i++) g[i] = mask[i] === target ? 0 : INF;
  const pass = (len) => {
    let k = 0; v[0] = 0; z[0] = -INF; z[1] = INF;
    for (let q = 1; q < len; q++) {
      let s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
      while (s <= z[k]) { k--; s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]); }
      k++; v[k] = q; z[k] = s; z[k + 1] = INF;
    }
    k = 0;
    for (let q = 0; q < len; q++) { while (z[k + 1] < q) k++; d[q] = (q - v[k]) ** 2 + f[v[k]]; }
  };
  for (let x = 0; x < w; x++) { for (let y = 0; y < h; y++) f[y] = g[y * w + x]; pass(h); for (let y = 0; y < h; y++) g[y * w + x] = d[y]; }
  for (let y = 0; y < h; y++) { for (let x = 0; x < w; x++) f[x] = g[y * w + x]; pass(w); for (let x = 0; x < w; x++) g[y * w + x] = d[x]; }
  return g;
}
function signedDist(alpha, w, h, k) { // pt, positive inside; smoothed with 3x3 box (approximates v0.12 sigma .16pt)
  const m = new Uint8Array(w * h); for (let i = 0; i < w * h; i++) m[i] = alpha[i * 4 + 3] >= 128 ? 1 : 0;
  const din = edt(m, w, h, 0), dout = edt(m, w, h, 1), s = new Float32Array(w * h);
  for (let i = 0; i < w * h; i++) s[i] = m[i] ? Math.sqrt(din[i]) - .5 : -(Math.sqrt(dout[i]) - .5);
  const o = new Float32Array(w * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let t = 0, n = 0;
    for (let yy = Math.max(0, y - 1); yy <= Math.min(h - 1, y + 1); yy++) for (let xx = Math.max(0, x - 1); xx <= Math.min(w - 1, x + 1); xx++) { t += s[yy * w + xx]; n++; }
    o[y * w + x] = t / n / k;
  }
  return o;
}

// ---------- model A: v0.12 height-field optics ----------
const A_STATE = {
  normal: { b: 1, R: 1, sh: 1 }, hover: { b: 1.18, R: 1, sh: 1.35 }, pressed: { b: .75, R: -.86, sh: .70 },
  focused: { b: 1, R: 1, sh: 1 }, selected: { b: .90, R: .60, sh: .82 }, disabled: { b: .92, R: .28, sh: .22 }
};
const LV = (() => { const l = [-.48, -.64, .60], n = Math.hypot(...l); return l.map(v => v / n); })();
const QV = (() => { const q = [LV[0], LV[1], LV[2] + 1], n = Math.hypot(...q); return q.map(v => v / n); })();
const sm = t => { t = Math.min(1, Math.max(0, t)); return t * t * (3 - 2 * t); };

// layers: [{draw(ctx) mask, box:{x,y,w,h}, base:lin, kind:'face'|'plinth', st, H}] composited in order; hair: outer draw fn
function rasterA(c, k, layers, hairDraw, Hctl, disabled) {
  const w = c.canvas.width, h = c.canvas.height, T = c.getTransform();
  const out = new Float32Array(w * h * 4); // premultiplied linear rgb + a
  const toPt = (px, py) => [(px + .5 - T.e) / T.a, (py + .5 - T.f) / T.d];
  const b = Math.min(2.8, Math.max(1, .075 * Hctl));
  const spec = [1, .94, .80], neutral = lin('#C8C5B9');
  for (const L of layers) {
    const al = alphaOf(c, L.draw), d = signedDist(al, w, h, k), st = A_STATE[L.st] || A_STATE.normal;
    const face = L.kind === 'face';
    const A = face ? Math.min(2.15, .075 * Hctl) : Math.min(1.1, .040 * Hctl), K = face ? .092 * Hctl : .012 * Hctl;
    const R = (face ? st.R : .55) * P.aRelief, bx = L.box;
    const z = new Float32Array(w * h);
    for (let py = 0; py < h; py++) for (let px = 0; px < w; px++) {
      const i = py * w + px; if (al[i * 4 + 3] === 0 && d[i] < -1) continue;
      const [x, y] = toPt(px, py), u = Math.min(1, Math.max(0, (x - bx.x) / bx.w)), v = Math.min(1, Math.max(0, (y - bx.y) / bx.h));
      const C = (1 - (2 * u - 1) ** 2) * (1 - (2 * v - 1) ** 2);
      z[i] = R * (A + K * C) * sm(d[i] / b);
    }
    const ivory = L.ivory ? 1.13 : 1;
    for (let py = 1; py < h - 1; py++) for (let px = 1; px < w - 1; px++) {
      const i = py * w + px, a = al[i * 4 + 3] / 255; if (a === 0) continue;
      const zx = (z[i + 1] - z[i - 1]) * k / 2, zy = (z[i + w] - z[i - w]) * k / 2;
      const nn = Math.hypot(zx, zy, 1), N = [-zx / nn, -zy / nn, 1 / nn];
      const D = Math.max(0, N[0] * LV[0] + N[1] * LV[1] + N[2] * LV[2]);
      const S = .105 * st.sh * P.aSpec * Math.max(0, N[0] * QV[0] + N[1] * QV[1] + N[2] * QV[2]) ** 18;
      const [x, y] = toPt(px, py), u = Math.min(1, Math.max(0, (x - bx.x) / bx.w)), v = Math.min(1, Math.max(0, (y - bx.y) / bx.h));
      const F = face ? 1.50 - .54 * u - .48 * v : 1.52 - .72 * u - .64 * v;
      let G = st.b * F * (.58 + .70 * D) * ivory; if (!face) G *= .73;
      if (face && L.st === 'pressed') G *= 1 - .42 * Math.exp(-Math.max(d[i], 0) / 1.8);
      for (let ch = 0; ch < 3; ch++) {
        let col = L.base[ch] * G + S * spec[ch];
        if (disabled) col = .25 * col + .75 * neutral[ch];
        out[i * 4 + ch] = out[i * 4 + ch] * (1 - a) + col * a;
      }
      out[i * 4 + 3] = out[i * 4 + 3] * (1 - a) + a;
    }
  }
  if (hairDraw && P.aHair > 0) { // outer hairline: (1+.34*edge*incident)
    const al = alphaOf(c, hairDraw), d = signedDist(al, w, h, k);
    for (let py = 1; py < h - 1; py++) for (let px = 1; px < w - 1; px++) {
      const i = py * w + px; if (al[i * 4 + 3] === 0) continue;
      const dx = (d[i + 1] - d[i - 1]) * k / 2, dy = (d[i + w] - d[i - w]) * k / 2;
      const edge = Math.exp(-(((d[i] - .38) / .38) ** 2)), inc = Math.max(-1, Math.min(1, .60 * dx + .80 * dy));
      const f = 1 + .34 * edge * inc * P.aHair;
      for (let ch = 0; ch < 3; ch++) out[i * 4 + ch] *= f;
    }
  }
  const x = scratch(c), img = x.createImageData(w, h);
  for (let i = 0; i < w * h; i++) {
    const a = out[i * 4 + 3]; if (a <= 0) continue;
    for (let ch = 0; ch < 3; ch++) img.data[i * 4 + ch] = Math.round(toSrgb(out[i * 4 + ch] / a) * 255);
    img.data[i * 4 + 3] = Math.round(a * 255);
  }
  x.putImageData(img, 0, 0);
  c.save(); c.setTransform(1, 0, 0, 1, 0, 0); c.drawImage(x.canvas, 0, 0); c.restore();
}

// ---------- shared pieces ----------
function dropShadow(c, k, path, st) {
  const a = st === 'disabled' ? P.shA * .45 : st === 'pressed' ? P.shA * .6 : P.shA;
  c.save(); c.shadowColor = `rgba(59,48,36,${a})`; c.shadowBlur = P.shBlur * k;
  c.shadowOffsetY = (st === 'pressed' ? P.shY * .45 : P.shY) * k; c.fillStyle = 'rgba(120,100,80,1)'; c.fill(path);
  c.restore();
}
function focusRing(c, g) {
  c.save();
  if (P.focusInset) {
    c.clip(shapePath(g)); c.lineWidth = 2.4; c.strokeStyle = 'rgba(255,253,246,.95)'; c.stroke(shapePath(g, -1.6));
    c.lineWidth = 1.4; c.strokeStyle = FOCUS; c.stroke(shapePath(g, -1.2));
  } else {
    c.lineWidth = P.focusW; c.strokeStyle = FOCUS; c.stroke(shapePath(g, P.focusGap + P.focusW / 2));
  }
  c.restore();
}
function labelDark(fam, st, inactive) { const F = FAM[fam]; if (inactive && fam !== 'ivory') return true; return (st === 'hover' && F.hoverLabel ? F.hoverLabel : F.label) === 'dark'; }
function labelColours(fam, st, inactive) {
  const dark = labelDark(fam, st, inactive);
  if (st === 'disabled') return dark ? 'rgba(23,44,48,.42)' : 'rgba(255,253,246,.78)';
  return dark ? INK : '#FFFDF6';
}
function fontStr(px, weight) { return `${weight || P.weight} ${px}px "${P.font}", "Source Sans 3", Lato, sans-serif`; }
function drawCheck(c, x, y, s, col) {
  c.save(); c.strokeStyle = col; c.lineWidth = Math.max(1.4, s * .16); c.lineCap = 'round'; c.lineJoin = 'round';
  c.beginPath(); c.moveTo(x, y + s * .52); c.lineTo(x + s * .36, y + s * .86); c.lineTo(x + s, y + s * .12); c.stroke(); c.restore();
}
function drawLabel(c, o, g0) {
  if (o.iconFn && !o.label) { const f = g0.face; o.iconFn(c, f.x + f.w / 2, f.y + f.h / 2, labelColours(o.fam, o.st, o.inactive)); return; }
  if (o.iconFn && o.label) { const px = o.fontPx || 14, f = g0.face; c.save(); c.font = fontStr(px); const tw = c.measureText(o.label).width, x0 = f.x + f.w / 2 - (tw + 24) / 2, col = labelColours(o.fam, o.st, o.inactive);
    o.iconFn(c, x0 + 8, f.y + f.h / 2, col); const capH = c.measureText(o.label).actualBoundingBoxAscent || px * .66;
    if (!labelDark(o.fam, o.st, o.inactive) && o.st !== 'disabled' && P.textSh > 0) { c.shadowColor = `rgba(0,0,0,${P.textSh})`; c.shadowBlur = .9; c.shadowOffsetY = .5; }
    c.fillStyle = col; c.textBaseline = 'alphabetic'; c.fillText(o.label, x0 + 24, f.y + f.h / 2 + capH / 2 - .3); c.restore(); return; }
  if (!o.label) return;
  const px = o.fontPx || Math.max(13, Math.round(o.H * .37 * 2) / 2);
  c.save(); c.font = fontStr(px); c.textBaseline = 'alphabetic'; c.textAlign = 'center';
  const col = labelColours(o.fam, o.st, o.inactive), f = g0.face, cx = f.x + f.w / 2;
  const m = c.measureText(o.label), capH = (m.actualBoundingBoxAscent || px * .66);
  const cy = f.y + f.h / 2 + capH / 2 - px * .02;
  let tx = cx;
  if (o.st === 'selected' || o.check) { const s = px * .62, gap = px * .32, tw = m.width + s + gap; tx = cx - tw / 2 + s + gap + m.width / 2; drawCheck(c, cx - tw / 2, cy - capH * .95, s, col); }
  if (!labelDark(o.fam, o.st, o.inactive) && o.st !== 'disabled' && P.textSh > 0) { c.shadowColor = `rgba(0,0,0,${P.textSh})`; c.shadowBlur = .9; c.shadowOffsetY = .5; }
  c.fillStyle = col; c.fillText(o.label, tx, cy); c.restore();
}

// ---------- model B: chromatic planes ----------
const INACTIVE_N = lin('#DDD9CF'); window.INACT_NEUTRAL = false;
function tonesB(fam, st, inactive) {
  let { face, lip, shade } = tokens(fam);
  const dL = { hover: P.hoverL, pressed: -P.pressL, selected: -P.selL }[st] || 0;
  if (st === 'hover') face = mix(face, lin(FAM[fam].orig.hover), P.hoverMix);
  face = shiftL(face, dL); lip = shiftL(lip, dL * .8); shade = shiftL(shade, dL * .6);
  lip = mix(face, lip, Math.min(1, P.lip * (st === 'hover' ? 1.12 : 1))); shade = mix(face, shade, P.shade);
  if (st === 'disabled') { const n = lin('#D6D1C4'); [face, lip, shade] = [face, lip, shade].map(c => mix(c, n, .66)); }
  else if (inactive && fam !== 'ivory') { const k = window.INACT_NEUTRAL ? [.66, .66, .55] : [.5, .5, .42]; [face, lip, shade] = [face, lip, shade].map((c, i) => mix(c, INACTIVE_N, k[i])); }
  return { face, lip, shade };
}
function drawB(c, k, o, g) {
  const O = shapePath(g.outer), F = shapePath(g.face), { face, lip, shade } = tonesB(o.fam, o.st, o.inactive), W = o.W, H = o.H;
  c.save(); c.clip(O);
  // plinth: lit lip at top-left, shaded plinth at bottom-right
  c.save(); c.scale(W, H);
  const gp = c.createLinearGradient(0, 0, .5, 1); // leans vertical: the bottom edge is always the shaded side
  gp.addColorStop(0, css(lip)); gp.addColorStop(P.lipReach, css(mix(lip, face, .55))); gp.addColorStop(P.shadeStart, css(mix(face, shade, .55))); gp.addColorStop(1, css(shade));
  c.fillStyle = gp; c.fillRect(0, 0, 1, 1); c.restore();
  // face, raised over the plinth by a soft contact shadow (or recessed when pressed)
  const gf = c.createLinearGradient(g.face.x, g.face.y, g.face.x + W * .9, g.face.y + H * .55);
  gf.addColorStop(0, css(shiftL(face, P.satin * .6))); gf.addColorStop(1, css(shiftL(face, -P.satin)));
  const D = P.depth, pressed = o.st === 'pressed';
  c.save();
  if (!pressed && P.contact > 0) { c.shadowColor = css(mix(face, shade, .7), Math.min(1, P.contact * D)); c.shadowBlur = 1.2 * D * k; c.shadowOffsetX = .7 * D * k; c.shadowOffsetY = .9 * D * k; }
  c.fillStyle = gf; c.fill(F); c.restore();
  // convex curvature across the face: light gathers at the top, falls away at the bottom (inverted when pressed)
  if (P.curve > 0 && D > 0) {
    c.save(); c.clip(F); const fy = g.face.y, fh = g.face.h, a = P.curve * D, gc = c.createLinearGradient(0, fy, 0, fy + fh);
    if (!pressed) { gc.addColorStop(0, `rgba(255,248,232,${a})`); gc.addColorStop(.42, 'rgba(255,248,232,0)'); gc.addColorStop(.55, css(shade, 0)); gc.addColorStop(1, css(shade, Math.min(1, a * (o.fam === 'ivory' ? 1.4 : 1.6)))); }
    else { gc.addColorStop(0, `rgba(0,0,0,${a * .9})`); gc.addColorStop(.5, 'rgba(0,0,0,0)'); gc.addColorStop(1, `rgba(255,248,232,${a * .5})`); }
    c.fillStyle = gc; c.fill(F); c.restore();
  }
  // bevel band: rounded face edges, lit along top-left and shaded along bottom-right (swapped when pressed)
  if (P.bevel > 0 && D > 0 && o.st !== 'disabled') {
    const band = (col, alpha, sx, soft = 1) => {
      c.save(); c.clip(F); const ring = new Path2D(); ring.rect(-W, -H, W * 3, H * 3); ring.addPath(F);
      c.shadowColor = css(col, Math.min(1, alpha)); c.shadowBlur = P.bevel * soft * k; c.shadowOffsetX = sx * P.bevel * .45 * k; c.shadowOffsetY = sx * P.bevel * .55 * k;
      c.fillStyle = '#000'; c.fill(ring, 'evenodd'); c.restore();
    };
    const hi = mix(lip, [1, .97, .9], .35), lo = mix(face, shade, .55);
    if (!pressed) { band(hi, P.bevelL * D, 1); if (P.bevelD > 0) band(lo, P.bevelD * D, -1, 2.4); }
    else { band(hi, P.bevelL * D * .35, -1); }
  }
  if (o.st === 'pressed' && P.pressInner > 0) { // inner occlusion along the top-left of the recessed face
    c.save(); c.clip(F); const ring = new Path2D(); ring.rect(-W, -H, W * 3, H * 3); ring.addPath(F);
    c.shadowColor = css(shiftL(shade, -.1), P.pressInner); c.shadowBlur = 2.2 * k; c.shadowOffsetX = .6 * k; c.shadowOffsetY = 1 * k;
    c.fillStyle = '#000'; c.fill(ring, 'evenodd'); c.restore();
  }
  if (P.edge > 0 && o.st !== 'disabled') { // soft directional edge light on the outer rim
    const ge = c.createLinearGradient(0, 0, W * .55, H * .9);
    ge.addColorStop(0, `rgba(255,246,226,${P.edge})`); ge.addColorStop(1, 'rgba(255,246,226,0)');
    c.lineWidth = 1.1; c.strokeStyle = ge; c.stroke(O);
  }
  c.restore();
}


// ---------- model C: one continuous surface, same gradient as the colour planes ----------
// top = mix(face, lip, .6) → face at 55% → bottom = mix(face, shade, .3); a 1pt inset light on the upper edge,
// a 1pt inset shade on the lower edge, the drop shadow and nothing else. No face/plinth boundary.
function insetBand(c, O, dy, colour) {
  c.save(); c.clip(O); c.translate(0, dy);
  const ring = new Path2D(); ring.rect(-500, -500, 2000, 2000); ring.addPath(O);
  c.fillStyle = colour; c.fill(ring, 'evenodd'); c.restore();
}
function planeGradient(c, y0, y1, t, pressed) {
  const g = c.createLinearGradient(0, y0, 0, y1), top = mix(t.face, t.lip, .6), bot = mix(t.face, t.shade, .3);
  if (pressed) { g.addColorStop(0, css(mix(t.face, t.shade, .38))); g.addColorStop(.45, css(t.face)); g.addColorStop(1, css(mix(t.face, t.lip, .25))); }
  else { g.addColorStop(0, css(top)); g.addColorStop(.55, css(t.face)); g.addColorStop(1, css(bot)); }
  return g;
}
function drawC(c, k, o, g) {
  const O = shapePath(g.outer), t = tonesB(o.fam, o.st, o.inactive), H = o.H, pressed = o.st === 'pressed';
  c.save(); c.fillStyle = planeGradient(c, 0, H, t, pressed); c.fill(O); c.restore();
  if (o.st !== 'disabled' && !o.inactive) {
    if (pressed) { // recessed: soft occlusion falling from the top edge
      c.save(); c.clip(O); const ring = new Path2D(); ring.rect(-500, -500, 2000, 2000); ring.addPath(O);
      c.shadowColor = css(mix(t.face, t.shade, .8), .55); c.shadowBlur = 2.4 * k; c.shadowOffsetY = 1.1 * k; c.fillStyle = '#000'; c.fill(ring, 'evenodd'); c.restore();
    } else insetBand(c, O, 1, `rgba(255,246,226,${o.fam === 'ivory' ? .7 : .26})`);
    insetBand(c, O, -1, `rgba(0,0,0,${pressed ? .06 : o.fam === 'ivory' ? .1 : .18})`);
  } else insetBand(c, O, -1, 'rgba(0,0,0,.06)');
}

// ---------- button (both models) ----------
// o: {W,H,fam,st,label,model,compact,focus,check,fontPx,noShadow}
function drawButton(c, k, o) {
  const g = geom(o.W, o.H, o.st, o.compact), g0 = geom(o.W, o.H, 'normal', o.compact), O = shapePath(g.outer);
  if (!o.noShadow) dropShadow(c, k, O, o.st);
  if (o.model === 'A') {
    const base = tokens(o.fam).face, F = shapePath(g.face);
    rasterA(c, k, [
      { draw: x => x.fill(O), box: g.outer, base, kind: 'plinth', st: o.st, ivory: o.fam === 'ivory' },
      { draw: x => { x.clip(O); x.fill(F); }, box: g.face, base, kind: 'face', st: o.st, ivory: o.fam === 'ivory' },
    ], x => x.fill(O), o.H, o.st === 'disabled');
  } else if (o.model === 'C') drawC(c, k, o, g); else drawB(c, k, o, g);
  if (o.focus || o.st === 'focused') focusRing(c, g.outer);
  drawLabel(c, o, g0);
}

// ---------- junction groups ----------
// A group is one silhouette partitioned exactly once by S-seams. seams: x positions (pt) of seam centres.
function seamPts(m, H) { const a = Math.min(P.seamA * H, 18), cc = P.seamS; return [[m + a, 0], [m + a, H * cc], [m - a, H * (1 - cc)], [m - a, H]]; }
function seamX(m, H, y) { // x of the seam at height y (numeric on the cubic)
  const [p0, p1, p2, p3] = seamPts(m, H); let lo = 0, hi = 1;
  const bz = (t, i) => (1 - t) ** 3 * p0[i] + 3 * (1 - t) ** 2 * t * p1[i] + 3 * (1 - t) * t * t * p2[i] + t ** 3 * p3[i];
  for (let n = 0; n < 30; n++) { const t = (lo + hi) / 2; if (bz(t, 1) < y) lo = t; else hi = t; }
  return bz((lo + hi) / 2, 0);
}
function regionPath(seams, idx, W, H) {
  const p = new Path2D(), L = idx > 0 ? seamPts(seams[idx - 1], H) : null, R = idx < seams.length ? seamPts(seams[idx], H) : null;
  if (L) p.moveTo(L[0][0], -1); else p.moveTo(-50, -1);
  if (R) { p.lineTo(R[0][0], -1); p.lineTo(...R[0]); p.bezierCurveTo(...R[1], ...R[2], ...R[3]); p.lineTo(R[3][0], H + 1); } else { p.lineTo(W + 50, -1); p.lineTo(W + 50, H + 1); }
  if (L) { p.lineTo(L[3][0], H + 1); p.lineTo(...L[3]); p.bezierCurveTo(...L[2], ...L[1], ...L[0]); } else p.lineTo(-50, H + 1);
  p.closePath(); return p;
}
function seamStroke(m, H) { const p = new Path2D(), s = seamPts(m, H); p.moveTo(...s[0]); p.bezierCurveTo(...s[1], ...s[2], ...s[3]); return p; }
function hitRegion(seams, W, H, x, y) { let i = 0; for (const m of seams) if (x >= seamX(m, H, y)) i++; return i; }

// regions: [{fam, st, label, icon, align:'left'|'center', pad}] ; o: {W,H,model,seams,focusIdx}
function drawGroup(c, k, o) {
  const g = geom(o.W, o.H, 'normal'), Og = shapePath(g.outer), W = o.W, H = o.H, n = o.regions.length;
  dropShadow(c, k, Og, 'normal');
  const paths = o.regions.map((_, i) => regionPath(o.seams, i, W, H));
  if (o.model === 'A') {
    rasterA(c, k, o.regions.map((r, i) => ({
      draw: x => { x.clip(Og); x.fill(paths[i]); }, box: g.outer, base: tokens(r.fam).face, kind: 'face', st: r.st || 'normal', ivory: r.fam === 'ivory'
    })), x => x.fill(Og), H, false);
  } else {
    c.save(); c.clip(Og);
    // draw neutral planes first, chromatic planes over them so they cast onto the seam
    const order = o.regions.map((r, i) => i).sort((a, b) => (o.regions[a].fam === 'ivory' ? 0 : 1) - (o.regions[b].fam === 'ivory' ? 0 : 1));
    for (const i of order) {
      const r = o.regions[i], st = r.st || 'normal', { face, lip, shade } = tonesB(r.fam, st, o.inactive);
      const gf = planeGradient(c, 0, H, { face, lip, shade }, st === 'pressed');
      c.save();
      if (r.fam !== 'ivory' && P.seamShadow > 0) { c.shadowColor = css(shiftL(shade, -.1), P.seamShadow); c.shadowBlur = 1.4 * k; c.shadowOffsetX = (i < n / 2 ? .6 : -.6) * k; c.shadowOffsetY = .4 * k; }
      c.fillStyle = gf; c.fill(paths[i]); c.restore();
      if (st === 'pressed') {
        c.save(); c.clip(paths[i]); const ring = new Path2D(); ring.rect(-W, -H, W * 3, H * 3); ring.addPath(paths[i]); ring.addPath(Og);
        c.shadowColor = `rgba(40,30,20,${P.pressInner * .8})`; c.shadowBlur = 2 * k; c.shadowOffsetY = .9 * k; c.fillStyle = '#000'; c.fill(ring, 'evenodd'); c.restore();
      }
      if (r.fam !== 'ivory' && P.seamLight > 0 && !o.inactive) { // light catching the chromatic plane's leading edge
        c.save(); c.clip(paths[i]); c.lineWidth = 1.2; c.strokeStyle = `rgba(255,246,226,${P.seamLight})`;
        if (i > 0) c.stroke(seamStroke(o.seams[i - 1], H)); if (i < n - 1) c.stroke(seamStroke(o.seams[i], H)); c.restore();
      }
    }
    // a fine joint where two neutral planes meet
    o.regions.forEach((r, i) => { if (i < n - 1 && r.fam === 'ivory' && o.regions[i + 1].fam === 'ivory') {
      c.save(); c.lineWidth = .8; c.strokeStyle = 'rgba(120,100,70,.28)'; c.stroke(seamStroke(o.seams[i], H));
      c.translate(.8, 0); c.strokeStyle = 'rgba(255,252,244,.8)'; c.stroke(seamStroke(o.seams[i], H)); c.restore(); } });
    // group edge light and a quiet lower plinth line
    const ge = c.createLinearGradient(0, 0, W * .3, H);
    ge.addColorStop(0, `rgba(255,250,238,${P.edge * 1.3})`); ge.addColorStop(1, 'rgba(255,250,238,0)');
    c.restore();
    if (!o.inactive) insetBand(c, Og, 1, 'rgba(255,246,226,.4)');
    insetBand(c, Og, -1, `rgba(0,0,0,${o.inactive ? .06 : .14})`);
  }
  // focus: inset ring inside the focused region so it is never clipped
  if (o.focusIdx != null && o.focusIdx >= 0) {
    c.save(); c.clip(Og); c.clip(paths[o.focusIdx]); c.lineWidth = 3; c.strokeStyle = FOCUS; c.stroke(paths[o.focusIdx]); c.stroke(Og);
    c.lineWidth = 1.2; c.strokeStyle = 'rgba(255,253,246,.9)'; c.translate(0, 0); c.restore();
  }
  // labels
  o.regions.forEach((r, i) => {
    const st = r.st || 'normal', x0 = i > 0 ? o.seams[i - 1] : 0, x1 = i < n - 1 ? o.seams[i] : W;
    const cx = r.align === 'left' ? x0 + (r.pad || 12) : (x0 + x1) / 2;
    c.save(); c.fillStyle = labelColours(r.fam, st, o.inactive);
    if (r.iconFn) {
      const lw = r.label ? (c.font = fontStr(o.fontPx || 13, r.weight || (r.fam === 'ivory' ? 400 : P.weight)), c.measureText(r.label).width) : 0;
      const ix = r.label ? (r.align === 'left' ? cx + 8 : cx - (lw + 22) / 2 + 8) : cx;
      r.iconFn(c, ix, H / 2, c.fillStyle);
      if (r.label) { c.textAlign = 'left'; const m = c.measureText(r.label), capH = m.actualBoundingBoxAscent || 9;
        if (!labelDark(r.fam, st, o.inactive) && P.textSh > 0) { c.shadowColor = `rgba(0,0,0,${P.textSh})`; c.shadowBlur = .9; c.shadowOffsetY = .5; }
        c.fillText(r.label, ix + 14, H / 2 + capH / 2 - .3); }
    } else if (r.icon === 'chevron') {
      const s = H * .16, cy = H / 2 + (r.open ? s * .5 : -s * .5); c.strokeStyle = c.fillStyle; c.lineWidth = 1.7; c.lineCap = 'round'; c.lineJoin = 'round';
      c.beginPath(); c.moveTo(cx - s, cy - (r.open ? 0 : 0)); c.lineTo(cx, cy + (r.open ? -s : s)); c.lineTo(cx + s, cy); c.stroke();
    } else if (r.label) {
      const px = o.fontPx || 13; c.font = fontStr(px, r.weight || (r.fam === 'ivory' ? 400 : P.weight)); c.textAlign = r.align === 'left' ? 'left' : 'center';
      const m = c.measureText(r.label), capH = m.actualBoundingBoxAscent || px * .66;
      if (!labelDark(r.fam, st, o.inactive) && P.textSh > 0) { c.shadowColor = `rgba(0,0,0,${P.textSh})`; c.shadowBlur = .9; c.shadowOffsetY = .5; }
      c.fillText(r.label, cx, H / 2 + capH / 2 - .3);
    }
    c.restore();
  });
}

// ---------- flat pieces: slider track, menu tokens ----------
function drawTrack(c, k, W, val) {
  const H = 6, y = 0; const p = new Path2D(); p.roundRect(0, y, W, H, 3);
  c.save(); c.fillStyle = '#D9D2C2'; c.fill(p); c.clip(p);
  c.shadowColor = 'rgba(60,45,30,.35)'; c.shadowBlur = 1.5 * k; c.shadowOffsetY = .8 * k;
  const ring = new Path2D(); ring.rect(-10, -10, W + 20, H + 20); ring.addPath(p); c.fillStyle = '#000'; c.fill(ring, 'evenodd'); c.restore();
  const f = new Path2D(); f.roundRect(0, y, Math.max(6, W * val), H, 3); const t = tonesB('petrol', 'normal');
  const gr = c.createLinearGradient(0, 0, 0, H); gr.addColorStop(0, css(t.lip)); gr.addColorStop(1, css(t.face)); c.fillStyle = gr; c.fill(f);
}
