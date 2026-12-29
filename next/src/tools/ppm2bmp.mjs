// ppm2bmp.mjs — P6 PPM → BMP（无依赖，供 fwsim 帧目检）
import fs from 'node:fs';
const [,, src, dst] = process.argv;
const b = fs.readFileSync(src);
let p = 0;
const tok = () => { while (b[p] <= 32) p++; let s = ''; while (p < b.length && b[p] > 32) s += String.fromCharCode(b[p++]); return s; };
if (tok() !== 'P6') throw new Error('not P6');
const w = +tok(), h = +tok(); tok(); p++; // maxval + 单空格
const row = w * 3, pad = (4 - (row % 4)) % 4, dataSize = (row + pad) * h;
const out = Buffer.alloc(54 + dataSize);
out.write('BM', 0); out.writeUInt32LE(54 + dataSize, 2); out.writeUInt32LE(54, 10);
out.writeUInt32LE(40, 14); out.writeInt32LE(w, 18); out.writeInt32LE(-h, 22); // 自顶向下
out.writeUInt16LE(1, 26); out.writeUInt16LE(24, 28); out.writeUInt32LE(dataSize, 34);
for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
  const i = 54 + y * (row + pad) + x * 3, s = p + (y * w + x) * 3;
  out[i] = b[s + 2]; out[i + 1] = b[s + 1]; out[i + 2] = b[s];
}
fs.writeFileSync(dst, out);
console.log('ok', w + 'x' + h, dst);
