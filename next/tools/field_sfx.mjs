// Run from next/ with node tools/field_sfx.mjs. No recordings or speech model.
import fs from 'node:fs';
import path from 'node:path';

const rate = 48000, tau = Math.PI*2;
const out = process.argv[2] ?? 'art/audio';
let seed = 70823;
const random = () => (seed = Math.imul(1664525,seed)+1013904223>>>0)/2147483648-1;
const smooth = x => Math.min(1,Math.max(0,x));
function save(name, length, sample) {
  const data = Float64Array.from({length: Math.floor(rate*length)},(_,i)=>
    sample(i/rate)*smooth(i/90)*smooth((length*rate-i)/960));
  let peak = .001;
  for (const x of data) peak = Math.max(peak,Math.abs(x));
  const b = Buffer.alloc(44+data.length*2);
  b.write('RIFF'); b.writeUInt32LE(b.length-8,4); b.write('WAVEfmt ',8);
  b.writeUInt32LE(16,16); b.writeUInt16LE(1,20); b.writeUInt16LE(1,22);
  b.writeUInt32LE(rate,24); b.writeUInt32LE(rate*2,28); b.writeUInt16LE(2,32);
  b.writeUInt16LE(16,34); b.write('data',36); b.writeUInt32LE(b.length-44,40);
  data.forEach((v,i)=>b.writeInt16LE(Math.round(v*25000/peak),44+i*2));
  fs.writeFileSync(path.join(out,name+'.wav'),b);
}
function resonator(bw) {
  let a=0, b=0;
  const r=Math.exp(-Math.PI*bw/rate);
  return (x,f)=>{
    const y=2*r*Math.cos(tau*f/rate)*a-r*r*b+x*(1-r);
    b=a; a=y;
    return y;
  };
}
// Individual strikes excite independent materials. Offset ringing partials
// keep the small pile of coins distinct from a single drawn blade.
function item(name, notes, grain, frequency, sweep=0) {
  const filter=resonator(frequency*0.64);
  save('pick_'+name,.49,t=>{
    let y=0;
    for (const [at,f,decay,amp=1] of notes) {
      const u=t-at;
      if(u<0) continue;
      const phase=tau*f*u*(1+sweep*Math.exp(-u/.025));
      y+=(Math.sin(phase)+.27*Math.sin(phase*2.019)+.14*Math.sin(phase*3.41))
        *amp*Math.exp(-u/decay)*smooth(u/.002);
    }
    return y+grain*filter(random(),frequency)*Math.exp(-t/.052)*(1+.41*Math.sin(t*125));
  });
}
item('coin',[[0,2680,.039],[.039,1940,.047],[.073,3200,.051],[.109,2410,.083],[.13,3630,.049,.35]],.7,4700);
item('life',[[0,1530,.055],[.051,354,.05],[.096,566,.048],[.109,1090,.093,.43]],.42,1850,-.54);
item('mana',[[0,2020,.053],[.042,635,.071],[.088,953,.08],[.138,1270,.087,.43]],.28,2400,-.38);
item('book',[[0,145,.044],[.094,281,.03,.38]],1.8,2800);
item('sword',[[0,436,.03],[.041,1380,.126,.73],[.054,2340,.097,.58],[.072,3180,.058,.3]],2.1,5400);
item('bow',[[0,146,.08],[.031,295,.093],[.063,441,.103,.75],[.07,884,.044,.24]],.5,950,.12);
item('staff',[[0,215,.05],[.04,784,.09,.72],[.093,1175,.102,.69],[.133,1568,.11,.42]],.4,960);
item('armor',[[0,250,.039],[.044,362,.069],[.075,718,.052],[.113,1160,.039,.56]],1.5,2480);
item('boot',[[0,119,.054],[.084,167,.025],[.1,967,.025,.35]],.85,750);
item('rune',[[0,1340,.122],[.062,1680,.125],[.114,2010,.12]],.15,3200);
item('pouch',[[0,133,.05],[.039,215,.023],[.067,1440,.032,.32]],1.3,1680);
item('ring',[[0,2360,.095],[.021,3530,.094,.55],[.08,4730,.082,.27]],.32,3350);
const cut=resonator(1050);
save('slash',.23,t=>cut(random(),3200-2600*t/.23)*Math.sin(Math.PI*Math.pow(t/.23,.6))**3);

// Source-filter synthesis of short, non-verbal exertions: opening glottis,
// turbulent breath and changing vowel resonances. No sampled voices.
function cry(name,duration,hz,scale,air,rough) {
  const f1=resonator(112),f2=resonator(167),f3=resonator(223),f4=resonator(310);
  let phase=0, jitter=0, breath=0, edge=0;
  save('hurt_'+name,duration,t=>{
    const u=t/duration, open=smooth(t/.045)*smooth((1-u)/.78);
    jitter=jitter*.986+.014*random();
    const pitch=hz*(.78+.34*Math.exp(-((u-.19)**2)/.034)-.27*u+.026*Math.sin(t*111)+jitter*.17);
    phase=(phase+pitch/rate)%1;
    const g=phase<.52 ? .5-.5*Math.cos(Math.PI*phase/.52) : phase<.69 ? Math.cos((phase-.52)*Math.PI/.34) : 0;
    const source=g-edge;
    edge=g;
    breath=.74*breath+.26*random();
    const voiced=source*(1+rough*Math.sin(tau*hz*.41*t))*smooth((t-.008)/.024)*smooth((.78-u)/.28);
    const x=voiced+breath*(air*(.32+u)+.08*Math.exp(-t/.019))*.24;
    const throat=f1(x,(413+399*open)*scale);
    const vowel=f2(throat,(1190+193*open)*scale);
    const face=f3(vowel,(2400+350*open)*scale);
    return (vowel+1.45*face+.65*f4(face,3600*scale))*smooth(t/.016)*Math.exp(-2.2*u)*smooth((1-u)/.37);
  });
}
cry('hero',.39,336,1.16,.49,.05);
cry('warrior_m',.285,177,.93,.12,.58);
cry('mage_f',.305,369,1.19,.23,.12);
cry('archer_f',.253,305,1.08,.17,.23);
cry('beast',.24,108,.68,.33,.79);
