// tools/pngprobe.mjs — 截图取色（目验证据链）：node tools/pngprobe.mjs img.png x,y x,y ...
// 只支持 8bit RGB/RGBA、非隔行；够取 UI 色块。
import { readFileSync } from 'node:fs';
import { inflateSync } from 'node:zlib';

const [file, ...pts] = process.argv.slice(2);
const b = readFileSync(file);
if (b.subarray(0, 8).toString('hex') !== '89504e470d0a1a0a') throw new Error('不是 PNG');
let off = 8, w = 0, h = 0, ct = 0, bd = 0, inter = 0;
const idat = [];
while (off < b.length) {
  const len = b.readUInt32BE(off);
  const type = b.toString('ascii', off + 4, off + 8);
  const data = b.subarray(off + 8, off + 8 + len);
  if (type === 'IHDR') {
    w = data.readUInt32BE(0); h = data.readUInt32BE(4); bd = data[8]; ct = data[9]; inter = data[12];
  } else if (type === 'IDAT') idat.push(data);
  else if (type === 'IEND') break;
  off += 12 + len;
}
if (bd !== 8 || inter !== 0) throw new Error(`暂不支持 bitDepth=${bd} interlace=${inter}`);
const ch = ct === 6 ? 4 : ct === 2 ? 3 : ct === 0 ? 1 : (() => { throw new Error('colorType ' + ct); })();
const raw = inflateSync(Buffer.concat(idat));
const stride = w * ch;
const out = Buffer.alloc(h * stride);
let p = 0;
for (let y = 0; y < h; y++) {
  const ft = raw[p++];
  for (let x = 0; x < stride; x++) {
    const v = raw[p++];
    const a = x >= ch ? out[y * stride + x - ch] : 0;
    const up = y > 0 ? out[(y - 1) * stride + x] : 0;
    const ul = y > 0 && x >= ch ? out[(y - 1) * stride + x - ch] : 0;
    let val;
    switch (ft) {
      case 0: val = v; break;
      case 1: val = v + a; break;
      case 2: val = v + up; break;
      case 3: val = v + ((a + up) >> 1); break;
      case 4: {
        const pa = Math.abs(up - ul), pb = Math.abs(a - ul), pc = Math.abs(a + up - 2 * ul);
        val = v + (pa <= pb && pa <= pc ? a : pb <= pc ? up : ul);
        break;
      }
      default: throw new Error('filter ' + ft);
    }
    out[y * stride + x] = val & 255;
  }
}
console.log(`${file} ${w}x${h} ch=${ch}`);
// scan:<r>,<g>,<b>,<tol> —— 找最接近该色的像素包围盒（验证色块是否真的画出来了）
for (const s of pts) {
  if (!s.startsWith('scan:')) continue;
  const [r, g, bl, tol = 24] = s.slice(5).split(',').map(Number);
  let n = 0, x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = y * stride + x * ch;
      if (Math.abs(out[i] - r) <= tol && Math.abs(out[i + 1] - g) <= tol && Math.abs(out[i + 2] - bl) <= tol) {
        n++;
        if (x < x0) x0 = x;
        if (y < y0) y0 = y;
        if (x > x1) x1 = x;
        if (y > y1) y1 = y;
      }
    }
  }
  console.log(`scan rgb(${r},${g},${bl})±${tol}: n=${n} box=${n ? `${x0},${y0}..${x1},${y1}` : 'none'}`);
}
for (const s of pts) {
  const [x, y] = s.split(',').map(Number);
  const i = y * stride + x * ch;
  console.log(`(${x},${y}) = rgb(${out[i]},${out[i + 1]},${out[i + 2]})${ch === 4 ? ' a=' + out[i + 3] : ''}`);
}
