// tools/pngcrop.mjs — 截图裁切放大（目验局部）：node tools/pngcrop.mjs in.png x y w h scale out.png
// 输出 8bit RGB PNG（filter 0 + deflate），只用于放大看局部，不做二次压缩优化。
import { readFileSync, writeFileSync } from 'node:fs';
import { deflateSync, inflateSync } from 'node:zlib';

let T = null;
const [file, xs, ys, ws, hs, ss, out] = process.argv.slice(2);
const b = readFileSync(file);
let off = 8, W = 0, H = 0, ct = 0, bd = 0, inter = 0;
const idat = [];
while (off < b.length) {
  const len = b.readUInt32BE(off);
  const type = b.toString('ascii', off + 4, off + 8);
  const data = b.subarray(off + 8, off + 8 + len);
  if (type === 'IHDR') { W = data.readUInt32BE(0); H = data.readUInt32BE(4); bd = data[8]; ct = data[9]; inter = data[12]; }
  else if (type === 'IDAT') idat.push(data);
  else if (type === 'IEND') break;
  off += 12 + len;
}
if (bd !== 8 || inter !== 0) throw new Error('bitDepth/interlace 不支持');
const ch = ct === 6 ? 4 : 3;
const raw = inflateSync(Buffer.concat(idat));
const stride = W * ch;
const px = Buffer.alloc(H * stride);
for (let y = 0; y < H; y++) {
  const ft = raw[y * (stride + 1)];
  const row = raw.subarray(y * (stride + 1) + 1, y * (stride + 1) + 1 + stride);
  for (let x = 0; x < stride; x++) {
    const a = x >= ch ? px[y * stride + x - ch] : 0;
    const up = y > 0 ? px[(y - 1) * stride + x] : 0;
    const ul = y > 0 && x >= ch ? px[(y - 1) * stride + x - ch] : 0;
    let v = row[x];
    if (ft === 1) v += a;
    else if (ft === 2) v += up;
    else if (ft === 3) v += (a + up) >> 1;
    else if (ft === 4) {
      const pa = Math.abs(up - ul), pb = Math.abs(a - ul), pc = Math.abs(a + up - 2 * ul);
      v += pa <= pb && pa <= pc ? a : pb <= pc ? up : ul;
    }
    px[y * stride + x] = v & 255;
  }
}
const x0 = Number(xs), y0 = Number(ys), cw = Number(ws), chh = Number(hs), sc = Number(ss || 1);
const ow = cw * sc, oh = chh * sc;
const buf = Buffer.alloc(oh * (ow * 3 + 1));
for (let y = 0; y < oh; y++) {
  buf[y * (ow * 3 + 1)] = 0;
  const sy = y0 + Math.floor(y / sc);
  for (let x = 0; x < ow; x++) {
    const sx = x0 + Math.floor(x / sc);
    const si = sy * stride + sx * ch;
    const di = y * (ow * 3 + 1) + 1 + x * 3;
    buf[di] = px[si]; buf[di + 1] = px[si + 1]; buf[di + 2] = px[si + 2];
  }
}
const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(ow, 0); ihdr.writeUInt32BE(oh, 4); ihdr[8] = 8; ihdr[9] = 2;
const chunks = [
  [Buffer.from('IHDR'), ihdr],
  [Buffer.from('IDAT'), deflateSync(buf)],
  [Buffer.from('IEND'), Buffer.alloc(0)],
];
const parts = [Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])];
for (const [type, data] of chunks) {
  const head = Buffer.alloc(8);
  head.writeUInt32BE(data.length, 0);
  type.copy(head, 4);
  const crc = crc32(Buffer.concat([type, data]));
  parts.push(head, data, (() => { const c = Buffer.alloc(4); c.writeUInt32BE(crc >>> 0, 0); return c; })());
}
writeFileSync(out, Buffer.concat(parts));
console.log(`${out} ${ow}x${oh} (源 ${x0},${y0} ${cw}x${chh}，原图 ${W}x${H})`);


function crc32(buf) {
  if (!T) {
    T = new Int32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      T[n] = c;
    }
  }
  let c = 0xffffffff;
  for (const v of buf) c = T[(c ^ v) & 255] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
