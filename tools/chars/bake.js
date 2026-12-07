// Bakes the "Pocket" cast (direction C, picked by P on 2026-12-07) into sprite sheets.
// The drawing code is the character-redesign artifact's sprite engine, trimmed to direction C:
// material ramps with hue-shifted shading, a lighting pass, soft coloured outlines.
// Run: node tools/chars/bake.js <out_dir>  -> <who>.png (frames in a row) + chars.json (layout).
const fs = require('fs'), zlib = require('zlib'), path = require('path');
const FW = 56, FH = 56, OX = 28, OY = 52;
const INK = '#1a1022';

function hexToHsl(h) {
  let r = parseInt(h.slice(1, 3), 16) / 255, g = parseInt(h.slice(3, 5), 16) / 255, b = parseInt(h.slice(5, 7), 16) / 255;
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b); let H = 0, S = 0; const L = (mx + mn) / 2;
  if (mx !== mn) { const d = mx - mn; S = L > .5 ? d / (2 - mx - mn) : d / (mx + mn);
    H = mx === r ? (g - b) / d + (g < b ? 6 : 0) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4; H *= 60; }
  return [H, S, L];
}
function hslToHex(h, s, l) {
  h = ((h % 360) + 360) % 360; s = Math.max(0, Math.min(1, s)); l = Math.max(0, Math.min(1, l));
  const k = n => (n + h / 30) % 12, a = s * Math.min(l, 1 - l);
  const f = n => l - a * Math.max(-1, Math.min(k(n) - 3, Math.min(9 - k(n), 1)));
  return '#' + [f(0), f(8), f(4)].map(v => Math.round(v * 255).toString(16).padStart(2, '0')).join('');
}
function towards(h, target, amt) { let d = ((target - h + 540) % 360) - 180; return h + Math.sign(d) * Math.min(Math.abs(d), amt); }
function makeRamp(hex, o = {}) {
  const [h, s, l] = hexToHsl(hex), dl = o.dl ?? 0.1, hs = o.hs ?? 12, out = [];
  for (let k = -3; k <= 2; k++) {
    const hh = k < 0 ? towards(h, 255, -k * hs) : towards(h, 55, k * hs * 0.8);
    const ss = s + (k < 0 ? -k * 0.04 : -k * 0.06);
    const ll = l + k * dl * (k < 0 ? 1 : 0.9);
    out.push(hslToHex(hh, ss, k === 0 ? l : ll));
  }
  out[3] = hex;
  return out;
}
function mix(a, b, t) { const p = (h, i) => parseInt(h.slice(i, i + 2), 16); return '#' + [1, 3, 5].map(i => Math.round(p(a, i) * (1 - t) + p(b, i) * t).toString(16).padStart(2, '0')).join(''); }
const MATS = [];
function mat(hex, o = {}) { MATS.push({ ramp: makeRamp(hex, o), flat: !!o.flat, rim: o.rim ?? true, noOutline: !!o.noOutline }); return MATS.length - 1; }

function frame() { return { m: new Int16Array(FW * FH).fill(-1), l: new Int8Array(FW * FH), f: new Uint8Array(FW * FH), glow: [] }; }
function P(g, x, y, m, lv = 0, fl = 0) { x = Math.round(x) + OX; y = Math.round(y) + OY; if (x < 0 || y < 0 || x >= FW || y >= FH) return; const i = y * FW + x; g.m[i] = m; g.l[i] = lv; g.f[i] = fl; }
function R(g, x, y, w, h, m, lv = 0, fl = 0) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) P(g, x + i, y + j, m, lv, fl); }
function O(g, cx, cy, rx, ry, m, lv = 0, fl = 0) {
  for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
    const dx = (x - cx) / (rx + 0.35), dy = (y - cy) / (ry + 0.35); if (dx * dx + dy * dy <= 1) P(g, x, y, m, lv, fl);
  }
}
function L(g, x0, y0, x1, y1, w, m, lv = 0, fl = 0) {
  const n = Math.max(1, Math.ceil(Math.hypot(x1 - x0, y1 - y0) * 1.5));
  for (let i = 0; i <= n; i++) { const x = x0 + (x1 - x0) * i / n, y = y0 + (y1 - y0) * i / n; R(g, Math.round(x - (w - 1) / 2), Math.round(y - (w - 1) / 2), w, w, m, lv, fl); }
}
function rows(g, y, rws, m, lv = 0) { rws.forEach(([a, b], i) => { for (let x = a; x <= b; x++) P(g, x, y + i, m, lv); }); }
function glow(g, x, y, r, c) { g.glow.push([x + OX, y + OY, r, c]); }

function light(g, style) {
  const out = new Array(FW * FH).fill(null);
  const M = (x, y) => (x < 0 || y < 0 || x >= FW || y >= FH) ? -1 : g.m[y * FW + x];
  for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) {
    const i = y * FW + x, m = g.m[i]; if (m < 0) continue;
    const mt = MATS[m];
    let s = 0;
    if (!(g.f[i] & 1) && !mt.flat) {
      const up = M(x, y - 1), dn = M(x, y + 1), bk = M(x - 1, y), fr = M(x + 1, y), dn2 = M(x, y + 2);
      if (up < 0) s += 1; else if (up !== m) s -= 1;
      if (bk < 0) s -= 1;
      if (dn < 0) s -= 1; else if (dn2 < 0 && style.deep) s -= 1;
      if (fr < 0 && up >= 0 && style.rim && mt.rim) s += 1;
      s = Math.max(-2, Math.min(1, s));
    }
    const k = Math.max(0, Math.min(5, 3 + s + g.l[i] + (style.dark ?? 0) * ((g.f[i] & 3) ? 0 : 1)));
    out[i] = mt.ramp[k];
  }
  const res = out.slice();
  for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) {
    const i = y * FW + x; if (g.m[i] >= 0) continue;
    const nb = { b: M(x + 1, y), f: M(x - 1, y), t: M(x, y + 1), u: M(x, y - 1) };
    const ok = k => nb[k] >= 0 && !MATS[nb[k]].noOutline;
    if (!ok('b') && !ok('f') && !ok('t') && !ok('u')) continue;
    const src = ok('f') ? nb.f : ok('t') ? nb.t : ok('u') ? nb.u : nb.b;
    const inked = ok('u') || ok('b');
    res[i] = (style.ink === 'colour' || !inked) ? mix(MATS[src].ramp[0], INK, style.olMix ?? 0.45) : INK;
  }
  return res;
}

const POSE = {
  idle0: { bob: 0, lean: 0, ff: [1, 0], bf: [-2, 0], fa: 0.35, ba: -0.1, lag: 1, wave: 0 },
  idle1: { bob: 0, lean: 0, ff: [1, 0], bf: [-2, 0], fa: 0.35, ba: -0.1, lag: 0, wave: 1 },
  idle2: { bob: 1, lean: 0, ff: [1, 0], bf: [-2, 0], fa: 0.4, ba: -0.05, lag: 0, wave: 1, blink: 1 },
  idle3: { bob: 1, lean: 0, ff: [1, 0], bf: [-2, 0], fa: 0.4, ba: -0.05, lag: 1, wave: 0 },
  run0: { bob: 0, lean: 1, ff: [5, 0], bf: [-5, 2], fa: -0.8, ba: 0.9, lag: -1, wave: 3, run: 1 },
  run1: { bob: 1, lean: 1, ff: [2, 0], bf: [-4, 4], fa: -0.4, ba: 0.5, lag: 0, wave: 4, run: 1 },
  run2: { bob: -1, lean: 1, ff: [-1, 0], bf: [2, 5], fa: 0.2, ba: -0.1, lag: 1, wave: 3, run: 1 },
  run3: { bob: 0, lean: 1, ff: [-5, 2], bf: [5, 0], fa: 0.9, ba: -0.8, lag: -1, wave: 3, run: 1 },
  run4: { bob: 1, lean: 1, ff: [-4, 4], bf: [2, 0], fa: 0.5, ba: -0.4, lag: 0, wave: 4, run: 1 },
  run5: { bob: -1, lean: 1, ff: [2, 5], bf: [-1, 0], fa: -0.1, ba: 0.2, lag: 1, wave: 3, run: 1 },
  jump0: { bob: 3, lean: 1, ff: [2, 0], bf: [-3, 0], fa: -0.9, ba: -0.7, lag: -1, wave: 1, crouch: 1 },
  jump1: { bob: -1, lean: 0, ff: [3, 4], bf: [-2, 6], fa: 2.6, ba: 2.2, lag: 2, wave: 0, air: 1 },
  jump2: { bob: 0, lean: 0, ff: [3, 5], bf: [-1, 4], fa: 1.9, ba: 1.5, lag: 0, wave: 2, air: 1 },
  jump3: { bob: 0, lean: 0, ff: [2, 1], bf: [-3, 2], fa: 2.3, ba: 2.0, lag: -2, wave: 4, air: 1 },
  jump4: { bob: 2, lean: 0, ff: [4, 0], bf: [-4, 0], fa: 1.0, ba: -0.9, lag: -1, wave: 2, crouch: 1 },
  // Not in the artifact: arms up on the ground, for cheering and casting.
  cheer: { bob: 0, lean: 0, ff: [1, 0], bf: [-2, 0], fa: 2.7, ba: 2.4, lag: 1, wave: 1 },
};

function biped(g, S, p) {
  const hipY = -S.legH - 1 + p.bob;
  const tTop = hipY - S.torso.h + 1;
  const ctx = { hipY, tTop, p, S };
  if (S.cape) S.cape(g, ctx);
  const arm = (front, a) => {
    const sx = (front ? S.shoulderF : S.shoulderB) + p.lean, sy = tTop + (S.shoulderY ?? 2);
    const ex = sx + Math.sin(a) * S.armU, ey = sy + Math.cos(a) * S.armU;
    const a2 = a + (a > 1.4 ? 0.25 : 0.55);
    const hx = ex + Math.sin(a2) * S.armL, hy = ey + Math.cos(a2) * S.armL;
    const lv = front ? 0 : -1;
    L(g, sx, sy, ex, ey, S.armW, S.mats.sleeve, lv);
    L(g, ex, ey, hx, hy, S.armW, S.mats.cuff ?? S.mats.sleeve, lv);
    R(g, Math.round(hx) - 1 + (front ? 1 : 0), Math.round(hy), 2, 2, S.mats.hand ?? S.mats.skin, lv);
  };
  const leg = (front, d) => {
    const hx = (front ? S.hipF : S.hipB), hy = hipY + 1;
    let fx = hx + d[0] * (S.stride ?? 1), fy = -1 - d[1] * (S.lift ?? 1);
    let vx = fx - hx, vy = fy - hy, dd = Math.hypot(vx, vy);
    const Ln = S.legH;
    if (dd > Ln) { fx = hx + vx / dd * Ln; fy = hy + vy / dd * Ln; vx = fx - hx; vy = fy - hy; dd = Ln; }
    const bend = Math.sqrt(Math.max(0, (Ln / 2) ** 2 - (dd / 2) ** 2));
    const kx = hx + vx / 2 + (vy / dd) * bend, ky = hy + vy / 2 + (-vx / dd) * bend;
    const lv = front ? 0 : -1;
    L(g, hx, hy, kx, ky, S.legW, S.mats.pants, lv);
    L(g, kx, ky, fx, fy - 1, S.legW, S.mats.pants, lv);
    const bl = S.bootLen ?? 3, bh = S.bootH ?? 2;
    if (d[1] >= 3) { R(g, Math.round(fx) - 1, Math.round(fy) - bh, S.legW, bh + 1, S.mats.boot, lv); P(g, Math.round(fx) + S.legW - 1, Math.round(fy), S.mats.boot, lv); }
    else R(g, Math.round(fx) - 1, Math.round(fy) - bh + 1, bl, bh, S.mats.boot, lv);
  };
  arm(false, p.ba);
  leg(false, p.bf);
  leg(true, p.ff);
  rows(g, tTop, S.torso.rows(p), S.mats.body);
  if (S.deco) S.deco(g, ctx);
  const hcx = (S.headX ?? 0) + p.lean + (p.crouch ? 1 : 0);
  const sxF = S.shoulderF + p.lean, syF = tTop + (S.shoulderY ?? 2), a2 = p.fa + (p.fa > 1.4 ? 0.25 : 0.55);
  const ex = sxF + Math.sin(p.fa) * S.armU, ey = syF + Math.cos(p.fa) * S.armU;
  const handPos = [Math.round(ex + Math.sin(a2) * S.armL) + 1, Math.round(ey + Math.cos(a2) * S.armL) + 1];
  if (S.gear) S.gear(g, handPos, p, ctx);
  S.head(g, hcx, tTop - S.headH + (S.neck ?? 1), p, ctx);
  arm(true, p.fa);
}

// Direction C: Pocket.
const D3 = (() => {
  const W = mat('#fff8ee', { flat: true }), EYE = mat('#24182e', { flat: true }), MOUTH = mat('#8a3438', { flat: true }), BL = mat('#f08a7a', { flat: true });
  const tr = (p, list) => list.map(([a, b], i) => { const s = i < 3 ? p.lean : 0; return [a + s, b + s]; });
  const face = (g, cx, top, p, skin) => {
    if (p.blink) { R(g, cx + 1, top + 6, 2, 1, EYE, 0, 1); }
    else { R(g, cx + 1, top + 5, 1, 2, EYE, 0, 1); R(g, cx + 3, top + 5, 1, 2, EYE, 0, 1); }
    P(g, cx + 4, top + 7, BL, 0, 1);
  };
  const base = { legH: 4, legW: 2, hipF: 1, hipB: -2, stride: 0.6, lift: 0.6, armU: 2, armL: 2, armW: 2, shoulderF: 2, shoulderB: -3, headH: 9, neck: 1, bootLen: 3, bootH: 1 };

  const HS = mat('#f2c49e'), HH = mat('#7a3e2a', { hs: 14 }), HR = mat('#3d72d0'), HRL = mat('#5a92f0'), HG = mat('#f0c050'), HP = mat('#3a3150'), HB = mat('#8a4e2c'), HW = mat('#a8743e'), HC = mat('#8ff0ff', { flat: true });
  const hero = { ...base,
    mats: { pants: HP, boot: HB, sleeve: HR, skin: HS, body: HR },
    torso: { h: 6, rows: p => tr(p, [[-3, 2], [-3, 3], [-3, 3], [-3, 3], [-4, 3], [-4, 4]]) },
    cape(g, c) { const { tTop, p } = c, w = p.wave; for (let i = 0; i < 8; i++) R(g, -4 - Math.round(i * w / 6) + p.lean, tTop + i, 3, 1, HG, i > 5 ? -1 : 0); },
    deco(g, c) { const { tTop, p } = c; R(g, -3 + p.lean, tTop + 3, 7, 1, HB); P(g, 1 + p.lean, tTop + 3, HG, 1, 1); R(g, 0 + p.lean, tTop, 1, 3, HRL); },
    head(g, cx, top, p) {
      O(g, cx, top + 4.5, 4.2, 4, HS);
      O(g, cx - 0.5, top + 3, 4.6, 3, HH); R(g, cx - 5, top + 3, 3, 4 + (p.lag > 0 ? 1 : 0), HH);
      O(g, cx + 1.5, top + 5.5, 3, 2.2, HS);
      P(g, cx + 2, top + 3, HH); P(g, cx - 1, top + 4, HH); P(g, cx, top - 1, HH); P(g, cx - 2, top - 1 + (p.lag < 0 ? 1 : 0), HH);
      R(g, cx - 4, top + 3, 9, 1, HG); P(g, cx + 2, top + 3, W, 0, 1);
      P(g, cx - 2, top + 5, HS, -1, 1);
      face(g, cx, top, p, HS);
    },
    gear(g, h, p) { const [x, y] = h, sx = x + 2; L(g, sx, y - 9, sx, y + 3, 1, HW); O(g, sx, y - 11, 1.2, 1.6, HC, 0, 2); glow(g, sx, y - 11, 6, [143, 240, 255, .3]); },
  };
  const MS = mat('#f6d6b8'), MH = mat('#e0503a', { hs: 14 }), MC = mat('#2fb070'), ML = mat('#8a5a34'), MP = mat('#5a4a3a'), MB = mat('#3e2c20'), MW = mat('#b07a40'), MStr = mat('#efe6d0', { flat: true });
  const mira = { ...base,
    mats: { pants: MP, boot: MB, sleeve: MC, skin: MS, body: MC },
    torso: { h: 6, rows: p => tr(p, [[-3, 2], [-3, 3], [-3, 2], [-3, 2], [-4, 3], [-4, 3]]) },
    cape(g, c) { const { tTop, p } = c; R(g, -5 + p.lean, tTop - 2, 2, 6, ML); P(g, -5 + p.lean, tTop - 3, MStr, 0, 1); },
    deco(g, c) { const { tTop, p } = c; R(g, -3 + p.lean, tTop + 3, 6, 1, ML); L(g, -3 + p.lean, tTop, 2 + p.lean, tTop + 3, 1, ML); },
    head(g, cx, top, p) {
      const sw = Math.max(0, p.wave - 1);
      L(g, cx - 4, top + 2, cx - 6 - sw, top + 5 - p.lag, 2, MH); P(g, cx - 7 - sw, top + 6 - p.lag, MH);
      O(g, cx, top + 4.5, 4.2, 4, MS);
      O(g, cx - 0.5, top + 3, 4.6, 3, MH); R(g, cx - 5, top + 3, 3, 4, MH);
      O(g, cx + 1.5, top + 5.5, 3, 2.2, MS); P(g, cx + 2, top + 3, MH); P(g, cx + 4, top + 4, MH);
      L(g, cx - 2, top + 5, cx - 5, top + 2, 1, MS);
      face(g, cx, top, p, MS);
    },
    gear(g, h) { let [x, y] = h; x += 2; for (let i = -7; i <= 7; i++) P(g, x + 2 - Math.round(Math.abs(i) ** 1.6 / 10), y + i - 2, MW); for (let i = -7; i <= 6; i++) P(g, x - 1, y + i - 2, MStr, 0, 1); },
  };
  const SS = mat('#e8a888'), SBd = mat('#f09838', { hs: 14 }), SI = mat('#9098b0'), SR = mat('#c0443a'), SP = mat('#4a3a36'), SBo = mat('#2e2420'), SHw = mat('#8a5a34'), SHh = mat('#6a7088'), SG = mat('#f0c050');
  const sam = { ...base, legH: 3, legW: 3, hipB: -3, armW: 3, shoulderF: 3, shoulderB: -4, headH: 9, neck: 2, headX: 1, bootLen: 4,
    mats: { pants: SP, boot: SBo, sleeve: SR, skin: SS, body: SR },
    torso: { h: 7, rows: p => tr(p, [[-4, 4], [-5, 5], [-5, 5], [-5, 5], [-5, 5], [-5, 5], [-4, 4]]) },
    deco(g, c) { const { hipY } = c; R(g, -5, hipY - 1, 11, 1, SBo); P(g, 1, hipY - 1, SG, 1, 1); },
    head(g, cx, top, p) {
      O(g, cx, top + 4.5, 4.5, 4, SS);
      O(g, cx - 0.5, top + 2.5, 5, 2.6, SI); R(g, cx - 5, top + 4, 11, 1, SHh); P(g, cx - 1, top + 1, SI, 2, 1);
      R(g, cx - 6, top + 1, 1, 2, W); P(g, cx - 5, top + 3, W); R(g, cx + 6, top + 1, 1, 2, W); P(g, cx + 5, top + 3, W);
      if (p.blink) R(g, cx + 1, top + 6, 2, 1, EYE, 0, 1); else { P(g, cx + 1, top + 5, EYE, 0, 1); P(g, cx + 3, top + 5, EYE, 0, 1); }
      P(g, cx + 4, top + 6, SS);
      O(g, cx + 1, top + 8.5, 4.5, 2.5, SBd); R(g, cx - 3, top + 6, 2, 3, SBd); O(g, cx + 1, top + 11, 2.5, 1.5, SBd); P(g, cx + 1, top + 13 - Math.min(0, p.lag), SBd);
      P(g, cx + 2, top + 7, MOUTH, 0, 1);
    },
    gear(g, h) { let [x, y] = h; x += 2; L(g, x, y - 6, x, y + 2, 1, SHw); R(g, x - 2, y - 9, 6, 4, SHh); R(g, x - 2, y - 9, 6, 1, SHh, 1); },
  };
  const CR = mat('#6a44c0'), CS = mat('#f0c0a0'), CB = mat('#f2ede2', { hs: 6 }), CO = mat('#8fd8ff', { flat: true }), CG = mat('#f0c050');
  const chron = (g, p, t) => {
    const f = [0, -1, -1, 0][t], sw = [0, 1, 0, -1][t], top = -30 + f;
    for (let i = 0; i < 14; i++) { const w = 3 + Math.floor(i / 2.2); rows(g, top + 10 + i, [[-w + (i > 11 ? sw : 0), w + (i > 11 ? sw : 0)]], CR); }
    R(g, -8 + sw, top + 22, 16, 1, CG, 0);
    rows(g, top - 4, [[2, 4], [0, 4], [-1, 3], [-2, 3], [-3, 3]], CR); R(g, -7, top + 1, 14, 2, CR, -1); P(g, 3, top - 4, CG, 1, 1);
    O(g, 0, top + 5, 3.8, 3, CS);
    R(g, -1, top + 3, 2, 1, CB, 1); R(g, 2, top + 3, 2, 1, CB, 1);
    if (t === 2) R(g, 2, top + 5, 2, 1, EYE, 0, 1); else { P(g, 2, top + 4, EYE, 0, 1); P(g, 2, top + 5, EYE, 0, 1); P(g, -1, top + 4, EYE, 0, 1); P(g, -1, top + 5, EYE, 0, 1); }
    O(g, 1, top + 9, 4, 3, CB); O(g, 1, top + 13, 2.5, 2.5, CB);
    O(g, 1, top + 16, 2.5, 2.5, CO, 0, 2); P(g, 0, top + 15, W, 0, 1); R(g, -3, top + 17, 2, 2, CS); R(g, 4, top + 17, 2, 2, CS);
    glow(g, 1, top + 16, 9, [143, 216, 255, .3]);
  };
  const FO = mat('#ff8a3d', { hs: 10 }), FC = mat('#ffe0b0', { flat: true });
  const fam = (g, p, t) => {
    const f = [0, -1, -2, -1][t], top = -18 + f, s = t % 2;
    R(g, -1, top - s, 3, 13 + 2 * s, FO); R(g, -6 - s, top + 5, 13 + 2 * s, 3, FO);
    L(g, -4, top + 2, 4, top + 10, 1, FO); L(g, 4, top + 2, -4, top + 10, 1, FO);
    O(g, 0, top + 6, 4, 3.5, FO);
    O(g, 0, top + 6, 2.5, 2, FC, 0, 2);
    if (t === 2) R(g, 0, top + 5, 2, 1, EYE, 0, 1); else { P(g, -1, top + 5, EYE, 0, 1); P(g, 1, top + 5, EYE, 0, 1); }
    glow(g, 0, top + 6, 9, [255, 138, 61, .25]);
  };
  return { style: { ink: 'colour', olMix: 0.55 }, hero, mira, sam, chron, fam };
})();

// One frame as RGBA bytes: soft glow quantised to two alpha steps, then the lit sprite on top.
function bake(who, pose, t = 0) {
  const g = frame(), p = POSE[pose];
  if (who === 'chron' || who === 'fam') D3[who](g, p, t); else biped(g, D3[who], p);
  const px = light(g, D3.style);
  const rgba = new Uint8Array(FW * FH * 4);
  for (const [gx, gy, r, c] of g.glow) {
    for (let y = Math.floor(gy - r); y <= gy + r; y++) for (let x = Math.floor(gx - r); x <= gx + r; x++) {
      if (x < 0 || y < 0 || x >= FW || y >= FH) continue;
      const d = Math.hypot(x - gx, y - gy) / r; if (d >= 1) continue;
      let a = c[3] * (1 - d) * 255; a = a > 40 ? 90 : a > 12 ? 40 : 0;
      const i = (y * FW + x) * 4; if (a > rgba[i + 3]) { rgba[i] = c[0]; rgba[i + 1] = c[1]; rgba[i + 2] = c[2]; rgba[i + 3] = a; }
    }
  }
  for (let i = 0; i < px.length; i++) if (px[i]) { const c = px[i]; rgba[i * 4] = parseInt(c.slice(1, 3), 16); rgba[i * 4 + 1] = parseInt(c.slice(3, 5), 16); rgba[i * 4 + 2] = parseInt(c.slice(5, 7), 16); rgba[i * 4 + 3] = 255; }
  return rgba;
}

function crc32(buf) { let c, crc = 0xffffffff; for (let n = 0; n < buf.length; n++) { c = (crc ^ buf[n]) & 0xff; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crc = (crc >>> 8) ^ c; } return (crc ^ 0xffffffff) >>> 0; }
function png(w, h, rgba) {
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) { raw[y * (w * 4 + 1)] = 0; Buffer.from(rgba.buffer, rgba.byteOffset + y * w * 4, w * 4).copy(raw, y * (w * 4 + 1) + 1); }
  const chunk = (type, data) => { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, crc]); };
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}

const out = process.argv[2] || 'assets/chars';
fs.mkdirSync(out, { recursive: true });
const BIPED_FRAMES = Object.keys(POSE);
const FLOAT_FRAMES = [0, 1, 2, 3];
const layout = { frame: [FW, FH], feet: [OX, OY], who: {} };
for (const who of ['hero', 'mira', 'sam', 'chron', 'fam']) {
  const frames = (who === 'chron' || who === 'fam') ? FLOAT_FRAMES.map(t => ['f' + t, bake(who, 'idle0', t)]) : BIPED_FRAMES.map(f => [f, bake(who, f)]);
  // Crop every frame of this character to one shared box, so the feet stay put.
  let x0 = FW, y0 = FH, x1 = 0, y1 = 0;
  for (const [, px] of frames) for (let i = 0; i < FW * FH; i++) if (px[i * 4 + 3]) { const x = i % FW, y = (i / FW) | 0; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
  y1 = Math.max(y1, OY - 1);
  const w = x1 - x0 + 1, h = y1 - y0 + 1, sheet = new Uint8Array(w * frames.length * h * 4);
  frames.forEach(([, px], k) => { for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const s = ((y + y0) * FW + x + x0) * 4, d = (y * w * frames.length + k * w + x) * 4; for (let c = 0; c < 4; c++) sheet[d + c] = px[s + c]; } });
  fs.writeFileSync(path.join(out, who + '.png'), png(w * frames.length, h, sheet));
  layout.who[who] = { size: [w, h], feet: [OX - x0, OY - y0], frames: frames.map(f => f[0]) };
}
fs.writeFileSync(path.join(out, 'chars.json'), JSON.stringify(layout, null, 1));
fs.writeFileSync('scripts/art/char_layout.gd', '## Made by tools/chars/bake.js: where each frame sits in assets/chars/<who>.png.\nclass_name CharLayout\nextends Object\n\nconst LAYOUT := ' + JSON.stringify(layout) + '\n');
console.log(JSON.stringify(Object.fromEntries(Object.entries(layout.who).map(([k, v]) => [k, [v.size, v.feet]]))));
