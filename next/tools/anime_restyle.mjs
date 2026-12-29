// 日式动漫风素材后处理：抠白底、裁边、面积重采样、回填到原画布、生成检查拼图。
// 用法：
//   node next/tools/anime_restyle.mjs fit <生成图.png> <原素材.png> <输出.png> [--thresh 236] [--sat 24] [--fill 0.98]
//   node next/tools/anime_restyle.mjs montage <输出.png> <格宽> <格高> <列数> <图1> <图2> ...
//   node next/tools/anime_restyle.mjs info <图.png>
import fs from 'node:fs';
import zlib from 'node:zlib';

const crcTable = (() => {
	const t = new Uint32Array(256);
	for (let n = 0; n < 256; n++) {
		let c = n;
		for (let k = 0; k < 8; k++) c = (c & 1) ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
		t[n] = c >>> 0;
	}
	return t;
})();
function crc32(buf) {
	let c = 0xFFFFFFFF;
	for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 0xFF] ^ (c >>> 8);
	return (c ^ 0xFFFFFFFF) >>> 0;
}

export function decodePNG(buf) {
	if (buf.readUInt32BE(0) !== 0x89504E47) throw new Error('不是 PNG');
	let pos = 8, width = 0, height = 0, bitDepth = 0, colorType = 0, interlace = 0;
	const idat = [];
	let plte = null, trns = null;
	while (pos < buf.length) {
		const len = buf.readUInt32BE(pos);
		const type = buf.toString('ascii', pos + 4, pos + 8);
		const data = buf.subarray(pos + 8, pos + 8 + len);
		pos += 12 + len;
		if (type === 'IHDR') { width = data.readUInt32BE(0); height = data.readUInt32BE(4); bitDepth = data[8]; colorType = data[9]; interlace = data[12]; }
		else if (type === 'PLTE') plte = Buffer.from(data);
		else if (type === 'tRNS') trns = Buffer.from(data);
		else if (type === 'IDAT') idat.push(data);
		else if (type === 'IEND') break;
	}
	if (bitDepth !== 8 || interlace !== 0) throw new Error(`不支持的 PNG: depth=${bitDepth} interlace=${interlace}`);
	const ch = colorType === 0 ? 1 : colorType === 2 ? 3 : colorType === 3 ? 1 : colorType === 4 ? 2 : colorType === 6 ? 4 : (() => { throw new Error('colorType ' + colorType); })();
	const raw = zlib.inflateSync(Buffer.concat(idat));
	const bpp = ch, stride = width * bpp;
	const out = Buffer.alloc(height * stride);
	let prev = Buffer.alloc(stride);
	for (let y = 0; y < height; y++) {
		const f = raw[y * (stride + 1)];
		const line = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1));
		const cur = out.subarray(y * stride, (y + 1) * stride);
		for (let x = 0; x < stride; x++) {
			const a = x >= bpp ? cur[x - bpp] : 0, b = prev[x], c = x >= bpp ? prev[x - bpp] : 0;
			let v = line[x];
			if (f === 1) v = (v + a) & 255;
			else if (f === 2) v = (v + b) & 255;
			else if (f === 3) v = (v + ((a + b) >> 1)) & 255;
			else if (f === 4) { const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c); v = (v + (pa <= pb && pa <= pc ? a : pb <= pc ? b : c)) & 255; }
			else if (f !== 0) throw new Error('filter ' + f);
			cur[x] = v;
		}
		prev = cur;
	}
	const rgba = Buffer.alloc(width * height * 4);
	for (let i = 0; i < width * height; i++) {
		let r, g, b, a = 255;
		if (colorType === 0) r = g = b = out[i];
		else if (colorType === 4) { r = g = b = out[i * 2]; a = out[i * 2 + 1]; }
		else if (colorType === 2) { r = out[i * 3]; g = out[i * 3 + 1]; b = out[i * 3 + 2]; }
		else if (colorType === 6) { r = out[i * 4]; g = out[i * 4 + 1]; b = out[i * 4 + 2]; a = out[i * 4 + 3]; }
		else if (colorType === 3) { const idx = out[i]; r = plte[idx * 3]; g = plte[idx * 3 + 1]; b = plte[idx * 3 + 2]; if (trns && idx < trns.length) a = trns[idx]; }
		rgba[i * 4] = r; rgba[i * 4 + 1] = g; rgba[i * 4 + 2] = b; rgba[i * 4 + 3] = a;
	}
	return { width, height, data: rgba };
}

export function encodePNG(width, height, rgba) {
	const stride = width * 4;
	const raw = Buffer.alloc((stride + 1) * height);
	for (let y = 0; y < height; y++) {
		raw[y * (stride + 1)] = 0;
		rgba.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride);
	}
	const comp = zlib.deflateSync(raw, { level: 9 });
	const chunk = (type, data) => {
		const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
		const t = Buffer.from(type, 'ascii');
		const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(Buffer.concat([t, data])));
		return Buffer.concat([len, t, data, crc]);
	};
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(width, 0); ihdr.writeUInt32BE(height, 4);
	ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
	return Buffer.concat([
		Buffer.from([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
		chunk('IHDR', ihdr), chunk('IDAT', comp), chunk('IEND', Buffer.alloc(0)),
	]);
}

export function readImage(p) {
	const b = fs.readFileSync(p);
	return decodePNG(b);
}

// 从四边泛洪抠掉近白底；返回新 alpha 已写入的副本
export function knockOutWhite(img, { thresh = 236, sat = 24, soft = 12, holes = false } = {}) {
	const { width: w, height: h, data } = img;
	const out = Buffer.from(data);
	const isBg = (i) => {
		const r = data[i * 4], g = data[i * 4 + 1], b = data[i * 4 + 2];
		const mn = Math.min(r, g, b), mx = Math.max(r, g, b);
		return mn >= thresh && mx - mn <= sat;
	};
	if (holes) {
		// 封闭白洞（如弓弦与弓臂围出的白底）直接全抠；白羽/高光类素材勿开
		for (let i = 0; i < w * h; i++) if (isBg(i)) out[i * 4 + 3] = 0;
		return { width: w, height: h, data: out };
	}
	const seen = new Uint8Array(w * h);
	const stack = [];
	for (let x = 0; x < w; x++) { stack.push(x, 0, x, h - 1); }
	for (let y = 0; y < h; y++) { stack.push(0, y, w - 1, y); }
	while (stack.length) {
		const y = stack.pop(), x = stack.pop();
		if (x < 0 || y < 0 || x >= w || y >= h) continue;
		const k = y * w + x;
		if (seen[k]) continue;
		seen[k] = 1;
		if (!isBg(k)) continue;
		out[k * 4 + 3] = 0;
		stack.push(x + 1, y, x - 1, y, x, y + 1, x, y - 1);
	}
	// 去白边：紧邻透明区的浅色像素按接近白色程度降低 alpha
	const alpha0 = Buffer.from(out);
	for (let y = 0; y < h; y++) {
		for (let x = 0; x < w; x++) {
			const k = y * w + x;
			if (alpha0[k * 4 + 3] === 0) continue;
			let near = false;
			for (let dy = -1; dy <= 1 && !near; dy++) {
				for (let dx = -1; dx <= 1; dx++) {
					const nx = x + dx, ny = y + dy;
					if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
					if (alpha0[(ny * w + nx) * 4 + 3] === 0) { near = true; break; }
				}
			}
			if (!near) continue;
			const r = data[k * 4], g = data[k * 4 + 1], b = data[k * 4 + 2];
			const mn = Math.min(r, g, b), mx = Math.max(r, g, b);
			if (mx - mn <= sat && mn >= thresh - soft) {
				const a = Math.max(0, Math.min(255, Math.round((thresh - mn) / soft * 255)));
				if (a < 40) out[k * 4 + 3] = 0;
			}
		}
	}
	return { width: w, height: h, data: out };
}

export function trimBBox(img, alphaMin = 8) {
	const { width: w, height: h, data } = img;
	let x0 = w, y0 = h, x1 = -1, y1 = -1;
	for (let y = 0; y < h; y++) {
		for (let x = 0; x < w; x++) {
			if (data[(y * w + x) * 4 + 3] >= alphaMin) {
				if (x < x0) x0 = x; if (x > x1) x1 = x;
				if (y < y0) y0 = y; if (y > y1) y1 = y;
			}
		}
	}
	if (x1 < 0) return null;
	return { x0, y0, x1, y1, w: x1 - x0 + 1, h: y1 - y0 + 1 };
}

export function crop(img, b) {
	const { width: w, data } = img;
	const out = Buffer.alloc(b.w * b.h * 4);
	for (let y = 0; y < b.h; y++) {
		data.copy(out, y * b.w * 4, ((b.y0 + y) * w + b.x0) * 4, ((b.y0 + y) * w + b.x0 + b.w) * 4);
	}
	return { width: b.w, height: b.h, data: out };
}

// 预乘 alpha 的面积平均重采样（放大时退化为双线性）
export function resample(img, dw, dh) {
	const { width: sw, height: sh, data } = img;
	const out = Buffer.alloc(dw * dh * 4);
	const pm = new Float32Array(sw * sh * 4);
	for (let i = 0; i < sw * sh; i++) {
		const a = data[i * 4 + 3] / 255;
		pm[i * 4] = data[i * 4] * a; pm[i * 4 + 1] = data[i * 4 + 1] * a; pm[i * 4 + 2] = data[i * 4 + 2] * a; pm[i * 4 + 3] = a;
	}
	const fx = sw / dw, fy = sh / dh;
	if (fx >= 1 && fy >= 1) {
		for (let dy = 0; dy < dh; dy++) {
			const sy0 = dy * fy, sy1 = (dy + 1) * fy;
			for (let dx = 0; dx < dw; dx++) {
				const sx0 = dx * fx, sx1 = (dx + 1) * fx;
				let r = 0, g = 0, b = 0, a = 0, wsum = 0;
				for (let y = Math.floor(sy0); y < Math.min(sh, Math.ceil(sy1)); y++) {
					const wy = Math.min(y + 1, sy1) - Math.max(y, sy0);
					if (wy <= 0) continue;
					for (let x = Math.floor(sx0); x < Math.min(sw, Math.ceil(sx1)); x++) {
						const wx = Math.min(x + 1, sx1) - Math.max(x, sx0);
						if (wx <= 0) continue;
						const wgt = wx * wy, k = (y * sw + x) * 4;
						r += pm[k] * wgt; g += pm[k + 1] * wgt; b += pm[k + 2] * wgt; a += pm[k + 3] * wgt; wsum += wgt;
					}
				}
				const o = (dy * dw + dx) * 4;
				if (wsum > 0 && a > 0) {
					out[o] = Math.round(Math.min(255, r / a)); out[o + 1] = Math.round(Math.min(255, g / a)); out[o + 2] = Math.round(Math.min(255, b / a));
					out[o + 3] = Math.round(Math.min(1, a / wsum) * 255);
				}
			}
		}
	} else {
		// 双线性（预乘后插值）
		const sample = (fx2, fy2) => {
			const x = Math.max(0, Math.min(sw - 1, fx2)), y = Math.max(0, Math.min(sh - 1, fy2));
			const x0 = Math.floor(x), y0 = Math.floor(y), x1 = Math.min(sw - 1, x0 + 1), y1 = Math.min(sh - 1, y0 + 1);
			const tx = x - x0, ty = y - y0;
			const res = [0, 0, 0, 0];
			for (let c = 0; c < 4; c++) {
				const v00 = pm[(y0 * sw + x0) * 4 + c], v10 = pm[(y0 * sw + x1) * 4 + c], v01 = pm[(y1 * sw + x0) * 4 + c], v11 = pm[(y1 * sw + x1) * 4 + c];
				res[c] = (v00 * (1 - tx) + v10 * tx) * (1 - ty) + (v01 * (1 - tx) + v11 * tx) * ty;
			}
			return res;
		};
		for (let dy = 0; dy < dh; dy++) {
			for (let dx = 0; dx < dw; dx++) {
				const v = sample((dx + 0.5) * fx - 0.5, (dy + 0.5) * fy - 0.5);
				const o = (dy * dw + dx) * 4;
				if (v[3] > 0) {
					out[o] = Math.round(Math.min(255, v[0] / v[3])); out[o + 1] = Math.round(Math.min(255, v[1] / v[3])); out[o + 2] = Math.round(Math.min(255, v[2] / v[3]));
					out[o + 3] = Math.round(Math.min(1, v[3]) * 255);
				}
			}
		}
	}
	return { width: dw, height: dh, data: out };
}

function fitInto(src, boxW, boxH) {
	const s = Math.min(boxW / src.width, boxH / src.height);
	const dw = Math.max(1, Math.round(src.width * s)), dh = Math.max(1, Math.round(src.height * s));
	return resample(src, dw, dh);
}

function parseArgs(argv) {
	const pos = [], opt = {};
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		if (a.startsWith('--')) { opt[a.slice(2)] = argv[++i]; } else pos.push(a);
	}
	return { pos, opt };
}

const isMain = process.argv[1] && process.argv[1].replace(/\\/g, '/').endsWith('anime_restyle.mjs');
if (isMain) {
	const [cmd, ...rest] = process.argv.slice(2);
	const { pos, opt } = parseArgs(rest);
	if (cmd === 'fit') {
		const genPath = pos[0], origPath = pos[1], outPath = pos[2];
		const thresh = Number(opt.thresh ?? 236), sat = Number(opt.sat ?? 24), fill = Number(opt.fill ?? 0.985);
		const holes = opt.holes === '1' || opt.holes === 'true';
		const origImg = readImage(origPath);
		const ob = trimBBox(origImg);
		const gen = readImage(genPath);
		const cut = knockOutWhite(gen, { thresh, sat, holes });
		const gb = trimBBox(cut);
		if (!gb) throw new Error('生成图抠底后为空：' + genPath);
		const trimmed = crop(cut, gb);
		const canvas = { width: origImg.width, height: origImg.height, data: Buffer.alloc(origImg.width * origImg.height * 4) };
		if (opt.mode === 'canvas' || !ob) {
			const boxW = Math.round(origImg.width * fill), boxH = Math.round(origImg.height * fill);
			const rs = fitInto(trimmed, boxW, boxH);
			const ox = Math.round((canvas.width - rs.width) / 2), oy = canvas.height - rs.height - Math.round(canvas.height * (1 - fill));
			for (let y = 0; y < rs.height; y++) rs.data.copy(canvas.data, ((oy + y) * canvas.width + ox) * 4, y * rs.width * 4, (y + 1) * rs.width * 4);
		} else if (opt.stretch === '1' || opt.stretch === 'true') {
			// 非等比拉伸到原 bbox（用于超长墙条等长宽比极端的素材）
			const rs = resample(trimmed, Math.max(1, Math.round(ob.w * fill)), Math.max(1, Math.round(ob.h * fill)));
			const cx = ob.x0 + Math.round((ob.w - rs.width) / 2);
			const oy = ob.y1 - rs.height + 1;
			for (let y = 0; y < rs.height; y++) rs.data.copy(canvas.data, ((oy + y) * canvas.width + cx) * 4, y * rs.width * 4, (y + 1) * rs.width * 4);
		} else {
			const rs = fitInto(trimmed, Math.max(1, Math.round(ob.w * fill)), Math.max(1, Math.round(ob.h * fill)));
			const cx = ob.x0 + Math.round((ob.w - rs.width) / 2);
			const oy = ob.y1 - rs.height + 1;
			for (let y = 0; y < rs.height; y++) rs.data.copy(canvas.data, ((oy + y) * canvas.width + cx) * 4, y * rs.width * 4, (y + 1) * rs.width * 4);
		}
		fs.writeFileSync(outPath, encodePNG(canvas.width, canvas.height, canvas.data));
		console.log(`fit ${origPath} <- ${genPath}  origBox=${ob ? `${ob.w}x${ob.h}@${ob.x0},${ob.y0}` : '空'} genBox=${gb.w}x${gb.h}`);
	} else if (cmd === 'direct') {
		// 不透明贴图（UI 9-slice、图标等）：生成图中心裁到目标长宽比，整幅重采样到 W×H 并强制不透明
		const [genPath, outPath, wStr, hStr] = pos;
		const W = Number(wStr), H = Number(hStr);
		const gen = readImage(genPath);
		const targetAR = W / H, srcAR = gen.width / gen.height;
		let cw = gen.width, ch = gen.height;
		if (srcAR > targetAR) cw = Math.round(gen.height * targetAR); else ch = Math.round(gen.width / targetAR);
		const cx = Math.floor((gen.width - cw) / 2), cy = Math.floor((gen.height - ch) / 2);
		const cut = crop(gen, { x0: cx, y0: cy, x1: cx + cw - 1, y1: cy + ch - 1, w: cw, h: ch });
		const rs = resample(cut, W, H);
		for (let i = 0; i < W * H; i++) rs.data[i * 4 + 3] = 255;
		fs.writeFileSync(outPath, encodePNG(W, H, rs.data));
		console.log(`direct ${genPath} -> ${outPath} ${W}x${H} crop=${cw}x${ch}`);
	} else if (cmd === 'montage') {
		const [outPath, cw, ch, cols, ...files] = pos;
		const CW = Number(cw), CH = Number(ch), COLS = Number(cols);
		const rows = Math.ceil(files.length / COLS);
		const W = CW * COLS, H = CH * rows;
		const canvas = { width: W, height: H, data: Buffer.alloc(W * H * 4) };
		// 棋盘格底，便于看透明边
		for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
			const c = ((Math.floor(x / 16) + Math.floor(y / 16)) % 2) ? 205 : 235;
			const k = (y * W + x) * 4; canvas.data[k] = c; canvas.data[k + 1] = c; canvas.data[k + 2] = c; canvas.data[k + 3] = 255;
		}
		files.forEach((f, i) => {
			const img = readImage(f);
			const rs = fitInto(img, CW - 4, CH - 4);
			const ox = (i % COLS) * CW + Math.round((CW - rs.width) / 2), oy = Math.floor(i / COLS) * CH + Math.round((CH - rs.height) / 2);
			for (let y = 0; y < rs.height; y++) for (let x = 0; x < rs.width; x++) {
				const s = (y * rs.width + x) * 4, a = rs.data[s + 3] / 255;
				if (a <= 0) continue;
				const d = ((oy + y) * W + ox + x) * 4;
				canvas.data[d] = Math.round(rs.data[s] * a + canvas.data[d] * (1 - a));
				canvas.data[d + 1] = Math.round(rs.data[s + 1] * a + canvas.data[d + 1] * (1 - a));
				canvas.data[d + 2] = Math.round(rs.data[s + 2] * a + canvas.data[d + 2] * (1 - a));
			}
		});
		fs.writeFileSync(outPath, encodePNG(W, H, canvas.data));
		console.log('montage ' + outPath + ' ' + W + 'x' + H);
	} else if (cmd === 'info') {
		for (const f of pos) {
			const img = readImage(f);
			const b = trimBBox(img);
			console.log(`${f}: ${img.width}x${img.height} box=${b ? `${b.w}x${b.h}@${b.x0},${b.y0}` : '空'}`);
		}
	} else {
		console.error('未知命令'); process.exit(1);
	}
}
