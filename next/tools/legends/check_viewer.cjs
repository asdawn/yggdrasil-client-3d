// Static bundle and GLB decoder tests. No browser or network calls.
const fs=require('node:fs')
const path=require('node:path')
const {createHash}=require('node:crypto')
const {Script}=require('node:vm')
const assert=require('node:assert/strict')
const dir=path.resolve(__dirname,'../../models/legends')
const html=fs.readFileSync(path.join(dir,'index.html'),'utf8')
const js=html.split('<script>')[1].split('</script>')[0]
new Script(js)
function field(name){
  return JSON.parse(js.split('const '+name+'=')[1].split('\n')[0])
}
const roster=field('people'),sources=field('sources')
assert.deepEqual(roster,JSON.parse(fs.readFileSync(path.join(dir,'models.json'))))
assert.equal(roster.length,10)
assert.equal(sources.length,10)
assert.ok(Buffer.from(field('poster'),'base64').equals(fs.readFileSync(path.join(dir,'lineup.png'))))
const read=new Script('('+js.slice(js.indexOf('function readModel('),js.indexOf('function gpu('))+')').runInNewContext({TextDecoder})
for(const [i,person] of roster.entries()){
  const data=Buffer.from(sources[i],'base64')
  assert.ok(data.equals(fs.readFileSync(path.join(dir,person.file))))
  assert.equal(createHash('sha256').update(data).digest('hex'),person.sha256)
  const gltf=JSON.parse(data.subarray(20,20+data.readUInt32LE(12)).toString())
  assert.equal(gltf.meshes.length,person.parts)
  assert.ok(!gltf.images&&!gltf.textures)
  const {parts}=read(Uint8Array.from(data))
  let count=0
  for(const p of parts){
    assert.equal(p.pos.length,p.norm.length)
    assert.equal(p.pos.length,p.color.length)
    assert.ok(p.idx.every(k=>k*3<p.pos.length))
    assert.ok(p.color.every(v=>v>=0&&v<=1))
    count+=p.idx.length/3
  }
  assert.equal(count,person.triangles)
  if(person.id===38){
    assert.ok(count<=13000,'Aqua should remain within the low-poly budget')
    assert.equal(gltf.asset.extras.visualReference.author,'julian (@julianmigueldescolado2008)')
  }
  if(person.id===36){
    // Measure the tips along the actual string axis, even when held at an angle.
    const geometry=(name,mat)=>{
      const mesh=gltf.meshes.find(m=>m.name===name)
      const part=mesh.primitives.find(p=>gltf.materials[p.material].name===mat)
      return gltf.accessors[part.attributes.POSITION]
    }
    const mid=b=>b.max.map((x,j)=>(x+b.min[j])/2)
    const grip=mid(geometry('Longbow','metal'))
    const string=geometry('Bowstring','silk')
    const view=gltf.bufferViews[string.bufferView]
    const xyz=new Float32Array(data.buffer,data.byteOffset+28+data.readUInt32LE(12)+view.byteOffset,string.count*3)
    // Average each end ring, including the cap, to find the two nocks.
    const tips=[[0,0,0],[0,0,0]],sizes=[0,0]
    for(let i=0;i<xyz.length;i+=3){
      const end=Number(xyz[i+1]>grip[1])
      sizes[end]++
      for(let j=0;j<3;j++)tips[end][j]+=xyz[i+j]
    }
    const axis=tips[1].map((x,j)=>x/sizes[1]-tips[0][j]/sizes[0])
    const length=Math.hypot(...axis)
    assert.ok(length>1.46&&length<1.54)
    const offset=mid(string).map((x,j)=>x-grip[j])
    const along=offset.reduce((sum,x,j)=>sum+x*axis[j],0)/length
    assert.ok(Math.abs(along)<.004,'Bow grip is off-centre')
    assert.ok(Math.hypot(...offset)>.17,'Bow has lost its curvature')
    const glove=geometry('Hand_2','leather')
    assert.ok(grip.every((x,j)=>x>glove.min[j]&&x<glove.max[j]))
  }
  assert.ok(person.faceCenter>person.height*.73&&person.faceCenter<person.height*.96)
  console.log(person.file,parts.length,'primitives,',count,'triangles checked')
}

// Test the actual camera code against both layouts without invoking a browser.
for(const [w,h,innerWidth] of [[960,870,1225],[360,675,360]]){
  let projection,center
  const controls=new Map()
  const $=id=>{
    if(!controls.has(id))controls.set(id,{children:[],style:{},setAttribute(k,v){this[k]=v}})
    return controls.get(id)
  }
  for(const id of ['full','bust','head'])assert.ok(html.includes('id="'+id+'"'))
  const camera=js.slice(js.indexOf('function redraw()'),js.indexOf('async function select()'))
  const run=new Script(`(()=>{
    let yaw=0,pitch=0,scale=1,px=0,py=0,framing='full',scene={},selected=0
    ${camera}
    return (i,view)=>{selected=i;if(view)setView(view);else redraw()}
  })()`).runInNewContext({people:roster,$,devicePixelRatio:1,innerWidth,
      canvas:{clientWidth:w,clientHeight:h},engine:{draw(s,r,p,c){projection=p;center=c}}})
  for(const view of ['full','bust','head']){
    for(const [i,person] of roster.entries()){
      run(i,i===0?view:null)
      const screenY=y=>(y-center)*projection[1]+projection[3]
      assert.ok($(view)['aria-pressed'])
      assert.ok(Math.abs(screenY(person.faceCenter))<.97)
      if([36,38].includes(person.id)&&view==='head')assert.ok(screenY(person.height)<1,'head framing cuts off the feather or hair loop')
      if(view==='bust')assert.ok(Math.abs(screenY(1.04))<.94)
      if(view==='full')assert.ok(screenY(0)>-1&&screenY(person.height)<1)
    }
  }
  console.log(w+'x'+h,'full, bust, head and character switching checked')
}
