#!/usr/bin/env node
/**
 * Deterministic RPG 2D Pixel-Art Asset Generator for Dungeons Travel System 2D V2.
 * Pure Node.js PNG encoder (zero external dependencies), aligned with:
 * - docs/design/TRAVEL_2D_VISUAL_REFERENCES_20261201.md
 * - 3D captures from godot-retiro, godot-pecio, and godot-campamentos
 */
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';

const OUT_DIR = path.resolve(process.cwd(), 'tmp/travel-2d-v2/prototypes/godot-travel/assets/art');
const SCRIPT_WORKTREE_OUT = path.resolve(process.cwd(), 'prototypes/godot-travel/assets/art');
const TARGET_DIR = fs.existsSync(path.resolve(process.cwd(), 'prototypes/godot-travel'))
  ? SCRIPT_WORKTREE_OUT
  : OUT_DIR;

fs.mkdirSync(TARGET_DIR, { recursive: true });

// ---- PNG Encoder ----
const CRC_TABLE = new Uint32Array(256);
for (let n = 0; n < 256; n++) {
  let c = n;
  for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
  CRC_TABLE[n] = c >>> 0;
}
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function pngChunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, 'ascii');
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crcBuf]);
}
function encodePng(width, height, rgba) {
  const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;
  const stride = width * 4;
  const raw = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y++) {
    raw[y * (stride + 1)] = 0;
    rgba.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride);
  }
  const idat = zlib.deflateSync(raw, { level: 9 });
  return Buffer.concat([sig, pngChunk('IHDR', ihdr), pngChunk('IDAT', idat), pngChunk('IEND', Buffer.alloc(0))]);
}

// ---- Deterministic PRNG / Noise / Bayer ----
function hash2(x, y, seed = 1337) {
  let n = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(seed, 1442695041);
  n = (n ^ (n >>> 13)) >>> 0;
  n = Math.imul(n, 1274126177) >>> 0;
  return ((n ^ (n >>> 16)) >>> 0) / 4294967295;
}
function smoothNoise(x, y, seed = 1337) {
  const xi = Math.floor(x);
  const yi = Math.floor(y);
  const xf = x - xi;
  const yf = y - yi;
  const u = xf * xf * (3 - 2 * xf);
  const v = yf * yf * (3 - 2 * yf);
  const a = hash2(xi, yi, seed);
  const b = hash2(xi + 1, yi, seed);
  const c = hash2(xi, yi + 1, seed);
  const d = hash2(xi + 1, yi + 1, seed);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
function fbm(x, y, seed = 1337, octaves = 3) {
  let sum = 0;
  let amp = 0.55;
  let freq = 1;
  let norm = 0;
  for (let i = 0; i < octaves; i++) {
    sum += smoothNoise(x * freq, y * freq, seed + i * 97) * amp;
    norm += amp;
    amp *= 0.5;
    freq *= 2.02;
  }
  return sum / norm;
}
const BAYER4 = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5],
];
function bayerPick(x, y, t, stops) {
  const maxIdx = stops.length - 1;
  const scaled = Math.max(0, Math.min(maxIdx, t * maxIdx));
  const lo = Math.floor(scaled);
  const hi = Math.min(maxIdx, lo + 1);
  const frac = scaled - lo;
  const threshold = (BAYER4[(y & 3)][(x & 3)] + 0.5) / 16.0;
  return frac > threshold ? stops[hi] : stops[lo];
}

function hex(s) {
  const h = s.replace('#', '');
  const r = parseInt(h.slice(0, 2), 16);
  const g = parseInt(h.slice(2, 4), 16);
  const b = parseInt(h.slice(4, 6), 16);
  const a = h.length === 8 ? parseInt(h.slice(6, 8), 16) : 255;
  return [r, g, b, a];
}
function mixCol(c1, c2, t) {
  const k = Math.max(0, Math.min(1, t));
  return [
    Math.round(c1[0] + (c2[0] - c1[0]) * k),
    Math.round(c1[1] + (c2[1] - c1[1]) * k),
    Math.round(c1[2] + (c2[2] - c1[2]) * k),
    Math.round((c1[3] ?? 255) + ((c2[3] ?? 255) - (c1[3] ?? 255)) * k),
  ];
}

class PixelCanvas {
  constructor(w, h) {
    this.w = w;
    this.h = h;
    this.buf = Buffer.alloc(w * h * 4, 0);
  }
  set(x, y, col) {
    const xi = Math.round(x);
    const yi = Math.round(y);
    if (xi < 0 || yi < 0 || xi >= this.w || yi >= this.h) return;
    const idx = (yi * this.w + xi) * 4;
    const srcA = (col[3] ?? 255) / 255;
    if (srcA <= 0) return;
    if (srcA >= 0.999 || this.buf[idx + 3] === 0) {
      this.buf[idx] = col[0];
      this.buf[idx + 1] = col[1];
      this.buf[idx + 2] = col[2];
      this.buf[idx + 3] = col[3] ?? 255;
      return;
    }
    const dstA = this.buf[idx + 3] / 255;
    const outA = srcA + dstA * (1 - srcA);
    this.buf[idx] = Math.round((col[0] * srcA + this.buf[idx] * dstA * (1 - srcA)) / outA);
    this.buf[idx + 1] = Math.round((col[1] * srcA + this.buf[idx + 1] * dstA * (1 - srcA)) / outA);
    this.buf[idx + 2] = Math.round((col[2] * srcA + this.buf[idx + 2] * dstA * (1 - srcA)) / outA);
    this.buf[idx + 3] = Math.round(outA * 255);
  }
  alphaAt(x, y) {
    if (x < 0 || y < 0 || x >= this.w || y >= this.h) return 0;
    return this.buf[(y * this.w + x) * 4 + 3];
  }
  fillRect(x, y, w, h, col) {
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) this.set(x + i, y + j, col);
  }
  fillEllipse(cx, cy, rx, ry, fnOrCol) {
    const x0 = Math.floor(cx - rx - 1);
    const x1 = Math.ceil(cx + rx + 1);
    const y0 = Math.floor(cy - ry - 1);
    const y1 = Math.ceil(cy + ry + 1);
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) {
        const dx = (x - cx) / rx;
        const dy = (y - cy) / ry;
        const d = dx * dx + dy * dy;
        if (d <= 1.0) {
          const c = typeof fnOrCol === 'function' ? fnOrCol(x, y, d, dx, dy) : fnOrCol;
          if (c) this.set(x, y, c);
        }
      }
    }
  }
  drawLine(x0, y0, x1, y1, col, thickness = 1) {
    const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      const x = Math.round(x0 + (x1 - x0) * t);
      const y = Math.round(y0 + (y1 - y0) * t);
      if (thickness <= 1) this.set(x, y, col);
      else this.fillEllipse(x, y, thickness * 0.5, thickness * 0.5, col);
    }
  }
  addOutline(outlineCol = hex('#161b22dd')) {
    const copy = Buffer.from(this.buf);
    for (let y = 0; y < this.h; y++) {
      for (let x = 0; x < this.w; x++) {
        const idx = (y * this.w + x) * 4;
        if (copy[idx + 3] > 20) continue;
        const n = (y > 0 && copy[((y - 1) * this.w + x) * 4 + 3] > 100) ||
          (y < this.h - 1 && copy[((y + 1) * this.w + x) * 4 + 3] > 100) ||
          (x > 0 && copy[(y * this.w + x - 1) * 4 + 3] > 100) ||
          (x < this.w - 1 && copy[(y * this.w + x + 1) * 4 + 3] > 100);
        if (n) {
          this.buf[idx] = outlineCol[0];
          this.buf[idx + 1] = outlineCol[1];
          this.buf[idx + 2] = outlineCol[2];
          this.buf[idx + 3] = outlineCol[3];
        }
      }
    }
  }
}

const MANIFEST = {
  generator: 'scripts/build-travel-2d-art.mjs',
  generatedAt: '2026-12-01',
  license: 'CC0-1.0 / Proyecto Dungeons original',
  visualReference: 'docs/design/TRAVEL_2D_VISUAL_REFERENCES_20261201.md',
  assets: [],
};

function saveAsset(filename, canvas, meta) {
  const png = encodePng(canvas.w, canvas.h, canvas.buf);
  const full = path.join(TARGET_DIR, filename);
  fs.writeFileSync(full, png);
  const sha256 = crypto.createHash('sha256').update(png).digest('hex');
  MANIFEST.assets.push({
    file: filename,
    width: canvas.w,
    height: canvas.h,
    bytes: png.length,
    sha256,
    palette: meta.palette,
    inspiration: meta.inspiration,
    license: 'CC0-1.0 / Proyecto Dungeons',
  });
}

// =========================================================
// 1. Far silhouettes & sky clouds (tiled cleanly)
// =========================================================
{
  const c = new PixelCanvas(640, 180);
  const stops = [hex('#495c73'), hex('#3c4e63'), hex('#2c3c4f')];
  for (let x = 0; x < 640; x++) {
    const wave = Math.sin((x / 640) * Math.PI * 2) * 28 + Math.cos((x / 640) * Math.PI * 6) * 18;
    const crag = fbm(x * 0.025, 4.2, 41, 3) * 34;
    const ridgeY = Math.round(78 + wave + crag);
    for (let y = ridgeY; y < 180; y++) {
      const shade = ((y - ridgeY) / (180 - ridgeY)) * 0.8 + (fbm(x * 0.06, y * 0.05, 88) - 0.5) * 0.25;
      c.set(x, y, bayerPick(x, y, shade, stops));
    }
    // subtle pine/rock serrated crown silhouette
    if (ridgeY < 168 && hash2(x, ridgeY, 9) > 0.65) {
      c.set(x, ridgeY - 1, stops[1]);
      if (hash2(x, ridgeY, 17) > 0.72) c.set(x, ridgeY - 2, stops[0]);
    }
  }
  saveAsset('island_ridge_far.png', c, {
    palette: ['#495c73', '#3c4e63', '#2c3c4f'],
    inspiration: 'Kingdom Two Crowns / Octopath Traveler distant volcanic coast',
  });
}

{
  const c = new PixelCanvas(640, 160);
  const stops = [hex('#5e7288'), hex('#485b70'), hex('#364659')];
  for (let x = 0; x < 640; x++) {
    const islandMask = Math.sin((x / 640) * Math.PI * 4) + 0.5 * Math.sin((x / 640) * Math.PI * 2 + 1.1);
    if (islandMask > 0.15) {
      const h = Math.round(28 * (islandMask - 0.15) + fbm(x * 0.03, 1.5, 22) * 20);
      const topY = 148 - h;
      for (let y = topY; y < 154; y++) {
        c.set(x, y, bayerPick(x, y, (y - topY) / Math.max(1, h), stops));
      }
    }
  }
  saveAsset('distant_archipelago.png', c, {
    palette: ['#5e7288', '#485b70', '#364659'],
    inspiration: 'Sea of Stars horizon sea stacks',
  });
}

{
  const c = new PixelCanvas(640, 128);
  const cream = hex('#f6f3ed');
  const mid = hex('#dce3ec');
  const shadow = hex('#b0bed0');
  const clusters = [
    [95, 62, 68, 22], [135, 50, 48, 20], [180, 66, 46, 16],
    [350, 50, 72, 24], [395, 40, 46, 20], [440, 56, 52, 18],
    [560, 70, 60, 18],
  ];
  for (const [cx, cy, rx, ry] of clusters) {
    c.fillEllipse(cx, cy, rx, ry, (x, y, d, _dx, dy) => {
      const n = fbm(x * 0.06, y * 0.08, 701, 2);
      // Solid billowy core, wispy only near outer perimeter (zero holes!)
      if (d > 0.70 + (n - 0.5) * 0.36) return null;
      const t = (dy + 1) * 0.42 + d * 0.22;
      const base = bayerPick(x, y, t, [cream, mid, shadow]);
      const edgeFade = d > 0.72 ? Math.round(215 * (1 - (d - 0.72) / 0.28)) : 225;
      return [base[0], base[1], base[2], Math.max(0, Math.min(225, edgeFade))];
    });
  }
  saveAsset('clouds_strip.png', c, {
    palette: ['#f6f3ed', '#dce3ec', '#b0bed0'],
    inspiration: 'Sea of Stars / Octopath soft billowy layered clouds',
  });
}

// =========================================================
// 2. Retiro del Dragón (Claustro, Embarcadero, Señal)
// =========================================================
{
  // Inspired strictly by retiro-overview.png: sandstone warm terraces on dark basalt + asymmetric shrine pavilion
  const c = new PixelCanvas(360, 220);
  const basalt = [hex('#4a4e57'), hex('#373a42'), hex('#23262c')];
  const sand = [hex('#e0c492'), hex('#c6a473'), hex('#98784e'), hex('#6e5536')];
  const roof = [hex('#a9543c'), hex('#853d2a'), hex('#5e281b')];
  for (let x = 14; x < 346; x++) {
    const edgeL = Math.max(0, 34 - x) * 1.4;
    const edgeR = Math.max(0, x - 322) * 1.4;
    const top = Math.round(135 + edgeL + edgeR + Math.sin(x * 0.04) * 6 + fbm(x * 0.07, 1.0, 11) * 12);
    for (let y = top; y < 218; y++) {
      const s = fbm(x * 0.08, y * 0.08, 12) * 0.72 + ((x - 180) / 300) * 0.28;
      c.set(x, y, bayerPick(x, y, s, basalt));
    }
  }
  // Main warm terrace wall with recessed lower arches
  for (let y = 92; y < 145; y++) {
    for (let x = 52; x < 312; x++) {
      const brick = ((x + Math.floor(y / 6) * 7) % 14 === 0) || (y % 6 === 0);
      const t = ((y - 92) / 53) * 0.55 + (brick ? 0.25 : 0.0) + fbm(x * 0.1, y * 0.1, 31) * 0.2;
      c.set(x, y, bayerPick(x, y, t, sand));
    }
  }
  for (const ax of [82, 134, 186, 238]) {
    c.fillEllipse(ax + 12, 122, 11, 14, hex('#241d19'));
    c.fillRect(ax + 1, 122, 22, 22, hex('#241d19'));
  }
  // Asymmetric upper sanctuary wing (left-offset bronze dragon dome + east wing)
  for (let y = 48; y < 96; y++) {
    for (let x = 92; x < 248; x++) {
      const brick = ((x + Math.floor(y / 6) * 5) % 12 === 0) || (y % 6 === 0);
      const t = ((x - 92) / 156) * 0.35 + (brick ? 0.28 : 0.05) + fbm(x * 0.1, y * 0.1, 35) * 0.2;
      c.set(x, y, bayerPick(x, y, t, sand));
    }
  }
  for (let y = 24; y < 50; y++) {
    const pad = Math.round((50 - y) * 1.05);
    for (let x = 82 + pad; x < 258 - pad; x++) {
      const tile = (y % 4 === 0);
      c.set(x, y, bayerPick(x, y, ((y - 24) / 26) * 0.7 + (tile ? 0.25 : 0), roof));
    }
  }
  // Small bronze Bahamut crest spire on east ridge
  c.fillEllipse(216, 21, 5, 7, hex('#d7b15b'));
  for (const wx of [118, 162, 206]) {
    c.fillRect(wx, 60, 14, 22, hex('#241a15'));
    c.fillRect(wx + 3, 64, 8, 14, hex('#f3c46b'));
    c.fillRect(wx + 5, 67, 4, 8, hex('#fff2b2'));
  }
  // Hanging ivy & flower planters along parapet (matching retiro-overview.png)
  for (let x = 58; x < 306; x += 14) {
    c.fillEllipse(x + 4, 140, 7, 5, hex('#3b6236'));
    if (x % 28 === 2) c.set(x + 3, 138, hex('#e58fb8'));
  }
  c.addOutline(hex('#171a20cc'));
  saveAsset('retiro_cloister.png', c, {
    palette: ['#e0c492', '#c6a473', '#a9543c', '#373a42'],
    inspiration: 'retiro-overview.png warm stone sanctuary & cliff terraces',
  });
}

{
  // Retiro Pier matching retiro-pier-boat.png
  const c = new PixelCanvas(300, 140);
  const wood = [hex('#7c573a'), hex('#5c3e28'), hex('#3d281a')];
  // Underwater/pilings
  for (const px of [36, 98, 162, 226, 268]) {
    for (let y = 52; y < 132; y++) {
      for (let dx = -4; dx <= 4; dx++) {
        const shade = (dx + 4) / 8 * 0.7 + (y > 98 ? 0.3 : 0);
        c.set(px + dx, y, bayerPick(px + dx, y, shade, wood));
      }
    }
  }
  // Deck planks
  for (let y = 60; y < 78; y++) {
    for (let x = 22; x < 280; x++) {
      const gap = (x % 14 === 0);
      c.set(x, y, bayerPick(x, y, (gap ? 0.85 : (y - 60) / 22), wood));
    }
  }
  // Lantern post & glowing warm lantern
  c.fillRect(222, 18, 5, 48, wood[1]);
  c.fillRect(222, 18, 16, 4, wood[1]);
  c.fillEllipse(236, 30, 14, 14, (_x, _y, d) => [255, 200, 95, Math.round((1 - d) * 110)]);
  c.fillRect(233, 25, 6, 9, hex('#ffdf88'));
  // Barrel & crate on pier
  c.fillEllipse(76, 54, 10, 11, (x, y, d) => bayerPick(x, y, d * 0.7, wood));
  // Mooring ropes
  c.drawLine(36, 56, 98, 64, hex('#bfa273'), 2);
  c.drawLine(98, 64, 162, 57, hex('#bfa273'), 2);
  c.addOutline(hex('#191410cc'));
  saveAsset('retiro_pier.png', c, {
    palette: ['#7c573a', '#5c3e28', '#ffdf88', '#bfa273'],
    inspiration: 'retiro-pier-boat.png weathered wooden dock & lantern',
  });
}

{
  // Wooden directional signpost matching retiro-pleamar-low.png
  const c = new PixelCanvas(76, 100);
  const wood = [hex('#8c6240'), hex('#634329'), hex('#3d2717')];
  c.fillEllipse(38, 89, 14, 6, (x, y, d) => bayerPick(x, y, d, [hex('#545a63'), hex('#373b42')]));
  c.fillRect(35, 22, 6, 67, wood[1]);
  c.fillRect(14, 28, 48, 14, wood[0]);
  c.fillRect(16, 46, 42, 12, wood[1]);
  c.fillRect(20, 33, 34, 2, hex('#ead9b8'));
  c.fillRect(22, 50, 28, 2, hex('#ead9b8'));
  c.addOutline(hex('#171310cc'));
  saveAsset('retiro_waypost.png', c, {
    palette: ['#8c6240', '#634329', '#ead9b8'],
    inspiration: 'retiro-pleamar-low.png wooden directional sign',
  });
}

// =========================================================
// 3. Vegetation (4 distinct pine archetypes + ferns/shrubs)
// =========================================================
function buildPine(idx, lean, doubleCrown, mossy) {
  const c = new PixelCanvas(144, 216);
  const bark = [hex('#6d4c37'), hex('#4e3424'), hex('#311f15')];
  const leaves = mossy
    ? [hex('#648d56'), hex('#446b3e'), hex('#29482a'), hex('#192d1b')]
    : [hex('#547e4c'), hex('#3a5f38'), hex('#244127'), hex('#152918')];

  // Trunk with curved wind lean
  for (let y = 55; y < 204; y++) {
    const t = (204 - y) / 149;
    const cx = Math.round(72 + lean * t * t * 18);
    const hw = Math.max(2, Math.round(7 - t * 4));
    for (let dx = -hw; dx <= hw; dx++) {
      c.set(cx + dx, y, bayerPick(cx + dx, y, (dx + hw) / (hw * 2), bark));
    }
  }
  // Tiered bough tufts (layered painterly clusters instead of flat triangle)
  const tiers = doubleCrown ? 7 : 6;
  for (let tier = 0; tier < tiers; tier++) {
    const yBase = 44 + tier * 21;
    const t = tier / (tiers - 1);
    const cx = Math.round(72 + lean * (1 - t) * (1 - t) * 16);
    const width = 18 + tier * 8.5 + (doubleCrown && tier % 2 === 1 ? 6 : 0);
    const height = 16 + tier * 2;
    c.fillEllipse(cx, yBase, width, height, (x, y, d, dx, dy) => {
      const edgeNoise = fbm(x * 0.14, y * 0.14, 400 + idx * 17, 2);
      if (d > 0.72 + (edgeNoise - 0.5) * 0.45) return null;
      const shade = (dx * 0.25 + dy * 0.45 + 0.5) * 0.7 + edgeNoise * 0.3;
      return bayerPick(x, y, shade, leaves);
    });
  }
  c.addOutline(hex('#121e14cc'));
  saveAsset(`pine_tree_${idx}.png`, c, {
    palette: ['#547e4c', '#3a5f38', '#244127', '#4e3424'],
    inspiration: 'Eastward / retiro-pleamar-high coastal conifers (4 archetypes)',
  });
}
buildPine(0, 0.0, false, false);
buildPine(1, 0.9, false, false); // Wind-bent cliff pine
buildPine(2, -0.4, true, false); // Double-crown lush pine
buildPine(3, 0.4, true, true);   // Gnarled mossy ancient pine

{
  const c = new PixelCanvas(88, 56);
  const fronds = [hex('#719f59'), hex('#4b7740'), hex('#294927')];
  for (let f = -3; f <= 3; f++) {
    const ang = -Math.PI * 0.5 + f * 0.28;
    const len = 36 - Math.abs(f) * 3;
    for (let s = 4; s < len; s++) {
      const bx = 44 + Math.cos(ang) * s;
      const by = 48 + Math.sin(ang) * s * 0.85;
      const w = Math.max(1, Math.round((1 - s / len) * 5));
      for (let d = -w; d <= w; d++) {
        c.set(bx + d, by, bayerPick(Math.round(bx), Math.round(by), s / len, fronds));
      }
    }
  }
  c.addOutline(hex('#142214aa'));
  saveAsset('fern_cluster.png', c, {
    palette: ['#719f59', '#4b7740', '#294927'],
    inspiration: 'Coastal woodland undergrowth',
  });
}

{
  const c = new PixelCanvas(92, 64);
  const cols = [hex('#678c52'), hex('#45673b'), hex('#274126')];
  for (const [bx, by, rx, ry] of [[32, 42, 22, 16], [56, 40, 24, 18], [44, 30, 20, 16]]) {
    c.fillEllipse(bx, by, rx, ry, (x, y, d, dx, dy) => {
      const n = fbm(x * 0.18, y * 0.18, 511, 2);
      if (d > 0.78 + (n - 0.5) * 0.4) return null;
      return bayerPick(x, y, (dy + 1) * 0.4 + n * 0.35, cols);
    });
  }
  c.addOutline(hex('#121c12aa'));
  saveAsset('coastal_shrub.png', c, {
    palette: ['#678c52', '#45673b', '#274126'],
    inspiration: 'Cliff coastal brush',
  });
}

{
  const c = new PixelCanvas(64, 68);
  const cols = [hex('#8ea964'), hex('#5d7b41'), hex('#374f28')];
  for (let s = 0; s < 9; s++) {
    const sx = 12 + s * 5;
    const sway = (s - 4) * 2.5;
    const h = 34 + (s % 3) * 10;
    for (let y = 0; y < h; y++) {
      const t = y / h;
      c.set(sx + sway * t * t, 64 - y, bayerPick(sx, y, 1 - t, cols));
    }
  }
  saveAsset('reeds_tuft.png', c, {
    palette: ['#8ea964', '#5d7b41', '#374f28'],
    inspiration: 'Cove edge marsh grass & reeds',
  });
}

// =========================================================
// 4. Cliffs, Basalt, Sea Arch, Waterfall, Paths, Railing
// =========================================================
{
  // Sculpted natural basalt coastal headland (sloped craggy crest, no boxy top)
  const c = new PixelCanvas(220, 260);
  const rock = [hex('#5e646e'), hex('#444952'), hex('#2f333b'), hex('#1d2026')];
  const moss = [hex('#5b7c47'), hex('#3d5732'), hex('#263921')];
  for (let x = 10; x < 210; x++) {
    const nx = (x - 110) / 100;
    const peakShape = nx * nx * 62 + Math.sin(x * 0.05) * 14 + fbm(x * 0.05, 1.3, 81) * 26;
    const topY = Math.round(16 + peakShape);
    for (let y = topY; y < 258; y++) {
      const slopeOut = Math.max(0, (1 - (y - topY) / 230)) * 20 * Math.abs(nx);
      if (x < 12 + slopeOut || x > 208 - slopeOut) continue;
      const facet = fbm(x * 0.07, y * 0.045, 83, 3);
      const col = (x % 24 < 2) ? 0.16 : 0.0;
      const t = facet * 0.65 + (nx * 0.16 + 0.16) + col;
      c.set(x, y, bayerPick(x, y, t, rock));
      if (y < topY + 14 + fbm(x * 0.12, 0.2, 85) * 10) {
        c.set(x, y, bayerPick(x, y, (y - topY) / 22, moss));
      }
    }
  }
  c.addOutline(hex('#12151acc'));
  saveAsset('basalt_cliff_tall.png', c, {
    palette: ['#5e646e', '#444952', '#2f333b', '#5b7c47'],
    inspiration: 'retiro-pleamar-low volcanic basalt craggy bluff',
  });
}

{
  const c = new PixelCanvas(260, 180);
  const rock = [hex('#5a6069'), hex('#40454d'), hex('#2a2e35'), hex('#191c21')];
  for (let y = 16; y < 176; y++) {
    for (let x = 18; x < 242; x++) {
      const archDx = (x - 130) / 56;
      const archDy = (y - 178) / 104;
      const inHole = (archDx * archDx + archDy * archDy) < 0.85;
      if (inHole) continue;
      const outerDx = (x - 130) / 112;
      const outerDy = (y - 176) / 154;
      const n = fbm(x * 0.06, y * 0.06, 91, 3);
      if (outerDx * outerDx + outerDy * outerDy > 0.92 + (n - 0.5) * 0.2) continue;
      c.set(x, y, bayerPick(x, y, n * 0.7 + (y / 180) * 0.3, rock));
    }
  }
  c.addOutline(hex('#13161acc'));
  saveAsset('sea_arch.png', c, {
    palette: ['#5a6069', '#40454d', '#2a2e35'],
    inspiration: 'Stormwreck lower cove natural coastal sea arch',
  });
}

{
  const c = new PixelCanvas(110, 240);
  const rock = [hex('#495059'), hex('#32373f'), hex('#20242a')];
  const water = [hex('#e6f8ff'), hex('#8cdaf0'), hex('#3fa4c4'), hex('#246e8e')];
  for (let y = 10; y < 232; y++) {
    for (let x = 10; x < 100; x++) {
      const dx = Math.abs(x - 55);
      if (dx < 26 && dx > 20) {
        c.set(x, y, bayerPick(x, y, fbm(x * 0.1, y * 0.1, 101), rock));
      } else if (dx <= 20) {
        const streak = fbm(x * 0.25, y * 0.06, 102, 2);
        const shade = (dx / 20) * 0.45 + streak * 0.55;
        c.set(x, y, bayerPick(x, y, shade, water));
      }
    }
  }
  c.fillEllipse(55, 224, 34, 12, (x, y, d) => {
    const col = bayerPick(x, y, d, water);
    return [col[0], col[1], col[2], Math.round((1 - d * 0.65) * 210)];
  });
  saveAsset('cliff_waterfall.png', c, {
    palette: ['#e6f8ff', '#8cdaf0', '#3fa4c4', '#32373f'],
    inspiration: 'Coastal cliff spring cascade into coves',
  });
}

function buildSeamlessPath(filename, paletteStops, pebbleStops, seed) {
  const c = new PixelCanvas(512, 128);
  for (let x = 0; x < 512; x++) {
    const wave = Math.sin((x / 512) * Math.PI * 2) * 3 + Math.cos((x / 512) * Math.PI * 6) * 2;
    const topY = Math.round(16 + wave);
    for (let y = topY; y < 128; y++) {
      const sx = x % 512;
      const n = smoothNoise(Math.cos((sx / 512) * Math.PI * 2) * 3 + 4, y * 0.08 + Math.sin((sx / 512) * Math.PI * 2) * 3, seed);
      const t = ((y - topY) / 112) * 0.55 + n * 0.45;
      c.set(x, y, bayerPick(x, y, t, paletteStops));
    }
  }
  for (let p = 0; p < 34; p++) {
    const px = Math.round(hash2(p, 1, seed) * 490) + 10;
    const py = Math.round(28 + hash2(p, 2, seed) * 65);
    const rx = 3 + (p % 5);
    const ry = 2 + (p % 3);
    c.fillEllipse(px, py, rx, ry, (x, y, d) => bayerPick(x, y, d, pebbleStops));
  }
  saveAsset(filename, c, {
    palette: paletteStops.map(p => `#${p.slice(0, 3).map(v => v.toString(16).padStart(2, '0')).join('')}`),
    inspiration: 'Seamless non-repeating organic cliff/cove/stone ground band',
  });
}
buildSeamlessPath('path_dirt_cliff.png', [hex('#a97d4d'), hex('#8a6037'), hex('#6b4827'), hex('#4e341d')], [hex('#666b73'), hex('#444952')], 301);
buildSeamlessPath('path_sand_cove.png', [hex('#d4b180'), hex('#b48d5d'), hex('#8d6941'), hex('#664a2d')], [hex('#5b616b'), hex('#3d424a')], 302);
buildSeamlessPath('path_rock_ledge.png', [hex('#717782'), hex('#565b66'), hex('#3e424b'), hex('#292c33')], [hex('#496a40'), hex('#343942')], 303);

{
  const c = new PixelCanvas(180, 64);
  const wood = [hex('#9c6e46'), hex('#734d2d'), hex('#4c321b')];
  for (const px of [18, 90, 162]) {
    c.fillRect(px - 3, 14, 7, 46, wood[1]);
    c.fillRect(px - 3, 14, 3, 46, wood[0]);
  }
  c.fillRect(4, 22, 172, 5, wood[0]);
  c.fillRect(4, 25, 172, 2, wood[2]);
  c.fillRect(4, 39, 172, 4, wood[1]);
  c.addOutline(hex('#1c140ecc'));
  saveAsset('rail_wooden.png', c, {
    palette: ['#9c6e46', '#734d2d', '#4c321b'],
    inspiration: 'retiro-pleamar-high wooden cliffside safety fence',
  });
}

// =========================================================
// 5. Pleamar 60m Stairs, B1 Cave Mouth, Aguas Termales, Camp Marker
// =========================================================
{
  // Full ridge mountain with organic left shoulder & carved 60m stairs descending right
  const c = new PixelCanvas(320, 260);
  const rock = [hex('#595f68'), hex('#3f444d'), hex('#292d35'), hex('#191c22')];
  const moss = [hex('#587944'), hex('#3a542f')];
  const step = [hex('#a6967f'), hex('#7a6e5e'), hex('#51483d')];
  for (let x = 12; x < 308; x++) {
    const progress = (x - 12) / 296;
    const ridgeTop = progress < 0.22
      ? Math.round(135 - (progress / 0.22) * 108 + fbm(x * 0.06, 0.4, 405) * 10)
      : Math.round(27 + ((progress - 0.22) / 0.78) * 176 + Math.sin(x * 0.05) * 6 + fbm(x * 0.06, 0.5, 405) * 10);
    for (let y = ridgeTop; y < 256; y++) {
      const n = fbm(x * 0.065, y * 0.06, 406, 3);
      if (y < ridgeTop + 12 && progress < 0.82) {
        c.set(x, y, bayerPick(x, y, (y - ridgeTop) / 12, moss));
      } else {
        c.set(x, y, bayerPick(x, y, n * 0.72 + ((y - ridgeTop) / 220) * 0.22, rock));
      }
    }
  }
  for (let s = 0; s < 19; s++) {
    const sx = 76 + s * 11;
    const sy = 36 + s * 9;
    c.fillRect(sx, sy, 22, 6, step[0]);
    c.fillRect(sx, sy + 6, 22, 3, step[2]);
    if (s % 3 === 0) {
      c.fillRect(sx + 2, sy - 15, 4, 17, hex('#6c4b30'));
    }
  }
  c.drawLine(78, 21, 282, 200, hex('#bda272'), 2);
  c.addOutline(hex('#111418cc'));
  saveAsset('pleamar_stairs_60m.png', c, {
    palette: ['#595f68', '#3f444d', '#a6967f', '#587944'],
    inspiration: 'Adventure p.17 sloped 60m natural rock stairway to Pleamar',
  });
}

{
  // Cuevas de Pleamar B1 headland silhouette & mouth over sea level with iridescent shimmer & fungi
  const c = new PixelCanvas(340, 240);
  const rock = [hex('#4b515c'), hex('#343942'), hex('#21252c'), hex('#111318')];
  const moss = [hex('#4f7140'), hex('#334c2b')];
  for (let y = 14; y < 228; y++) {
    const slope = Math.pow(Math.max(0, 1 - y / 220), 1.45) * 68;
    const minX = Math.round(14 + slope + Math.sin(y * 0.06) * 7);
    const maxX = Math.round(326 - slope * 0.9 - Math.cos(y * 0.05) * 8);
    for (let x = minX; x < maxX; x++) {
      const edgeNoise = fbm(x * 0.045, y * 0.045, 520, 3);
      const cdx = (x - 170) / 74;
      const cdy = (y - 228) / 132;
      const inMouth = (cdx * cdx + cdy * cdy) < 0.85 + (edgeNoise - 0.5) * 0.12;
      if (inMouth) {
        const depth = Math.max(0, 1 - Math.sqrt(cdx * cdx + cdy * cdy));
        const glow = y > 165 ? hex('#22848f') : hex('#141b28');
        c.set(x, y, mixCol(hex('#0a0d14'), glow, depth * 0.55));
      } else if (y < 48 + fbm(x * 0.09, 0.2, 525) * 20) {
        c.set(x, y, bayerPick(x, y, (y - 14) / 50, moss));
      } else {
        c.set(x, y, bayerPick(x, y, edgeNoise * 0.72 + (y / 240) * 0.22, rock));
      }
    }
  }
  for (const [fx, fy, col] of [[96, 178, hex('#58f0e4')], [108, 172, hex('#a27bf7')], [232, 180, hex('#4be0d2')], [245, 168, hex('#e883d8')]]) {
    c.fillEllipse(fx, fy, 12, 10, (_x, _y, d) => [col[0], col[1], col[2], Math.round((1 - d) * 95)]);
    c.fillEllipse(fx, fy - 2, 5, 3, col);
    c.fillRect(fx - 1, fy, 2, 4, hex('#d7e2e8'));
  }
  c.addOutline(hex('#0c0e14dd'));
  saveAsset('pleamar_b1_cave.png', c, {
    palette: ['#4b515c', '#21252c', '#22848f', '#58f0e4', '#a27bf7'],
    inspiration: 'Cuevas de pleamar - Dia.jpg & pleamar-coves-b1.png cave arch',
  });
}

{
  // Hot Springs Cove with asymmetric basalt boulders, steam, & bioluminescent mushrooms
  const c = new PixelCanvas(280, 160);
  const rock = [hex('#555a63'), hex('#383c44'), hex('#212429')];
  const pool = [hex('#b8fff4'), hex('#4ae2d2'), hex('#1d9ba4'), hex('#115f6e')];
  for (const [bx, by, rx, ry] of [[140, 110, 118, 36], [52, 102, 34, 24], [224, 104, 38, 26], [90, 84, 26, 16], [190, 84, 28, 16], [70, 130, 24, 14], [202, 132, 26, 14]]) {
    c.fillEllipse(bx, by, rx, ry, (x, y, d) => {
      const n = fbm(x * 0.1, y * 0.1, 610);
      if (d > 0.85 + (n - 0.5) * 0.25) return null;
      return bayerPick(x, y, d * 0.65 + n * 0.35, rock);
    });
  }
  c.fillEllipse(140, 106, 94, 25, (x, y, d) => {
    const wave = fbm(x * 0.12, y * 0.2, 611, 2);
    return bayerPick(x, y, (1 - d) * 0.4 + wave * 0.6, pool);
  });
  for (const [mx, my, col] of [[44, 88, hex('#6cf6e6')], [58, 82, hex('#f38ee3')], [216, 86, hex('#7cf49e')], [230, 94, hex('#6cf6e6')]]) {
    c.fillEllipse(mx, my, 11, 9, (_x, _y, d) => [col[0], col[1], col[2], Math.round((1 - d) * 100)]);
    c.fillEllipse(mx, my - 2, 5, 3, col);
    c.fillRect(mx - 1, my, 2, 5, hex('#dbe5eb'));
  }
  for (const [sx, sy] of [[105, 56], [146, 44], [184, 60]]) {
    c.fillEllipse(sx, sy, 18, 22, (x, y, d) => {
      const n = fbm(x * 0.1, y * 0.1, 615);
      if (n < 0.34) return null;
      return [225, 250, 252, Math.round((1 - d) * 95)];
    });
  }
  saveAsset('hot_springs_pool.png', c, {
    palette: ['#b8fff4', '#4ae2d2', '#1d9ba4', '#383c44', '#f38ee3'],
    inspiration: 'Agitación aguas termales - Dia.jpg & PDF p.14',
  });
}

{
  // Camp detour marker inspired by camp-forest-pleamar.png
  const c = new PixelCanvas(200, 150);
  const tarp = [hex('#c8b08a'), hex('#9c8462'), hex('#6e5b41')];
  const wood = [hex('#6d4b31'), hex('#452d1c')];
  c.fillRect(24, 46, 5, 76, wood[1]);
  c.fillRect(112, 52, 5, 72, wood[1]);
  for (let y = 36; y < 74; y++) {
    for (let x = 26; x < 114; x++) {
      c.set(x, y, bayerPick(x, y, (y - 36) / 38 * 0.8 + fbm(x * 0.1, y * 0.1, 701) * 0.2, tarp));
    }
  }
  // Cauldron tripod + warm embers
  c.drawLine(146, 114, 158, 72, wood[0], 2);
  c.drawLine(170, 114, 158, 72, wood[0], 2);
  c.fillEllipse(158, 108, 12, 8, (_x, _y, d) => mixCol(hex('#ffdf80'), hex('#e05626'), d));
  c.fillEllipse(158, 92, 6, 6, hex('#23252a'));
  c.addOutline(hex('#17130fcc'));
  saveAsset('camp_canvas_props.png', c, {
    palette: ['#c8b08a', '#9c8462', '#ffdf80', '#e05626'],
    inspiration: 'camp-forest-pleamar.png roadside campsite awning & hearth',
  });
}

// =========================================================
// 6. Rowboat, Dragon Bones Reef, Wreck Debris & Compass Rose
// =========================================================
{
  // Canonical wooden rowboat matching retiro-pier-boat.png
  const c = new PixelCanvas(176, 78);
  const oak = [hex('#a97c52'), hex('#855a37'), hex('#5c3b21'), hex('#3b2312')];
  const bench = [hex('#d5b181'), hex('#b08a5d')];
  for (let y = 20; y < 68; y++) {
    const t = (y - 20) / 48;
    const indent = Math.round(t * t * 28);
    for (let x = 14 + indent; x < 162 - indent; x++) {
      const plank = (y % 7 === 0) ? 0.28 : 0.0;
      const bowCurve = Math.abs(x - 88) > 54 ? 0.2 : 0.0;
      c.set(x, y, bayerPick(x, y, t * 0.65 + plank + bowCurve, oak));
    }
  }
  // Gunwale rim & thwarts (seats) matching 3D hull benches
  c.fillRect(14, 20, 148, 5, oak[0]);
  for (const bx of [54, 88, 122]) {
    c.fillRect(bx - 10, 24, 20, 4, bench[0]);
    c.fillRect(bx - 10, 28, 20, 2, bench[1]);
  }
  c.addOutline(hex('#1a110acc'));
  saveAsset('rowboat_hull.png', c, {
    palette: ['#a97c52', '#855a37', '#5c3b21', '#d5b181'],
    inspiration: 'retiro-pier-boat.png sculpted wooden rowboat hull',
  });
}

{
  const c = new PixelCanvas(68, 24);
  const wood = [hex('#c79f6d'), hex('#926942'), hex('#5b3d24')];
  c.drawLine(8, 6, 48, 15, wood[0], 3);
  c.fillEllipse(54, 17, 10, 4, (x, y, d) => bayerPick(x, y, d, wood));
  c.addOutline(hex('#1a120bcc'));
  saveAsset('rowboat_oar.png', c, { palette: ['#c79f6d', '#926942', '#5b3d24'], inspiration: 'Rowboat wooden oar' });
}

{
  const c = new PixelCanvas(28, 38);
  c.fillEllipse(14, 20, 12, 12, (_x, _y, d) => [255, 205, 105, Math.round((1 - d) * 140)]);
  c.fillRect(10, 12, 8, 12, hex('#2c241d'));
  c.fillRect(11, 14, 6, 8, hex('#ffe58c'));
  c.fillRect(9, 10, 10, 3, hex('#3a3028'));
  saveAsset('rowboat_lantern.png', c, { palette: ['#ffe58c', '#2c241d'], inspiration: 'Bow lantern for dusk/night crossings' });
}

{
  const c = new PixelCanvas(148, 40);
  for (let x = 8; x < 140; x++) {
    const t = 1 - Math.abs(x - 74) / 68;
    const h = Math.round(t * 14);
    for (let y = 20 - h; y <= 20 + h; y++) {
      if (fbm(x * 0.2, y * 0.25, 790) > 0.42) {
        c.set(x, y, [225, 246, 255, Math.round(t * 175)]);
      }
    }
  }
  saveAsset('rowboat_wake.png', c, { palette: ['#e1f6ff'], inspiration: 'Sea of Stars 2D boat wake foam' });
}

{
  // Monumental golden-ivory dragon bones & sculpted horned skull on jagged reef (Adventure p. 22)
  const c = new PixelCanvas(320, 190);
  const rock = [hex('#444b54'), hex('#2c3138'), hex('#1a1e24')];
  const bone = [hex('#efe4c4'), hex('#cbb788'), hex('#998359'), hex('#635235')];
  for (const [rx, ry, rw, rh] of [[160, 166, 138, 24], [64, 158, 36, 18], [244, 158, 42, 20]]) {
    c.fillEllipse(rx, ry, rw, rh, (x, y, d) => bayerPick(x, y, d * 0.6 + fbm(x * 0.08, y * 0.1, 801) * 0.4, rock));
  }
  // Curved colossal ribcage arching over reef
  for (let r = 0; r < 6; r++) {
    const rx = 48 + r * 30;
    const height = 92 + (r % 2) * 16 - Math.abs(r - 2.5) * 10;
    for (let s = 0; s < height; s++) {
      const t = s / height;
      const bx = rx + Math.sin(t * 2.5) * 24 - t * 14;
      const by = 160 - s;
      const thick = Math.max(2, Math.round(7.5 * (1 - t * 0.6)));
      c.fillEllipse(bx, by, thick, 4, (x, _y, d) => bayerPick(x, by, d * 0.55 + t * 0.35, bone));
    }
  }
  // Sculpted horned dragon skull & upper snout + dark orbital socket
  for (let y = 92; y < 146; y++) {
    for (let x = 218; x < 292; x++) {
      const dx = (x - 246) / 30;
      const dy = (y - 120) / 18;
      const snout = x > 246 ? Math.max(0, 1 - (x - 246) / 48) : 1.0;
      if (dx * dx * 0.6 + dy * dy / (snout * snout + 0.15) < 1.0) {
        c.set(x, y, bayerPick(x, y, (y - 92) / 54 * 0.7 + fbm(x * 0.12, y * 0.12, 809) * 0.3, bone));
      }
    }
  }
  c.fillEllipse(244, 114, 7, 5, hex('#1b1d22')); // eye socket
  c.fillRect(262, 130, 26, 4, hex('#1f2228')); // jaw line + fangs
  for (const fx of [266, 274, 282]) c.fillRect(fx, 129, 2, 5, bone[0]);
  // Sweeping dragon horns curving up-left
  for (let s = 0; s < 42; s++) {
    const t = s / 42;
    const hx1 = 236 - t * 24;
    const hy1 = 104 - Math.sin(t * 2.0) * 34 - t * 12;
    const hx2 = 250 - t * 18;
    const hy2 = 100 - Math.sin(t * 1.9) * 30 - t * 10;
    c.fillEllipse(hx1, hy1, Math.max(1, 5 - t * 4), Math.max(1, 4 - t * 3), bone[1]);
    c.fillEllipse(hx2, hy2, Math.max(1, 4 - t * 3), Math.max(1, 3 - t * 2.5), bone[0]);
  }
  c.addOutline(hex('#14171ccc'));
  saveAsset('dragon_bones_reef.png', c, {
    palette: ['#efe4c4', '#cbb788', '#998359', '#2c3138'],
    inspiration: 'Adventure p.22 giant golden dragon bones over reef',
  });
}

function buildDebris(name, seed) {
  const c = new PixelCanvas(128, 64);
  const wood = [hex('#75664b'), hex('#564b37'), hex('#373023')];
  c.drawLine(20, 44, 96, 22, wood[1], 6);
  c.drawLine(36, 48, 108, 38, wood[2], 4);
  if (seed % 2 === 0) c.fillEllipse(68, 34, 12, 8, (x, y, d) => bayerPick(x, y, d, wood));
  c.addOutline(hex('#161614cc'));
  saveAsset(name, c, { palette: ['#75664b', '#564b37'], inspiration: 'Drifting wreck timber' });
}
buildDebris('wreck_debris_a.png', 1);
buildDebris('wreck_debris_b.png', 2);

function buildCompassRose(filename, ghostMist = false) {
  // Faithful to pecio-compass-rose.png: weathered mossy green-brown hull, tattered beige sail,
  // C1 climbable rigging shrouds on south/starboard side, C9 dark stern hull breach!
  const c = new PixelCanvas(440, 280);
  const hull = [hex('#767a5e'), hex('#595c44'), hex('#3f402e'), hex('#27271c')];
  const trim = [hex('#543d2b'), hex('#38271b')];
  const sail = [hex('#dfd4b6'), hex('#b9ad8d'), hex('#8c8164')];

  // Hull listing slightly on reef rock with splintered jagged C9 stern breach
  for (let y = 148; y < 246; y++) {
    const t = (y - 148) / 98;
    const tilt = Math.round((y - 180) * 0.05);
    const leftX = 34 + Math.round(t * t * 44) + tilt;
    const rightX = 408 - Math.round(t * 24);
    for (let x = leftX; x < rightX; x++) {
      const nHole = fbm(x * 0.16, y * 0.14, 922, 2);
      const breachDist = Math.hypot((x - 344) / (26 + nHole * 14), (y - 208) / (20 + nHole * 10));
      if (breachDist < 0.92) {
        c.set(x, y, mixCol(hex('#0a0d12'), hex('#162b38'), breachDist * 0.35));
        continue;
      }
      if (breachDist >= 0.92 && breachDist < 1.12 && nHole > 0.48) {
        c.set(x, y, trim[0]); // jagged splintered wood framing C9 hole
        continue;
      }
      const plank = (y % 8 === 0) ? 0.26 : 0.0;
      const moss = fbm(x * 0.06, y * 0.06, 901, 2) * 0.4;
      c.set(x, y, bayerPick(x, y, t * 0.45 + plank + moss, hull));
    }
  }
  // Raised forecastle / quarterdeck railings with open posts
  c.fillRect(36, 134, 90, 16, trim[0]);
  c.fillRect(306, 124, 98, 26, trim[0]);
  for (let px = 38; px < 400; px += 14) {
    c.fillRect(px, px > 300 ? 116 : (px < 126 ? 126 : 140), 3, 10, trim[1]);
  }
  c.fillRect(36, 126, 90, 3, trim[1]);
  c.fillRect(126, 140, 180, 3, trim[1]);
  c.fillRect(306, 116, 98, 3, trim[1]);
  // Broken mizzen spar on stern
  c.fillRect(344, 74, 8, 52, trim[1]);
  c.drawLine(346, 90, 388, 66, trim[0], 3);
  // Bowsprit left
  c.drawLine(46, 144, 6, 118, trim[0], 5);

  // Main mast & yards
  c.fillRect(210, 22, 11, 134, trim[1]);
  c.fillRect(142, 46, 144, 6, trim[0]);
  c.fillRect(156, 92, 118, 5, trim[0]);

  // Tattered tattered beige main sail matching pecio-compass-rose.png
  for (let y = 50; y < 102; y++) {
    for (let x = 152; x < 276; x++) {
      const tear = fbm(x * 0.14, y * 0.12, 912, 2);
      if (y > 82 && tear < 0.56) continue;
      if (tear < 0.26) continue;
      c.set(x, y, bayerPick(x, y, (y - 50) / 52 * 0.6 + tear * 0.35, sail));
    }
  }
  // C1 South climbable shroud rigging lines (left/center hull edge up to top mast)
  for (let r = 0; r < 4; r++) {
    c.drawLine(158 + r * 14, 152, 212 + r * 2, 32, hex('#7d6144'), 1.5);
  }
  for (let rung = 46; rung < 148; rung += 12) {
    const t = (rung - 32) / 120;
    const xA = Math.round(212 + (158 - 212) * t);
    const xB = Math.round(218 + (200 - 218) * t);
    c.drawLine(xA, rung, xB, rung, hex('#7d6144'), 1);
  }

  // Optional misty curse veil for State `curse_broken_mist`
  if (ghostMist) {
    for (let y = 0; y < 280; y++) {
      for (let x = 0; x < 440; x++) {
        if (c.alphaAt(x, y) > 0) {
          const idx = (y * c.w + x) * 4;
          const mist = fbm(x * 0.05, y * 0.05, 999);
          c.buf[idx] = Math.round(c.buf[idx] * 0.55 + 218 * 0.45);
          c.buf[idx + 1] = Math.round(c.buf[idx + 1] * 0.55 + 232 * 0.45);
          c.buf[idx + 2] = Math.round(c.buf[idx + 2] * 0.55 + 240 * 0.45);
          c.buf[idx + 3] = Math.round(c.buf[idx + 3] * (0.45 + mist * 0.35));
        }
      }
    }
  } else {
    c.addOutline(hex('#131618cc'));
  }

  saveAsset(filename, c, {
    palette: ['#767a5e', '#595c44', '#dfd4b6', '#543d2b'],
    inspiration: 'pecio-compass-rose.png mossy oak deck, tattered sails, C1 shrouds & C9 stern breach',
  });
}
buildCompassRose('compass_rose_wreck.png', false);
buildCompassRose('compass_rose_ghost_mist.png', true);

// =========================================================
// 7. Wildlife (gull, crab, firefly)
// =========================================================
{
  const c = new PixelCanvas(44, 32);
  c.drawLine(6, 14, 18, 10, hex('#f3f6fa'), 3);
  c.drawLine(18, 10, 26, 16, hex('#e1e6ee'), 3);
  c.drawLine(26, 16, 38, 10, hex('#f3f6fa'), 3);
  c.fillEllipse(22, 16, 6, 3, hex('#ffffff'));
  c.fillRect(28, 15, 4, 2, hex('#ebb042'));
  c.addOutline(hex('#202630aa'));
  saveAsset('wildlife_gull.png', c, { palette: ['#ffffff', '#ebb042'], inspiration: 'Coastal sea gull' });
}
{
  const c = new PixelCanvas(28, 20);
  c.fillEllipse(14, 11, 7, 5, hex('#cf4d38'));
  c.fillRect(6, 7, 4, 3, hex('#e86d54'));
  c.fillRect(18, 7, 4, 3, hex('#e86d54'));
  c.drawLine(7, 14, 4, 17, hex('#963222'), 1);
  c.drawLine(21, 14, 24, 17, hex('#963222'), 1);
  saveAsset('wildlife_crab.png', c, { palette: ['#cf4d38', '#e86d54'], inspiration: 'camp-coastal-refuge.png tiny red crabs' });
}
{
  const c = new PixelCanvas(16, 16);
  c.fillEllipse(8, 8, 7, 7, (_x, _y, d) => [165, 250, 190, Math.round((1 - d) * 200)]);
  c.fillEllipse(8, 8, 2, 2, hex('#ffffff'));
  saveAsset('wildlife_firefly.png', c, { palette: ['#a5fabe', '#ffffff'], inspiration: 'Dusk cliff/forest fireflies' });
}

fs.writeFileSync(path.join(TARGET_DIR, 'SOURCE_MANIFEST.json'), JSON.stringify(MANIFEST, null, 2));
console.log(`GENERATED_TRAVEL_2D_ART count=${MANIFEST.assets.length} dir=${TARGET_DIR}`);
