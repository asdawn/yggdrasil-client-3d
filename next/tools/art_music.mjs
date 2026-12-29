// Original 16-bar scores. Run with Node + ffmpeg (libvorbis), no samples.
import {mkdtempSync,writeFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const rate = 48000;
const chords = {
  D: [50,57,62,66,69], A: [45,52,59,61,64], G: [43,50,57,59,62],
  b: [47,54,59,62,66], e: [40,47,55,59,62], d: [38,45,53,57,62],
  C: [48,55,60,64,67], F: [41,48,55,57,60], B: [46,53,58,62,65],
  a: [45,52,57,60,64], E: [39,46,51,55,62],
};
// Each phrase is two bars. Triples are onset in beats, MIDI pitch, length.
const scores = {
  royalia: [88, 'DGbADGebGADbGeAD', [
    [0,69,1.4, 1.5,66,.45, 2,64,1, 3,62,2, 5.5,59,.5, 6,62,1.6],
    [.5,66,1, 1.5,69,.5, 2,71,1.6, 4,69,1, 5,64,2],
    [0,74,2, 2.5,73,.5, 3,69,1, 4,71,1.5, 6,67,1],
    [1,64,1, 2,67,.9, 3,69,1, 4,66,2.7],
    [0,62,1.5, 1.5,67,.5, 2,71,2, 4.5,73,.5, 5,76,1.8],
    [0,74,1, 1,69,1.5, 3,66,1, 4,62,2, 6.5,66,.5],
    [0,67,1.3, 1.5,69,.5, 2,71,2, 5,67,1, 6,64,1],
    [0,61,1, 1,64,1, 2,69,1.5, 4,62,2.4],
  ]],
  grassland: [96, 'daCFGdCadFCGBCad', [
    [.5,69,.5, 1,74,1, 2,76,.5, 2.5,77,1, 4,76,1.4, 6,72,.6],
    [0,67,.8, 1,69,.5, 1.5,72,1, 3,67,.5, 4,65,2],
    [1,71,.5, 1.5,74,.5, 2,79,1.3, 4,77,1, 5,76,.5, 5.5,74,1.8],
    [0,72,1, 1,67,.5, 1.5,64,1.4, 4.5,69,2],
    [0,62,1, 1,65,.5, 1.5,69,.8, 3,72,.5, 4,77,1.5, 6,72,1],
    [.5,76,1, 1.5,74,.5, 2,72,1.5, 4,71,1, 5,67,1.4],
    [0,65,.5, .5,70,1, 2,74,1, 3,77,1, 4,76,1.5, 6,72,.5],
    [0,69,1, 1,64,1, 2,60,.5, 2.5,64,.5, 3,69,.5, 4,62,2.6],
  ]],
  cave: [80, 'ddECdBFaddECBdEd', [
    [1,57,1.6, 3,53,.8, 4,50,2], [2,55,1.7, 5,52,1],
    [.5,50,1, 2,57,1, 3.5,60,1, 5,58,2], [1,53,2, 4,52,1.6],
    [0,62,2, 2.5,60,.7, 4,57,2.6], [1,58,1.3, 3,55,1, 5,52,1.7],
    [.5,53,1, 2,58,1.5, 4,57,2], [0,51,1.5, 2,55,1, 4,50,2.5],
  ]],
};

for (const [name, [bpm, harmony, phrases]] of Object.entries(scores)) {
  const beat = 60 / bpm, frames = Math.round(64 * beat * rate);
  const mix = new Float32Array(frames * 2);
  const deep = name === 'cave', field = name === 'grassland';
  let seed = 106;
  function note(voice, at, pitch, duration, gain, pan) {
    const start = Math.round(at * beat * rate);
    const freq = 440 * 2 ** ((pitch - 69) / 12);
    const len = duration * beat;
    let air = 0;
    for (let i = 0; i < len * rate; i++) {
      const t = i / rate, p = Math.PI * 2 * freq * t;
      const end = Math.min(1, (len - t) / .08);
      const s = Math.sin;
      let v;
      if (voice === 'lyre') {
        v = (s(p) + .35*s(2.002*p)*Math.exp(-4*t) + .26*s(3.007*p)*Math.exp(-7*t)
          + .13*s(5.02*p)*Math.exp(-15*t)) * Math.exp(-3.6*t) * Math.min(1,t/.003);
      } else if (voice === 'drum') {
        v = (s(p + 8*(1-Math.exp(-50*t))) + .3*s(p*1.64)) * Math.exp(-15*t);
      } else if (voice === 'reed') {
        seed = (Math.imul(1664525,seed)+1013904223) >>> 0;
        air = .84*air + .16*(seed/2147483648-1);
        const q = p + .15*s(31*t)*Math.min(t*3,1) + .34*Math.exp(-35*t);
        v = (s(q)+.18*s(2*q)+.09*s(3*q)+.14*air)*Math.min(t/.09,1)
          * Math.min(1,(len-t)/.19) * (.86+.08*s(12*t));
      } else {
        v = (s(p)+.43*s(1.004*p)+.22*s(2*p)+.14*s(3*p))*s(Math.PI*t/len);
      }
      // Wrap each tail into the beginning, including stereo early reflections.
      const a = 2*((start+i)%frames);
      v *= gain*end;
      mix[a] += v*(1-pan);
      mix[a+1] += v*(1+pan);
      mix[(a+11712)%mix.length] += v*.19;
      mix[(a+17920)%mix.length+1] += v*.16;
      mix[(a+33504)%mix.length] += v*.09;
      mix[(a+38208)%mix.length+1] += v*.08;
    }
  }
  [...harmony].forEach((key, bar) => {
    const c = chords[key], t = bar*4;
    note('strings', t, c[0], 4.8, .26, -.08);
    note('strings', t+.15, c[1], 4.3, .12, .19);
    const pattern = deep ? [0,-1,-1,2,-1,1,-1,-1] : field ?
      [0,1,3,2,-1,4,1,2] : [0,1,2,-1,4,3,2,-1];
    pattern.forEach((n,j) => {
      if (n<0 || (bar%4===3 && j>4)) return;
      note('lyre',t+j*.5+(j%2)*.036,c[n],2,(j===0?.56:.32),j%2?.32:-.35);
    });
    if (!deep || bar%4===0) note('drum',t,45,.6,.39,0);
    if (!deep) note('drum',t+2.5,53,.45,.22,.13);
    if (field) note('drum',t+1.5,59,.35,.14,-.12);
  });
  phrases.forEach((line,k) => {
    for (let j=0;j<line.length;j+=3) {
      const [at,pitch,duration] = line.slice(j,j+3);
      const pluck = deep ? k%2===0 : !field && k%3===1;
      note(pluck?'lyre':'reed',8*k+at,pitch,pluck?2:duration,pluck?.57:.31,.09);
    }
  });
  const out = fileURLToPath(new URL('../art/audio/'+name+'.ogg',import.meta.url));
  const tmp = mkdtempSync(tmpdir()+'/reliquia-');
  writeFileSync(tmp+'/mix.raw', Buffer.from(mix.buffer));
  const result = spawnSync('ffmpeg',['-loglevel','error','-y','-f','f32le','-ar',String(rate),
    '-ac','2','-i',tmp+'/mix.raw','-af','volume=0.32','-c:a','libvorbis','-q:a','5',out],
    {stdio:'inherit'});
  rmSync(tmp,{recursive:true});
  if (result.status !== 0) throw Error('ffmpeg failed');
  console.log(name,frames);
}
