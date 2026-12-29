// art_sfx.mjs — V13 成品音效合成：48kHz mono16 短音，覆盖 art/audio/ 五件静音占位。
// 纯程序合成（噪声+正弦+单极点滤波），不依赖外部素材。A03 口径：短、干、可循环不炸耳。
//
//   node next/tools/art_sfx.mjs [outdir=next/art/audio]
import fs from 'node:fs';
import path from 'node:path';

const HZ = 48000;
const out = process.argv[2] ?? 'next/art/audio';

function wav(samples) {
	let peak = 0;
	for (const v of samples) peak = Math.max(peak, Math.abs(v));
	const g = peak > 0 ? 0.85 / peak : 1;
	const data = Buffer.alloc(samples.length * 2);
	for (let i = 0; i < samples.length; i++) data.writeInt16LE(Math.round(Math.max(-1, Math.min(1, samples[i] * g)) * 32767), i * 2);
	const hdr = Buffer.alloc(44);
	hdr.write('RIFF', 0); hdr.writeUInt32LE(36 + data.length, 4); hdr.write('WAVE', 8);
	hdr.write('fmt ', 12); hdr.writeUInt32LE(16, 16); hdr.writeUInt16LE(1, 20); hdr.writeUInt16LE(1, 22);
	hdr.writeUInt32LE(HZ, 24); hdr.writeUInt32LE(HZ * 2, 28); hdr.writeUInt16LE(2, 32); hdr.writeUInt16LE(16, 34);
	hdr.write('data', 36); hdr.writeUInt32LE(data.length, 40);
	return Buffer.concat([hdr, data]);
}

const buf = sec => new Float64Array(Math.round(HZ * sec));
let seed = 20261217;
const rnd = () => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff * 2 - 1;

// 单极点低通
function lowpass(x, fc) {
	const a = Math.exp(-2 * Math.PI * fc / HZ);
	const y = new Float64Array(x.length);
	let p = 0;
	for (let i = 0; i < x.length; i++) { p = a * p + (1 - a) * x[i]; y[i] = p; }
	return y;
}

// 共振带通（噪声扫频用）：低通减更低通
function bandpass(x, fc, q) {
	const hi = lowpass(x, fc * (1 + q));
	const lo = lowpass(x, fc * (1 - q));
	const y = new Float64Array(x.length);
	for (let i = 0; i < x.length; i++) y[i] = hi[i] - lo[i];
	return y;
}

function noise(n) { const x = new Float64Array(n); for (let i = 0; i < n; i++) x[i] = rnd(); return x; }

// 脚步：低通噪声踏地 + 85Hz 正弦体感，快衰减
function step() {
	const s = buf(0.12), n = lowpass(noise(s.length), 420);
	for (let i = 0; i < s.length; i++) {
		const t = i / HZ;
		s[i] = n[i] * Math.exp(-t / 0.018) * 0.9 + Math.sin(2 * Math.PI * 85 * t) * Math.exp(-t / 0.030) * 0.5;
	}
	return s;
}

// 受击：噪声拍 + 220→140Hz 金属闷_ring_
function hit() {
	const s = buf(0.15), n = lowpass(noise(s.length), 1800);
	for (let i = 0; i < s.length; i++) {
		const t = i / HZ;
		const f = 220 - 80 * Math.min(1, t / 0.10);
		s[i] = n[i] * Math.exp(-t / 0.012) * 0.8 + Math.sin(2 * Math.PI * f * t) * Math.exp(-t / 0.045) * 0.7;
	}
	return s;
}

// 施法布料/风：三段定频带通（900/1600/2400Hz）交叉淡化近似扫频，软起软落
function silk() {
	const s = buf(0.20), n = noise(s.length);
	const seg = [bandpass(n, 900, 0.35), bandpass(n, 1600, 0.35), bandpass(n, 2400, 0.35)];
	for (let i = 0; i < s.length; i++) {
		const k = i / s.length * 2;
		const a = k < 1 ? 1 - k : 0, b = k < 1 ? k : 2 - k, c = k > 1 ? k - 1 : 0;
		const env = Math.sin(Math.PI * Math.min(1, i / s.length)) ** 1.5;
		s[i] = (seg[0][i] * a + seg[1][i] * Math.max(0, b) + seg[2][i] * c) * env * 3.2;
	}
	return s;
}

// 法术回响：880Hz  ping_ + 两次衰减重复（660/550Hz）
function echo() {
	const s = buf(0.30);
	const ping = (t0, f, amp, dec) => {
		for (let i = Math.round(t0 * HZ); i < s.length; i++) {
			const t = (i - t0 * HZ) / HZ;
			s[i] += (Math.sin(2 * Math.PI * f * t) + 0.3 * Math.sin(4 * Math.PI * f * t)) * Math.exp(-t / dec) * amp;
		}
	};
	ping(0, 880, 0.8, 0.05);
	ping(0.09, 660, 0.4, 0.05);
	ping(0.18, 550, 0.2, 0.05);
	return s;
}

// 拾取：660→990Hz 双 blip，三角味（加二次谐波）
function loot() {
	const s = buf(0.25);
	const blip = (t0, f, dur, amp) => {
		const i0 = Math.round(t0 * HZ), i1 = Math.min(s.length, i0 + Math.round(dur * HZ));
		for (let i = i0; i < i1; i++) {
			const t = (i - i0) / HZ;
			const env = Math.sin(Math.PI * (i - i0) / (i1 - i0));
			s[i] += (Math.sin(2 * Math.PI * f * t) + 0.25 * Math.sin(4 * Math.PI * f * t)) * env * amp;
		}
	};
	blip(0, 660, 0.07, 0.7);
	blip(0.07, 990, 0.10, 0.8);
	return s;
}

fs.mkdirSync(out, { recursive: true });
for (const [name, fn] of [['step', step], ['hit', hit], ['silk', silk], ['echo', echo], ['loot', loot]]) {
	const s = fn();
	const f = path.join(out, name + '.wav');
	fs.writeFileSync(f, wav(s));
	let rms = 0, peak = 0;
	for (const v of s) { rms += v * v; peak = Math.max(peak, Math.abs(v)); }
	console.log(`sfx ${f} ${(s.length / HZ).toFixed(2)}s rms=${Math.sqrt(rms / s.length).toFixed(3)} peak=${peak.toFixed(3)}`);
}

// Two-bar percussion loops match the grassland and cave scores. The soft
// bed is separate so it can continue during exploration and duck in combat.
function drum(bpm) {
	const beat = 60 / bpm, s = buf(8 * beat), n = bandpass(noise(s.length), 2300, .45);
	for (const start of [0, 1.5, 2, 3, 4, 4.75, 5.5, 6, 7, 7.5]) {
		const low = start % 2 === 0;
		for (let i = Math.round(start * beat * HZ); i < s.length; i++) {
			const t = i / HZ - start * beat;
			const tone = Math.sin(2 * Math.PI * ((low ? 74 : 142) * t + 2 * (1 - Math.exp(-48 * t))));
			s[i] += (low ? 1 : .38) * tone * Math.exp(-t * 15) + .55 * n[i] * Math.exp(-t * 37);
		}
	}
	return s;
}

function air(cave) {
	const s = buf(cave ? 6 : 5), n = lowpass(noise(s.length), cave ? 190 : 520);
	for (let i = 0; i < s.length; i++) {
		const t = i / HZ;
		s[i] = n[i] * (0.5 + 0.27 * Math.sin(t * 2.4));
		for (const onset of (cave ? [1.3, 1.54, 4.72] : [.87, 1.01, 3.93])) {
			const u = t - onset;
			if (u <= 0 || u >= .55) continue;
			const pitch = cave ? 630 + 72 * onset + 19 * u : 2030 + 1120 * u;
			s[i] += .08 * Math.sin(2 * Math.PI * pitch * u) * Math.exp(-u * (cave ? 10 : 23));
		}
		s[i] *= Math.min(1, t * 6, (s.length - i - 1) * 6 / HZ);
	}
	return s;
}
for (const [name, samples] of [['rush', drum(96)], ['depth', drum(80)], ['breeze', air(false)], ['drops', air(true)]]) {
	fs.writeFileSync(path.join(out, name + '.wav'), wav(samples));
}
