// Ліпить моделі з гладких об'ємів (SDF) і перетворює на сітку. node sculpt.js вихід [id...]
'use strict';
const fs = require('fs');
const hex = h => [0, 2, 4].map(i => parseInt(h.substr(i, 2), 16) / 255);
let P, S, EY, W = []; // фігури, поточний матеріал, очі
const col = c => typeof c === 'string' ? hex(c) : c;
function add(t, a, c, o = {}) {
  const p = { t, a, c: col(c), k: o.k ?? .05, m: !!o.m, op: o.op || '+', f: o.f ?? S.f, r: o.r ?? S.r, g: o.g ?? 0, e: o.e || 0, R: null, w: o.w || 0 };
  if (o.rot) { // обернена матриця повороту XYZ, градуси
    const [x, y, z] = o.rot.map(v => v * Math.PI / 180), [a1, b1, c1, d, e, f] = [Math.cos(x), Math.sin(x), Math.cos(y), Math.sin(y), Math.cos(z), Math.sin(z)];
    const M = [[c1 * e, -c1 * f, d], [a1 * f + b1 * d * e, a1 * e - b1 * d * f, -b1 * c1], [b1 * f - a1 * d * e, b1 * e + a1 * d * f, a1 * c1]];
    p.R = [M[0][0], M[1][0], M[2][0], M[0][1], M[1][1], M[2][1], M[0][2], M[1][2], M[2][2]];
  }
  // межі для швидкого пропуску
  let c0, rad;
  if (t === 'C') { c0 = [(a[0] + a[3]) / 2, (a[1] + a[4]) / 2, (a[2] + a[5]) / 2]; rad = Math.hypot(a[0] - a[3], a[1] - a[4], a[2] - a[5]) / 2 + Math.max(a[6], a[7]); }
  else { c0 = a.slice(0, 3); rad = t === 'T' ? a[3] + a[4] : t === 'L' ? a[3] : Math.hypot(a[3], a[4], a[5]) * (t === 'E' ? .99 : 1) + (t === 'B' ? a[6] : 0); if (t === 'E') rad = Math.max(a[3], a[4], a[5]); }
  p.c0 = c0; p.rad = rad; P.push(p); return p;
}
const E = (x, y, z, a, b, c, q, o) => add('E', [x, y, z, a, b, c], q, o), E2 = (x, y, z, a, b, c, q, o) => E(x, y, z, a, b, c, q, { ...o, m: 1 });
const C = (x, y, z, u, v, w, r, s, q, o) => add('C', [x, y, z, u, v, w, r, s], q, o), C2 = (x, y, z, u, v, w, r, s, q, o) => C(x, y, z, u, v, w, r, s, q, { ...o, m: 1 });
const B = (x, y, z, a, b, c, r, q, o) => add('B', [x, y, z, a, b, c, r], q, o), B2 = (x, y, z, a, b, c, r, q, o) => B(x, y, z, a, b, c, r, q, { ...o, m: 1 });
const T = (x, y, z, R, r, q, o) => add('T', [x, y, z, R, r], q, o), T2 = (x, y, z, R, r, q, o) => T(x, y, z, R, r, q, { ...o, m: 1 });
const cut = { op: '-', k: .03 }, paint = { op: 'p', k: .02 };
// око: заглибина, яблуко, верхня й нижня повіки. o.open 0..1, o.tilt нахил брови (+ зле)
function eye(x, y, z, r, lid, o = {}) {
  const one = o.one ? {} : { m: 1 };
  if (o.socket) E(x, y, z + r * .2, r * 1.5, r * 1.4, r * 1.1, o.socket, { ...one, op: 'p', k: r * .8 });
  EY.push([x, y, z, r, !o.one]);
  if (lid) {
    add('L', [x, y, z, r * 1.16, r * (.15 + .85 * (o.open ?? .55)), 1], lid, { ...one, k: .012, rot: [o.back ?? -12, 0, o.tilt ?? 0] });
    add('L', [x, y, z, r * 1.14, r * (o.low ?? .62), -1], lid, { ...one, k: .012, rot: [8, 0, (o.tilt ?? 0) * .3] });
  }
}
// волосина: тонка трубочка повз об'єми, бо для сітки вона затонка. mid відхиляє середину вниз
const hair = (a, b, r, c, o = {}) => { for (const s of o.one ? [1] : [1, -1]) W.push([[a[0] * s, a[1], a[2]], [b[0] * s, b[1], b[2]], r, col(c), o.mid ?? .02, o.tip ?? .1]); };
function hairs(F, I) {
  const f = [...F], ix = [...I]; let n = F.length / 14;
  for (const [a, b, r, c, mid, tip] of W) { const K = 6;
    for (let i = 0; i <= K; i++) { const t = i / K, p = a.map((v, j) => v + (b[j] - v) * t + (j === 1 ? mid * 4 * t * (1 - t) : 0)), q = r * (1 + (tip - 1) * t); for (let k = 0; k < 4; k++) { const an = k * Math.PI / 2, d = b.map((v, j) => v - a[j]), l = Math.hypot(...d), u = [d[2] / l, 0, -d[0] / l], m = Math.hypot(u[0], u[2]) || 1, ux = [u[0] / m || (m === 1 && !u[0] && !u[2] ? 1 : 0), 0, u[2] / m], uy = [d[1] / l * ux[2], (d[2] * ux[0] - d[0] * ux[2]) / l, -d[1] / l * ux[0]], nn = [0, 1, 2].map(j => ux[j] * Math.cos(an) + uy[j] * Math.sin(an)); f.push(p[0] + nn[0] * q, p[1] + nn[1] * q, p[2] + nn[2] * q, ...nn, ...c, .5, 0, 0, 9, 9); } }
    for (let i = 0; i < K; i++) for (let k = 0; k < 4; k++) { const A = n + i * 4 + k, B = n + i * 4 + (k + 1) % 4; ix.push(A, B, A + 4, B, B + 4, A + 4, A, A + 4, B, B, A + 4, B + 4); } n += (K + 1) * 4; }
  return [new Float32Array(f), new Uint32Array(ix)];
}
const N3 = (() => { const h = (x, y, z) => { let n = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(z, 2147483647 & 1274126177); n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967295; };
  return (x, y, z) => { const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z); let a = x - i, b = y - j, c = z - k; a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b); c = c * c * (3 - 2 * c);
    const l = (p, q, t) => p + (q - p) * t; return l(l(l(h(i, j, k), h(i + 1, j, k), a), l(h(i, j + 1, k), h(i + 1, j + 1, k), a), b), l(l(h(i, j, k + 1), h(i + 1, j, k + 1), a), l(h(i, j + 1, k + 1), h(i + 1, j + 1, k + 1), a), b), c) * 2 - 1; }; })();
function dist(p, x, y, z) {
  const a = p.a; if (p.m && x < 0) x = -x;
  if (p.t === 'C') {
    const bx = a[3] - a[0], by = a[4] - a[1], bz = a[5] - a[2], px = x - a[0], py = y - a[1], pz = z - a[2];
    let h = (px * bx + py * by + pz * bz) / (bx * bx + by * by + bz * bz + 1e-12); h = h < 0 ? 0 : h > 1 ? 1 : h;
    return Math.hypot(px - bx * h, py - by * h, pz - bz * h) - (a[6] + (a[7] - a[6]) * h);
  }
  x -= a[0]; y -= a[1]; z -= a[2];
  if (p.R) { const R = p.R, u = R[0] * x + R[1] * y + R[2] * z, v = R[3] * x + R[4] * y + R[5] * z; z = R[6] * x + R[7] * y + R[8] * z; x = u; y = v; }
  if (p.t === 'E') { const k0 = Math.hypot(x / a[3], y / a[4], z / a[5]), k1 = Math.hypot(x / (a[3] * a[3]), y / (a[4] * a[4]), z / (a[5] * a[5])); return k1 < 1e-9 ? -Math.min(a[3], a[4], a[5]) : k0 * (k0 - 1) / k1; }
  if (p.t === 'B') { const u = Math.abs(x) - a[3], v = Math.abs(y) - a[4], w = Math.abs(z) - a[5]; return Math.hypot(Math.max(u, 0), Math.max(v, 0), Math.max(w, 0)) + Math.min(Math.max(u, v, w), 0) - a[6]; }
  if (p.t === 'T') { let R = a[3]; if (p.w) R += Math.sin(Math.atan2(z, x) * p.w) * a[4] * .35; return Math.hypot(Math.hypot(x, z) - R, y) - a[4]; }
  return Math.max(Math.hypot(x, y, z) - a[3], a[5] > 0 ? a[4] - y : y + a[4]); // L: частина кулі над або під площиною
}
let disp = null, tint = null, act = null;
const out = { c: [0, 0, 0], f: 0, r: 0, g: 0, e: 0 };
function field(x, y, z, full) {
  let d = 1e3; const L = act || P;
  for (let i = 0; i < L.length; i++) {
    const p = L[i]; if (p.op === 'p' && !full) continue;
    const q = dist(p, x, y, z), k = p.k; let h;
    if (p.op === '+') {
      if (q > d + k) continue;
      h = q < d - k ? 1 : .5 + .5 * (d - q) / k;
      if (h >= 1) d = q; else { const n = d + (q - d) * h - k * h * (1 - h); d = n; }
    } else if (p.op === '-') {
      if (-q < d - k) continue;
      h = -q > d + k ? 1 : .5 + .5 * (d + q) / -k; h = h < 0 ? 0 : h > 1 ? 1 : h; h = .5 - .5 * (d + q) / k; h = h < 0 ? 0 : h > 1 ? 1 : h;
      d = d + (-q - d) * h + k * h * (1 - h);
    } else { h = .5 - .5 * q / k; h = h < 0 ? 0 : h > 1 ? 1 : h; h = h * h * (3 - 2 * h); }
    if (full && h > 0) {
      if (p.op === '+' && k > .02) { h = (h - .5) * 1.8 + .5; h = h < 0 ? 0 : h > 1 ? 1 : h; }
      const o = out; for (let j = 0; j < 3; j++) o.c[j] += (p.c[j] - o.c[j]) * h;
      if (p.op !== 'p' || p.pf) { o.f += (p.f - o.f) * h; o.r += (p.r - o.r) * h; o.g += (p.g - o.g) * h; o.e += (p.e - o.e) * h; }
    }
  }
  if (disp && d < .06) d += disp(x, y, z);
  return d;
}
function build(cell) { // surface nets по блоках
  let lo = [9, 9, 9], hi = [-9, -9, -9];
  for (const p of P) if (p.op === '+') for (const s of p.m ? [1, -1] : [1]) for (let i = 0; i < 3; i++) { const c = p.c0[i] * (i ? 1 : s); lo[i] = Math.min(lo[i], c - p.rad - .03); hi[i] = Math.max(hi[i], c + p.rad + .03); }
  const BL = 8, n = lo.map((l, i) => Math.ceil((hi[i] - l) / cell / BL) * BL + 1), [nx, ny, nz] = n, G = new Float32Array(nx * ny * nz).fill(1), id = (i, j, k) => i + nx * (j + ny * k);
  const R = BL * cell * .87;
  for (let bk = 0; bk < nz - 1; bk += BL) for (let bj = 0; bj < ny - 1; bj += BL) for (let bi = 0; bi < nx - 1; bi += BL) {
    const cx = lo[0] + (bi + BL / 2) * cell, cy = lo[1] + (bj + BL / 2) * cell, cz = lo[2] + (bk + BL / 2) * cell;
    act = P.filter(p => { const x = p.m ? Math.abs(cx) : cx; let q = Math.hypot(x - p.c0[0], cy - p.c0[1], cz - p.c0[2]) - p.rad; if (p.m) q = Math.min(q, Math.hypot(-x - p.c0[0], cy - p.c0[1], cz - p.c0[2]) - p.rad); return q < R + p.k + .08; });
    if (!act.length) continue;
    const d = field(cx, cy, cz, false); if (Math.abs(d) > R * 2.2 + .05) { if (d < 0) for (let k = bk; k <= bk + BL; k++) for (let j = bj; j <= bj + BL; j++) for (let i = bi; i <= bi + BL; i++) if (G[id(i, j, k)] === 1) G[id(i, j, k)] = -1; continue; }
    for (let k = bk; k <= bk + BL; k++) for (let j = bj; j <= bj + BL; j++) for (let i = bi; i <= bi + BL; i++) G[id(i, j, k)] = field(lo[0] + i * cell, lo[1] + j * cell, lo[2] + k * cell, false);
  }
  act = null;
  const V = [], I = [], M = new Int32Array(nx * ny * nz).fill(-1);
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
    let m = 0, sx = 0, sy = 0, sz = 0, c = 0; const g = [];
    for (let q = 0; q < 8; q++) { g[q] = G[id(i + (q & 1), j + (q >> 1 & 1), k + (q >> 2))]; if (g[q] < 0) m |= 1 << q; }
    if (m === 0 || m === 255) continue;
    for (let a = 0; a < 8; a++) for (const b of [1, 2, 4]) if (!(a & b)) { const u = g[a], v = g[a | b]; if ((u < 0) !== (v < 0)) { const t = u / (u - v); sx += (a & 1) + (b === 1 ? t : 0); sy += (a >> 1 & 1) + (b === 2 ? t : 0); sz += (a >> 2) + (b === 4 ? t : 0); c++; } }
    M[id(i, j, k)] = V.length; V.push([lo[0] + (i + sx / c) * cell, lo[1] + (j + sy / c) * cell, lo[2] + (k + sz / c) * cell]);
  }
  for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) {
    const s = G[id(i, j, k)] < 0, quad = (a, b, c, d, f) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; f ? I.push(a, b, c, a, c, d) : I.push(a, c, b, a, d, c); };
    if (s !== G[id(i + 1, j, k)] < 0) quad(M[id(i, j - 1, k - 1)], M[id(i, j, k - 1)], M[id(i, j, k)], M[id(i, j - 1, k)], !s);
    if (s !== G[id(i, j + 1, k)] < 0) quad(M[id(i - 1, j, k - 1)], M[id(i, j, k - 1)], M[id(i, j, k)], M[id(i - 1, j, k)], s);
    if (s !== G[id(i, j, k + 1)] < 0) quad(M[id(i - 1, j - 1, k)], M[id(i, j - 1, k)], M[id(i, j, k)], M[id(i - 1, j, k)], !s);
  }
  const F = new Float32Array(V.length * 14), e = cell * .6;
  V.forEach((v, i) => {
    let [x, y, z] = v; act = P.filter(p => dist(p, x, y, z) < p.k + .12 || p.op === '-');
    for (let q = 0; q < 2; q++) { // притягнути вершину до поверхні
      const d = field(x, y, z), gx = field(x + e, y, z) - field(x - e, y, z), gy = field(x, y + e, z) - field(x, y - e, z), gz = field(x, y, z + e) - field(x, y, z - e), l = Math.hypot(gx, gy, gz) || 1;
      if (q === 0) { const w = Math.max(-cell * .5, Math.min(cell * .5, d)); x -= gx / l * w; y -= gy / l * w; z -= gz / l * w; } else v = [gx / l, gy / l, gz / l];
    }
    Object.assign(out, { c: [.5, .5, .5], f: 0, r: .8, g: 0, e: 0 }); field(x, y, z, true);
    if (tint && out.e < .5) tint(x, y, z, out);
    let ao = 0; act = null; for (let q = 1; q < 5; q++) { const h = q * cell * 2.6; ao += Math.max(0, h - field(x + v[0] * h, y + v[1] * h, z + v[2] * h)) / h * [0, .4, .3, .2, .1][q]; }
    ao = Math.max(.25, 1 - ao * .95);
    let b = null, bd = 9; for (const q of EY) { const sg = q[4] && x < 0 ? -1 : 1, d = Math.hypot(x - q[0] * sg, y - q[1], z - q[2]) / q[3]; if (d < bd) { bd = d; b = [(x - q[0] * sg) / q[3], (y - q[1]) / q[3]]; } }
    F.set([x, y, z, ...v, ...out.c.map(c => Math.max(0, Math.min(1, c * (out.e > .5 ? 1 : ao)))), Math.max(0, Math.min(1, out.r)), out.f, out.e > .5 ? 1 : -out.g, b ? b[0] : 9, b ? b[1] : 9], i * 14);
  });
  act = null; return [F, new Uint32Array(I)];
}
function part(cell, f) { P = []; EY = []; S = { f: 0, r: .6 }; disp = null; tint = null; W = []; f(); const m = build(cell); return W.length ? hairs(...m) : m; }
module.exports = { E, E2, C, C2, B, B2, T, T2, hair, eye, cut, paint, N3, hex, mat: o => S = { ...S, ...o }, setDisp: f => disp = f, setTint: f => tint = f, part };
if (require.main === module) {
  const chars = require('./chars.js');
  if (process.argv[2] === 'cast') { // список персонажів для гри
    console.log('## Створює sculpt/sculpt.js cast. mood: обережність, агресія, блеф\nconst ALL := {'); for (const id in chars) console.log('\t' + JSON.stringify(chars[id].name) + ': ' + JSON.stringify({ id, mood: chars[id].mood, ...chars[id].eye, fur: (part(.2, chars[id].head), P.some(p => p.f > .4 && p.op === '+')), eyes: EY.map(e => e.map(Number)), coat: (part(.2, chars[id].body), P.some(p => p.f > .4 && p.op === '+')) }) + ','); console.log('}'); process.exit(); }
  const dir = process.argv[2], want = process.argv.slice(3);
  for (const id of want.length ? want : Object.keys(chars)) {
    const t0 = Date.now(), c = chars[id], buf = []; let n = 0;
    for (const [k, cell] of [['head', .0108], ['body', .0078], ['arm', .0075], ['handR', .0036], ['handL', .0036]]) {
      const [F, I] = part(cell, c[k]); n += I.length / 3; const h = Buffer.alloc(16); h.write(k.padEnd(8)); h.writeUInt32LE(F.length / 14, 8); h.writeUInt32LE(I.length, 12);
      buf.push(h, Buffer.from(F.buffer), Buffer.from(I.buffer));
    }
    fs.writeFileSync(`${dir}/${id}.bin`, Buffer.concat(buf));
    console.log(id, n, 'трикутників', Date.now() - t0, 'мс');
  }
}
