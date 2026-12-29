// art_pose.mjs — V13 首夜美术驱动：生成图抠白底 → 裁 bbox → 定墨高落脚点。
// 复用 anime_restyle.mjs 的解码/抠底/重采样；输出 RGBA PNG，尺寸不变。
//
//   node next/tools/art_pose.mjs pose <gen.png> <out.png> [--ink=110] [--foot=48,126] [--w=96] [--h=128] [--holes=1] [--thresh=236] [--sat=24] [--scale-from=<已处理out.png>]
//   node next/tools/art_pose.mjs alpha <file.png> [...]   # 原地抠白底（保持尺寸），用于既有初稿
//   node next/tools/art_pose.mjs hflip <in.png> [out.png] # 水平镜像（东向翻西向），省略 out 原地
//   node next/tools/art_pose.mjs wav <out.wav> <秒> [--hz=48000]  # 静音占位 WAV（16 位单声道）
import fs from 'node:fs';
import { readImage, encodePNG, knockOutWhite, trimBBox, crop, resample } from './anime_restyle.mjs';

const [cmd, ...rest] = process.argv.slice(2);
const pos = rest.filter(a => !a.startsWith('--'));
const opt = {};
for (const a of rest) if (a.startsWith('--')) { const i = a.indexOf('='); opt[a.slice(2, i < 0 ? undefined : i)] = i < 0 ? '1' : a.slice(i + 1); }

function paste(canvas, img, ox, oy) {
	for (let y = 0; y < img.height; y++) {
		const cy = oy + y;
		if (cy < 0 || cy >= canvas.height) continue;
		for (let x = 0; x < img.width; x++) {
			const cx = ox + x;
			if (cx < 0 || cx >= canvas.width) continue;
			img.data.copy(canvas.data, (cy * canvas.width + cx) * 4, (y * img.width + x) * 4, (y * img.width + x + 1) * 4);
		}
	}
}

function keyAndTrim(genPath) {
	const gen = readImage(genPath);
	const cut = knockOutWhite(gen, { thresh: Number(opt.thresh ?? 236), sat: Number(opt.sat ?? 24), holes: opt.holes === '1' });
	const b = trimBBox(cut);
	if (!b) throw new Error('抠底后为空：' + genPath);
	return crop(cut, b);
}

if (cmd === 'pose') {
	const [genPath, outPath] = pos;
	const W = Number(opt.w ?? 96), H = Number(opt.h ?? 128);
	const ink = Number(opt.ink ?? 110);
	const [fx, fy] = (opt.foot ?? '48,126').split(',').map(Number);
	const trimmed = keyAndTrim(genPath);
	// 站姿按墨高，倒地等横姿按宽上限，取小者
	const maxw = Number(opt.maxw ?? 92);
	let scale = Math.min(ink / trimmed.height, maxw / trimmed.width);
	const dw = Math.max(1, Math.round(trimmed.width * scale));
	const dh = Math.max(1, Math.round(trimmed.height * scale));
	const rs = resample(trimmed, dw, dh);
	const canvas = { width: W, height: H, data: Buffer.alloc(W * H * 4) };
	if (opt.center) {
		const [cx, cy] = opt.center.split(',').map(Number);
		paste(canvas, rs, Math.round(cx - dw / 2), Math.round(cy - dh / 2));
		console.log(`pose ${outPath} <- ${genPath} genBox=${trimmed.width}x${trimmed.height} scale=${scale.toFixed(3)} center=(${cx},${cy})`);
	} else {
		paste(canvas, rs, Math.round(fx - dw / 2), Math.round(fy - dh + 1));
		console.log(`pose ${outPath} <- ${genPath} genBox=${trimmed.width}x${trimmed.height} scale=${scale.toFixed(3)} ink=${dh} foot=(${fx},${fy})`);
	}
	fs.writeFileSync(outPath, encodePNG(W, H, canvas.data));
} else if (cmd === 'keyc') {
	// 纯色底（如品红）按色差全局抠底，用于带灰影渐变的生成图。
	// 实测：品红底有亮→暗渐变，tol 要盖住暗角与角点色差（约 130，用 140）；
	// 生成图右下角「AI生成」水印约百像素块，mincc=200 滤掉否则 bbox 被撑大压低缩放；
	// 白底生成图别走 keyc（tol 会吃奶白主体），走 pose/alpha。
	const [genPath, outPath] = pos;
	const W = Number(opt.w ?? 96), H = Number(opt.h ?? 128);
	const ink = Number(opt.ink ?? 110);
	const maxw = Number(opt.maxw ?? 92);
	const tol = Number(opt.tol ?? 70);
	const gen = readImage(genPath);
	const d0 = gen.data;
	const cr = d0[0], cg = d0[1], cb = d0[2];
	const out = Buffer.from(d0);
	for (let i = 0; i < gen.width * gen.height; i++) {
		const dr = d0[i * 4] - cr, dg = d0[i * 4 + 1] - cg, db = d0[i * 4 + 2] - cb;
		if (dr * dr + dg * dg + db * db <= tol * tol) out[i * 4 + 3] = 0;
	}
	const b0 = trimBBox({ width: gen.width, height: gen.height, data: out });
	if (!b0) throw new Error('抠底后为空：' + genPath);
	// 去散点：只保留像素数 >= mincc 的连通块，避免抗锯齿杂点撑大 bbox
	const mincc = Number(opt.mincc ?? 64);
	const seen = new Uint8Array(gen.width * gen.height);
	const stack = [];
	for (let s = 0; s < gen.width * gen.height; s++) {
		if (out[s * 4 + 3] === 0 || seen[s]) continue;
		const comp = [s]; seen[s] = 1;
		for (let i = 0; i < comp.length; i++) {
			const k = comp[i], x = k % gen.width, y = (k / gen.width) | 0;
			for (const [nx, ny] of [[x + 1, y], [x - 1, y], [x, y + 1], [x, y - 1]]) {
				if (nx < 0 || ny < 0 || nx >= gen.width || ny >= gen.height) continue;
				const nk = ny * gen.width + nx;
				if (seen[nk] || out[nk * 4 + 3] === 0) continue;
				seen[nk] = 1; comp.push(nk);
			}
		}
		if (comp.length < mincc) for (const k of comp) out[k * 4 + 3] = 0;
	}
	const b = trimBBox({ width: gen.width, height: gen.height, data: out });
	if (!b) throw new Error('抠底后为空：' + genPath);
	const trimmed = crop({ width: gen.width, height: gen.height, data: out }, b);
	const scale = Math.min(ink / trimmed.height, maxw / trimmed.width);
	const dw = Math.max(1, Math.round(trimmed.width * scale));
	const dh = Math.max(1, Math.round(trimmed.height * scale));
	const rs = resample(trimmed, dw, dh);
	const canvas = { width: W, height: H, data: Buffer.alloc(W * H * 4) };
	if (opt.center) {
		const [cx, cy] = opt.center.split(',').map(Number);
		paste(canvas, rs, Math.round(cx - dw / 2), Math.round(cy - dh / 2));
	} else {
		const [fx, fy] = (opt.foot ?? '48,126').split(',').map(Number);
		paste(canvas, rs, Math.round(fx - dw / 2), Math.round(fy - dh + 1));
	}
	fs.writeFileSync(outPath, encodePNG(W, H, canvas.data));
	console.log(`keyc ${outPath} <- ${genPath} bg=${cr},${cg},${cb} genBox=${b.w}x${b.h} scale=${scale.toFixed(3)}`);
} else if (cmd === 'hflip') {
	// 水平镜像（原地或另存）：东向图翻成西向，八向批少画一半。
	//   node art_pose.mjs hflip <in.png> [out.png]   # 省略 out 则原地
	const [inPath, outPath] = pos;
	const img = readImage(inPath);
	const out = Buffer.alloc(img.width * img.height * 4);
	for (let y = 0; y < img.height; y++) {
		for (let x = 0; x < img.width; x++) {
			img.data.copy(out, (y * img.width + (img.width - 1 - x)) * 4, (y * img.width + x) * 4, (y * img.width + x + 1) * 4);
		}
	}
	fs.writeFileSync(outPath ?? inPath, encodePNG(img.width, img.height, out));
	console.log(`hflip ${outPath ?? inPath} <- ${inPath} ${img.width}x${img.height}`);
} else if (cmd === 'alpha') {
	for (const f of pos) {
		const img = readImage(f);
		const cut = knockOutWhite(img, { thresh: Number(opt.thresh ?? 228), sat: Number(opt.sat ?? 26), holes: opt.holes === '1' });
		fs.writeFileSync(f, encodePNG(img.width, img.height, cut.data));
		const b = trimBBox(cut);
		console.log(`alpha ${f} ${img.width}x${img.height} box=${b ? `${b.w}x${b.h}@${b.x0},${b.y0}` : '空'}`);
	}
} else if (cmd === 'wav') {
	const [outPath, secStr] = pos;
	const hz = Number(opt.hz ?? 48000);
	const frames = Math.round(hz * Number(secStr));
	const data = Buffer.alloc(frames * 2); // 静音
	const hdr = Buffer.alloc(44);
	hdr.write('RIFF', 0); hdr.writeUInt32LE(36 + data.length, 4); hdr.write('WAVE', 8);
	hdr.write('fmt ', 12); hdr.writeUInt32LE(16, 16); hdr.writeUInt16LE(1, 20); hdr.writeUInt16LE(1, 22);
	hdr.writeUInt32LE(hz, 24); hdr.writeUInt32LE(hz * 2, 28); hdr.writeUInt16LE(2, 32); hdr.writeUInt16LE(16, 34);
	hdr.write('data', 36); hdr.writeUInt32LE(data.length, 40);
	fs.writeFileSync(outPath, Buffer.concat([hdr, data]));
	console.log(`wav ${outPath} ${hz}Hz mono16 ${frames}帧 ${secStr}s 静音占位`);
} else {
	console.error('未知命令：pose|alpha|wav'); process.exit(1);
}
