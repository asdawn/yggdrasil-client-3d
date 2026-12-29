// tools/godot/mkaudio.mjs — P6 C1-4：程序化合成 BGM + 音效（写进 godot/audio/）
// 用法：node tools/godot/mkaudio.mjs [--out=<dir>] [--dry]
//
// 为什么是"合成"而不是"找素材"：
//   上线首包的音频底线是"玩家拖动音量滑条时听得出差别、出手命中有反馈"，
//   而不是"配乐拿奖"。合成有三个别的路线给不了的性质：
//     ① 可复现——同一个脚本永远出同一个字节流（LCG 种子固定，不吃 Math.random），
//        改一版配乐 = 改一张谱表 + 重跑，而不是重新找一个许可不明的 mp3；
//     ② 许可干净——没有"从哪个站下的 BGM"这种上线前必须回答却答不上来的问题；
//     ③ 循环点精确——像素游戏 30s 内的无缝循环，靠剪辑很难做到不"咔"一声，
//        按整拍栅格排版则是结构上保证的。
//   代价是音色只有 8bit 机味道，这正是早期 MU 那一档像素游戏的合理审美。
//
// 实现要点：
//   · 全部波形用**限带加法合成**（谐波累加到奈奎斯特为止），不是裸 Math.sin(方波)——
//     裸方波的高次谐波会折返成刺耳的"滋滋"，在 22050 这种低采样率上尤其明显。
//   · BGM 时长严格 = 8 小节 × 4 拍 × 整样本数，所有包络都在小节栅格内归零，
//     因此 loop_end = 总样本数时接缝处不会出现能量突变。
//   · 输出 16bit 单声道 PCM WAV，Godot 直接当 AudioStreamWAV 载入；
//     循环模式在客户端 _play_bgm 里设（避免把 loop 参数写进 .import 后再被导入器覆盖）。
import { mkdirSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { repoRoot } from "../reporoot.mjs";

const root = repoRoot(fileURLToPath(import.meta.url));
const argv = process.argv.slice(2);
const dry = argv.includes("--dry");
const outArg = argv.find((a) => a.startsWith("--out="));
const outRoot = outArg ? path.resolve(outArg.slice(6)) : path.join(root, "src", "godot", "audio");

const SR = 22050;
const BPM = 104;
const BEAT = Math.round((SR * 60) / BPM); // 12765 样本/拍（取整：栅格对齐优先于精确 104.0 BPM）
const BAR = BEAT * 4;
const BARS = 8;
const TOTAL = BAR * BARS;

// ---------- 确定性随机（噪声/装饰用；固定种子 = 可复现产物） ----------
let _seed = 0x9e3779b9;
function rnd() {
  _seed ^= (_seed << 13) >>> 0;
  _seed ^= _seed >>> 17;
  _seed ^= (_seed << 5) >>> 0;
  return ((_seed >>> 0) / 0xffffffff) * 2 - 1;
}

// ---------- 限带振荡器：k 次谐波超过奈奎斯特就丢，杜绝混叠折返 ----------
function osc(type, freq, phase, t) {
  let s = 0;
  const kmax = Math.min(64, Math.floor(SR / 2 / Math.max(freq, 1)));
  for (let k = 1; k <= kmax; k++) {
    const kh = k * freq;
    const a = 2 * Math.PI * kh * t + phase * k;
    if (type === "pulse") {
      const amp = (2 / (k * Math.PI)) * Math.sin(k * Math.PI * 0.3); // 占空比 30%
      s += amp * Math.cos(a);
    } else if (type === "square") {
      if (k % 2 === 0) continue;
      s += (2 / (k * Math.PI)) * Math.sin(a);
    } else if (type === "tri") {
      if (k % 2 === 0) continue;
      s += ((k % 4 === 1 ? 1 : -1) / (k * k)) * Math.sin(a);
    } else if (type === "saw") {
      s += ((k % 2 === 1 ? 1 : -1) / k) * (2 / Math.PI) * Math.sin(a);
    } else if (type === "sine") {
      if (k > 1) break;
      s += Math.sin(a);
    }
  }
  return s;
}

// ---------- ADSR（秒），返回 [起音, 衰减, 延音电平, 释音] ----------
function env(t, dur, a, d, sus, r) {
  if (t < a) return a <= 0 ? 1 : t / a;
  if (t < a + d) return 1 - (1 - sus) * ((t - a) / d);
  if (t < dur - r) return sus;
  const k = (t - (dur - r)) / r;
  return sus * (1 - Math.min(k, 1));
}

// 把"一个音"叠进缓冲区。start/len 单位=样本；glide 为目标频率的滑音系数（0=不滑）
function addNote(buf, type, freq, start, len, gain, opts = {}) {
  const { a = 0.008, d = 0.05, sus = 0.7, r = 0.08, vib = 0, vibHz = 5.5, detune = 0, phase = 0 } = opts;
  const s0 = Math.max(0, Math.round(start));
  const s1 = Math.min(buf.length, Math.round(start + len));
  for (let i = s0; i < s1; i++) {
    const t = (i - start) / SR;
    const dur = len / SR;
    const f = freq * (1 + detune) * (vib ? 1 + vib * Math.sin(2 * Math.PI * vibHz * t) : 1);
    buf[i] += gain * env(t, dur, a, d, sus, r) * osc(type, f, phase, t);
  }
}

// 噪声叠入：lp 为简易单极点低通（0=不滤，越大越暗），用于鼓与打击质感
function addNoise(buf, start, len, gain, opts = {}) {
  const { lp = 0, curve = 2, sweep = 0 } = opts;
  const s0 = Math.max(0, Math.round(start));
  const s1 = Math.min(buf.length, Math.round(start + len));
  let st = 0;
  for (let i = s0; i < s1; i++) {
    // 夹到 [0,1]：len 带小数时 Math.round 会让末样本越过 len，(1-t) 变负，
    // 再进非整数次幂就是 NaN——NaN 会一路污染整段波形，必须在源头拦住。
    const t = Math.min(1, Math.max(0, (i - start) / Math.max(1, len - 1)));
    st = st + (rnd() - st) * (1 - Math.pow(lp, 1 + sweep * t));
    buf[i] += gain * st * Math.pow(1 - t, curve);
  }
}

// ---------- 音名 → 频率（A4=440） ----------
// SEMI 是"相对主音 A"的半音差，所以 octave 那一项必须是 (oct − 4)：
// 写成 (oct + 4) 时 A4 会算成 112,640Hz，谐波数直接归零，**整条旋律静默消失**，
// 而文件照样生成、时长照样对——这类"看起来成功的空壳"只能靠下游的静音断言拦住。
const SEMI = { C: -9, D: -7, E: -5, F: -4, G: -2, A: 0, B: 2 };
function ntf(name) {
  const m = /^([A-G])([#b]?)(-?\d)$/.exec(name);
  if (!m) throw new Error("看不懂音名 " + name);
  const n = SEMI[m[1]] + (m[2] === "#" ? 1 : m[2] === "b" ? -1 : 0) + (Number(m[3]) - 4) * 12;
  const f = 440 * Math.pow(2, n / 12);
  if (f > SR / 2.2) throw new Error(`音名 ${name} = ${f.toFixed(0)}Hz，超过 ${SR}Hz 采样率的可用上限`);
  return f;
}
// ---------- BGM 谱表（8 小节；单位=拍，[音名, 起始拍, 时值拍]） ----------
// Am 自然小调为主，走 "遗迹/朝圣" 的沉降线：Am–F–G–Am / Am–Dm–E–Am。
const CHORDS = [
  ["A2", "C3", "E3"], // bar1 Am
  ["F2", "A2", "C3"], // bar2 F
  ["G2", "B2", "D3"], // bar3 G
  ["A2", "C3", "E3"], // bar4 Am
  ["D3", "F3", "A3"], // bar5 Dm
  ["F2", "A2", "C3"], // bar6 F
  ["E2", "G#2", "B2"], // bar7 E（属→回主）
  ["A2", "C3", "E3"], // bar8 Am
];
const MELODY = [
  // bar 1
  ["A4", 0, 1], ["C5", 1, 0.5], ["B4", 1.5, 0.5], ["A4", 2, 1.5], ["E4", 3.5, 0.5],
  // bar 2
  ["F4", 4, 1], ["A4", 5, 1.5], ["G4", 6.5, 0.5], ["F4", 7, 1],
  // bar 3
  ["G4", 8, 1], ["B4", 9, 1], ["A4", 10, 1.5], ["G4", 11.5, 0.5],
  // bar 4
  ["E4", 12, 1], ["A4", 13, 2], ["B4", 15, 1],
  // bar 5
  ["D5", 16, 1], ["C5", 17, 0.5], ["A4", 17.5, 0.5], ["F4", 18, 1], ["A4", 19, 1],
  // bar 6
  ["C5", 20, 1.5], ["B4", 21.5, 0.5], ["A4", 22, 1], ["G4", 23, 1],
  // bar 7
  ["F4", 24, 1], ["G4", 25, 1], ["B4", 26, 1.5], ["E5", 27.5, 0.5],
  // bar 8（收尾回到主音，尾音跨到循环点前落干净）
  ["A4", 28, 2.5], ["E4", 30.5, 1],
];
const ARP = [0, 1, 2]; // 琶音用和弦内的哪几个音，按 16 分走

function renderBgm() {
  const buf = new Float32Array(TOTAL + SR); // 尾空间给最后释音，裁到 TOTAL 即无缝
  for (let b = 0; b < BARS; b++) {
    const base = b * BAR;
    const ch = CHORDS[b];
    // 铺底：慢起慢落的柔和长音（低增益，给"空间"而不是给旋律）
    for (let c = 0; c < ch.length; c++) {
      addNote(buf, "pulse", ntf(ch[c]) * 2, base, BAR, 0.055,
        { a: 0.45, d: 0.3, sus: 0.75, r: 0.55, detune: c * 0.0016, phase: c });
    }
    // 低音：每拍一下，首拍重、其余轻，给节奏骨架
    for (let p = 0; p < 4; p++) {
      addNote(buf, "tri", ntf(ch[0]), base + p * BEAT, BEAT * 0.92,
        p === 0 ? 0.26 : 0.17, { a: 0.006, d: 0.09, sus: 0.5, r: 0.12 });
    }
    // 琶音（铃铛质感）：只在偶数小节进，避免 8 小节太密
    if (b % 2 === 1) {
      for (let s16 = 0; s16 < 16; s16++) {
        const n = ARP[s16 % 3];
        addNote(buf, "sine", ntf(ch[n]) * 4, base + (s16 * BEAT) / 4, BEAT * 0.2, 0.045,
          { a: 0.002, d: 0.16, sus: 0.0, r: 0.02 });
      }
    }
    // 轻打击：每小节第 1、3 拍一下低鼓，反拍一点帽子噪声（像素游戏的心跳，不抢旋律）
    addNote(buf, "sine", 72, base, 0.16, 0.3, { a: 0.002, d: 0.11, sus: 0.0, r: 0.02 });
    addNoise(buf, base + 2 * BEAT, SR * 0.14, 0.06, { lp: 0.55, curve: 3 });
    addNoise(buf, base + 3.5 * BEAT, SR * 0.05, 0.035, { lp: 0.12, curve: 2 });
  }
  // 旋律与副旋（主奏带轻微揉弦；低八度回声让线更厚）
  for (const [nm, beat, dur] of MELODY) {
    const f = ntf(nm);
    const st = beat * BEAT, ln = dur * BEAT;
    addNote(buf, "pulse", f, st, ln * 0.98, 0.2, { a: 0.012, d: 0.08, sus: 0.72, r: 0.13, vib: 0.006, vibHz: 5.2 });
    addNote(buf, "square", f / 2, st, ln * 0.9, 0.05, { a: 0.02, d: 0.1, sus: 0.5, r: 0.16, phase: 0.4 });
  }
  return buf.slice(0, TOTAL);
}

// ---------- 音效 ----------
// 统一按**秒**排版：addNote/addNoise 底层吃样本，这里包一层 N/NZ。
// 不包这层的话，"BGM 传样本、SFX 传秒"会在人耳看不出的地方静默失效——
// 第一版就是这样：hit 的音长写成 0.11（以为是秒），实际只发了 0.11 个样本，
// 导出的文件听着"是个打击音"，内容却全是噪声壳，低频闷响根本没进去。
function sfx(name, dur, build) {
  const buf = new Float32Array(Math.round(dur * SR));
  build(buf);
  return { name, buf };
}
const N = (buf, type, f, t0, len, gain, opts) => addNote(buf, type, f, t0 * SR, len * SR, gain, opts);
const NZ = (buf, t0, len, gain, opts) => addNoise(buf, t0 * SR, len * SR, gain, opts);

function renderSfx() {
  const out = [];
  out.push(sfx("swing", 0.2, (b) => {
    // 出手：噪声由亮扫到暗＝"呼"的一下（sweep 越大越往下沉）+ 一点体腔低鸣
    NZ(b, 0, 0.17, 0.5, { lp: 0.2, curve: 1.6, sweep: 2.2 });
    N(b, "sine", 300, 0, 0.08, 0.12, { a: 0.002, d: 0.05, sus: 0, r: 0.03 });
  }));
  out.push(sfx("hit", 0.14, (b) => {
    // 命中：88Hz 闷响 + 一撮高频颗粒，短，能连打不腻
    N(b, "sine", 88, 0, 0.11, 0.55, { a: 0.001, d: 0.05, sus: 0.15, r: 0.05 });
    N(b, "square", 176, 0, 0.04, 0.14, { a: 0.001, d: 0.02, sus: 0, r: 0.02 });
    NZ(b, 0, 0.045, 0.3, { lp: 0.35, curve: 3 });
  }));
  out.push(sfx("hurt", 0.26, (b) => {
    // 受击：比 hit 低一档、两个近音拍频出"发闷的失真感"
    N(b, "square", 132, 0, 0.2, 0.24, { a: 0.004, d: 0.08, sus: 0.4, r: 0.1 });
    N(b, "square", 139, 0, 0.2, 0.2, { a: 0.004, d: 0.08, sus: 0.4, r: 0.1, phase: 0.8 });
    NZ(b, 0, 0.1, 0.22, { lp: 0.5, curve: 2.4 });
  }));
  out.push(sfx("crit", 0.34, (b) => {
    // 暴击：金属泛音 + 上挑，必须一听就知道"这一下不一样"
    N(b, "pulse", 660, 0, 0.06, 0.24, { a: 0.001, d: 0.03, sus: 0.4, r: 0.04 });
    N(b, "sine", 1320, 0.02, 0.12, 0.16, { a: 0.001, d: 0.06, sus: 0.2, r: 0.06 });
    N(b, "sine", 880, 0.05, 0.22, 0.14, { a: 0.002, d: 0.1, sus: 0.25, r: 0.1 });
    NZ(b, 0, 0.17, 0.28, { lp: 0.08, curve: 2.6 });
  }));
  out.push(sfx("loot", 0.2, (b) => {
    // 拾取：两声上跳，够脆够短
    N(b, "square", ntf("E5"), 0, 0.07, 0.26, { a: 0.001, d: 0.02, sus: 0.5, r: 0.03 });
    N(b, "square", ntf("A5"), 0.07, 0.1, 0.26, { a: 0.001, d: 0.03, sus: 0.5, r: 0.05 });
  }));
  out.push(sfx("levelup", 1.0, (b) => {
    // 升级：四音上行琶音 + 收尾长亮音（新手 30 秒内就会听到，值得做得好听一点）
    const seq = ["A4", "C5", "E5", "A5"];
    seq.forEach((nm, i) => {
      N(b, "pulse", ntf(nm), i * 0.11, 0.16, 0.3, { a: 0.003, d: 0.04, sus: 0.6, r: 0.09 });
    });
    N(b, "sine", ntf("A5"), 0.44, 0.5, 0.22, { a: 0.01, d: 0.12, sus: 0.4, r: 0.35, vib: 0.008, vibHz: 6 });
    N(b, "sine", ntf("E6"), 0.48, 0.42, 0.1, { a: 0.01, d: 0.12, sus: 0.3, r: 0.3 });
  }));
  out.push(sfx("ui", 0.06, (b) => {
    N(b, "sine", 1180, 0, 0.045, 0.22, { a: 0.001, d: 0.012, sus: 0.2, r: 0.02 });
    NZ(b, 0, 0.015, 0.1, { lp: 0.05, curve: 3 });
  }));
  out.push(sfx("error", 0.3, (b) => {
    // 被服务端拒绝：短促的二度下行，不刺耳但要"停一下"
    N(b, "square", ntf("G4"), 0, 0.1, 0.2, { a: 0.002, d: 0.03, sus: 0.5, r: 0.04 });
    N(b, "square", ntf("F4"), 0.12, 0.16, 0.2, { a: 0.002, d: 0.05, sus: 0.4, r: 0.08 });
  }));
  return out;
}

// ---------- WAV 封装（44 字节头 + PCM；与 tools/pngcrop.mjs 一样零依赖） ----------
function wav(buf) {
  const n = buf.length;
  const h = Buffer.alloc(44);
  h.write("RIFF", 0); h.writeUInt32LE(36 + n * 2, 4); h.write("WAVE", 8);
  h.write("fmt ", 12); h.writeUInt32LE(16, 16); h.writeUInt16LE(1, 20); h.writeUInt16LE(1, 22);
  h.writeUInt32LE(SR, 24); h.writeUInt32LE(SR * 2, 28); h.writeUInt16LE(2, 32); h.writeUInt16LE(16, 34);
  h.write("data", 36); h.writeUInt32LE(n * 2, 40);
  const d = Buffer.alloc(n * 2);
  let peak = 0;
  for (let i = 0; i < n; i++) {
    const v = Math.max(-1, Math.min(1, buf[i]));
    peak = Math.max(peak, Math.abs(v));
    d.writeInt16LE(Math.round(v * 32767), i * 2);
  }
  return { data: Buffer.concat([h, d]), samples: n, peak };
}

// 归一化到目标峰值：BGM 留 -6dBFS 左右（循环铺底不该盖过音效），音效统一到 -3dBFS 附近
function normalize(buf, target, tag) {
  let peak = 0;
  for (const v of buf) {
    if (!Number.isFinite(v)) throw new Error((tag || "?") + " 波形出现 NaN/Inf——单位算错了（样本 vs 秒）");
    peak = Math.max(peak, Math.abs(v));
  }
  if (peak < 1e-6) throw new Error((tag || "?") + " 整段静音——音符没写进缓冲区，检查音长单位");
  const g = target / peak;
  for (let i = 0; i < buf.length; i++) buf[i] *= g;
  return buf;
}

const files = [];
const bgm = normalize(renderBgm(), 0.5, "bgm");
files.push(["bgm/reliquia_theme.wav", bgm, TOTAL]);
for (const s of renderSfx()) files.push(["sfx/" + s.name + ".wav", normalize(s.buf, 0.72, s.name), s.buf.length]);

// 频段能量占比：单极点低通近似（只为回答"低频闷响到底进没进去"这类肉眼听不出的问题，
// 不是精确 FFT）。单位算错过一次后，这类"文件生成了、内容是空壳"的失败必须能在日志里看见。
function lowRatio(buf, cutHz) {
  const a = Math.exp(-2 * Math.PI * cutHz / SR);
  let lp = 0, el = 0, ea = 0;
  for (const v of buf) {
    lp = v * (1 - a) + lp * a;
    el += lp * lp;
    ea += v * v;
  }
  return ea < 1e-12 ? 0 : el / ea;
}
// 循环接缝的"咔"来自**样本值突变**，不是能量差：结尾安静、开头落底鼓是正常编曲，
// 但首尾样本之间跳出一个大台阶就是可听的爆音。所以量的是"跨接处的相邻样本差 /
// 曲内最大相邻样本差"，>1 就说明接缝比曲子最凶的地方还陡。
function wrapJump(buf) {
  const jump = Math.abs(buf[0] - buf[buf.length - 1]);
  let mx = 0;
  for (let i = 0; i + 1 < buf.length; i++) mx = Math.max(mx, Math.abs(buf[i + 1] - buf[i]));
  return [jump, mx];
}

const rows = [];
for (const [rel, buf, n] of files) {
  const w = wav(buf);
  const lr = lowRatio(buf, rel.includes("bgm") ? 300 : 220);
  let extra = "";
  if (rel.includes("bgm")) {
    const [j, mx] = wrapJump(buf);
    extra = `  wrap=${j.toFixed(4)} 最大步=${mx.toFixed(4)} 比值=${(j / Math.max(mx, 1e-9)).toFixed(2)}`;
  }
  rows.push(`${rel}  ${(n / SR).toFixed(2)}s  ${(w.data.length / 1024).toFixed(0)}KB  peak=${w.peak.toFixed(2)}  low=${(lr * 100).toFixed(0)}%${extra}`);
  if (!dry) {
    const p = path.join(outRoot, rel);
    mkdirSync(path.dirname(p), { recursive: true });
    writeFileSync(p, w.data);
  }
}
console.log(rows.join("\n"));
console.log(`${dry ? "[dry] 未写盘" : "写入 " + outRoot}｜BGM ${BARS} 小节 @${BPM}BPM，循环长度 ${TOTAL} 样本 = ${(TOTAL / SR).toFixed(2)}s`);
