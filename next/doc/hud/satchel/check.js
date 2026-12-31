// Run with node check.js. No network, browser, save or server required.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const g=require('./grid.js');
const read=f=>fs.readFileSync(path.join(__dirname,f),'utf8');
const html=read('index.html'), code=html.split('<script>')[1].split('</script>')[0];
new Function(code);
const rows=new Function('g',code.slice(code.indexOf('const start='),code.indexOf('let items='))+'return start;')(g);
function valid(items){
  const slots=new Set(),ids=new Set();
  for(const r of items){
    assert(!ids.has(r.id));ids.add(r.id);
    if(r.worn){assert(!slots.has(r.worn)&&g.accepts(r,r.worn));slots.add(r.worn)}
    else assert(g.fits(items,r,r.at));
  }
  assert.equal(ids.size,rows.length);
}
valid(rows);valid(g.tidy(rows));
let worn=g.move(rows,6,{worn:1});
valid(worn);
assert.equal(worn[0].at,0);assert.equal(worn[5].worn,1);
assert.equal(g.move(rows,6,{worn:4}),null);
assert.equal(g.move(rows,6,{at:7}),null);
assert.equal(g.move(rows,6,{at:16}),null);
assert.equal(g.move(rows,6,{at:1}),null);
assert.equal(g.move(rows,8,{at:26}),null);
valid(g.move(rows,12,{worn:9}));
const crowded=Array.from({length:20},(_,n)=>({id:n,w:1,h:1,slot:0,at:n*2}));
crowded.push({id:100,w:2,h:3,slot:4,worn:4,at:-1});
const snapshot=JSON.stringify(crowded);
assert.equal(g.move(crowded,100,{}),null);
assert.equal(JSON.stringify(crowded),snapshot);
const exact=[[2,4],[2,3],[2,3],[2,2],[2,2],[1,3],[1,3],...Array(6).fill([1,1])]
  .map(([w,h],id)=>({w,h,id}));
assert.deepEqual(g.tidy(exact).sort((a,b)=>a.id-b.id).map(r=>r.at),
  [0,2,4,26,28,6,7,30,31,32,33,38,39]);
assert.equal(g.tidy([...exact,{id:13,w:1,h:1}]),null);
const input=read('../../../src/client/settings/items.toml').split('[[item]]').slice(1);
const counts={},sizes=[];
for(const tpl of input){
  const get=k=>Number(tpl.match(new RegExp('^'+k+' = (\\d+)','m'))?.[1]||0);
  const id=get('id'),kind=get('kind'),slot=get('slot');
  assert(id&&kind);
  const [w,h]=g.size(id,slot,kind);
  sizes.push([id,w,h]);
  assert(w>0&&h>0&&w<=8&&h<=5);
  const key=w+'x'+h;counts[key]=(counts[key]||0)+1;
}
for(let id=2100101;id<=2100136;id++)assert.deepEqual(g.size(id,0,4),id>=2100131?[1,3]:[1,1]);
for(let id=2100101;id<=2100136;id++)sizes.push([id,...g.size(id,0,4)]);
const hash=require('node:crypto').createHash('sha256');
for(const size of sizes.sort((a,b)=>a[0]-b[0]))hash.update(size.join(',')+'\n');
assert.equal(hash.digest('hex'),'88d61437952d934bc766285f607eee9330b34439e2fad470b813acac02db9bde');
console.log('PASS layouts, bounds, overlap, swap, rings, sorting, fragmented refusal, templates',input.length,counts,'+36 elven rows');
