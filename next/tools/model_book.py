"""Build sheets from the actual GLBs. One render per unique file, many catalogue entries."""
import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import tomllib

ROOT = Path(__file__).resolve().parents[1]
CORE = ROOT.parents[1] / "yggdrasil/next"
PROJECT = ROOT/'client/3d'
BOOK = ROOT/'doc/models'
PLATES = BOOK/'plates'
ART = ROOT/'doc/art'
MAP = PROJECT/'assets'
POSES = ['render','views']


def data(file):
    with file.open(encoding='utf-8-sig', newline='') as f:
        return list(csv.DictReader(f))


def load(file):
    return json.loads(file.read_text(encoding='utf-8'))


def sources():
    # File keys are shared by the reference view, runtime spawn aliases and all templates.
    result = {p.stem:p for name in ['field','items'] for p in sorted((ROOT/'models'/name).glob('*.glb'))}
    for name in ['archer_fantasy','archer_comic','archer_gothic','lastiara','lastiara_festival']:
        result[name] = ROOT/'art/3d'/(name+'_field.glb')
    return result


def describe(path):
    with path.open('rb') as f:
        magic, version, size, n, kind=struct.unpack('<4sIII4s', f.read(20))
        assert (magic,version,size,kind)==(b'glTF',2,path.stat().st_size,b'JSON')
        doc=json.loads(f.read(n))
    nodes=doc['nodes']
    assert not any(x.get('uri') for x in doc['buffers'])
    joints=[nodes[i]['name'] for s in doc.get('skins',[]) for i in s['joints']]
    parts=[o.get('name','') for o in nodes if 'mesh' in o]
    materials=[x.get('name','') for x in doc.get('materials',[])]
    triangles=sum(doc['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3
                  for mesh in doc['meshes'] for p in mesh['primitives'])
    return dict(file=path.relative_to(ROOT).as_posix(),joints=joints,parts=parts,materials=materials,triangles=triangles)


def catalogue(files):
    rows=[]
    def add(group,name,key,description='',note='',**extra):
        if key not in files:
            raise ValueError(f'{name} has no GLB for {key}')
        rows.append(dict(group=group,name=name,key=key,description=description,note=note,**extra))

    specs={row['身份']:row for row in data(ART/'characters.csv')}
    def character(identity,group,key,title='',preview=False):
        row=specs.pop(identity)
        add(group,title or identity,key,row['造型与衣装'],row['动作与挂点'],identity=identity,**({'family':'设计预览'} if preview else {}))

    for key, title in [("paladin","男圣骑士"),("swordswoman","女剑士"),("moon","女神官"),("wizard","男法师"),("assassin","男刺客")]:
        add("人物",title,key,"常规创角与野外作战造型")
    cast=load(MAP/'actors.json')
    roles={'战士':'warrior','精灵弓手':'archer','法师':'mage','拉丝媞雅拉':'lastiara',
           '伊娥':'io','提蒙':'guard','克莱娅':'miller','狄翁':'keeper','达芙妮':'healer',
           '墨隆':'smith','妮刻':'mason','阿戈':'driver'}
    originals={'战士':'战士 · 男','精灵弓手':'精灵弓手 · 林弓','法师':'法师 · 女'}
    for name,key in roles.items():
        file=(PROJECT/load(MAP/'catalog.json')[key]['glb'].removeprefix('res://')).resolve() if key=='lastiara' else (PROJECT/cast[key].removeprefix('res://')).resolve()
        alias='archer_fantasy' if key=='archer' else key
        assert files[alias]==file
        group='人物' if key in ('warrior','archer','mage','lastiara') else 'NPC'
        identity=originals.get(name) or next(s for s in specs if s.split(' · ')[0]==name)
        character(identity,group,alias,name)
    for name,key in [('精灵弓手 · 哥特','archer_gothic'),('精灵弓手 · 动漫','archer_comic'),('拉丝媞雅拉 · 礼装','lastiara_festival')]:
        add('人物',name,key,'试穿造型，共用职业动作与挂点。')
    for name,key in [('精灵城与魔法城 · 药商','apothecary'),('精灵城与魔法城 · 铁匠','armorer')]:
        add('NPC',name,key,'城镇职业造型')
    for name,key in [('战士 · 女','vanguard'),('精灵弓手 · 风弓','windbow'),('法师 · 男','astrologer'),
                     ('神官','priest'),('刺客','nightblade'),('术士','warlock')]:
        character(name,'人物',key,preview=True)
    for name,key in [('哨所导师','ranger'),('神殿导师','oracle')]:
        character(name,'NPC',key,preview=True)
    character('伤员 · 倾覆的哨车','NPC','scout')
    bestiary=load(MAP/'bestiary.json')
    monsters=data(ART/'monsters.csv')
    # Event bosses and escorts do not occur in the permanent spawn table.
    with (CORE/'settings/dataspec_next/maps/mazes.toml').open('rb') as f:
        mazes=tomllib.load(f)['maze']
    events={'层主·'+maze['boss']:maze['theme']+' · '+maze['name'] for maze in mazes}
    events.update({'迷宫之主':'共享迷宫终层','押送官':'三城囚车营救'})
    assert set(bestiary)=={row['名称'] for row in monsters} | events.keys()
    for name,location in events.items():
        add('怪物',name,bestiary[name],location,family='事件')
    for mob in monsters:
        add('怪物',mob['名称'],bestiary[mob['名称']],mob['轮廓与材质'],mob['攻击前兆与发力'],family=mob['结构'])
    meta={r['美术键']:r for r in data(CORE/'doc/world/item_art.csv')}
    for obj in data(ART/'item_art.csv'):
        key=obj['美术键']
        info=meta[key]
        cat=info['类别']
        treasure=cat in ('纹片','任务证物','重配物') or any(t in obj['名称'] for t in ('辉石','谐音','徽章','纹章','奖章','护符','金·','传·','羽翼','衡光羽','残片'))
        add('宝物' if treasure else '物品',obj['名称'],key,obj['材质与结构'],obj['小图识别点'],
            family=cat,lo=int(info['起始ID']),hi=int(info['结束ID']))
    character('仓库 · 城市共用','宝物','treasure','城镇宝箱 · 仓库')
    character('菲洛 · 委托看板','场景','board')
    character('旧水道 · 废墟石龛','场景','alcove')
    character('农田营地 · 担架交接','场景','stretcher')
    if specs: raise ValueError(f'Unmapped character studies: {list(specs)}')
    names={'cypress':'柏树','olive':'橄榄树','wagon':'粮车','table':'酒馆桌',
           'stall':'集市摊位','fountain':'泉池','firebowl':'火盆','fluted_column':'石柱','lion_pass':'狮门',
           'outcrop':'岩群','quartz':'水晶','smithy':'铁匠铺','whorl':'传送门','meadow':'草与野花'}
    for key,name in names.items():
        if key in files:
            add('场景',name,key)
    missing=files.keys()-{r['key'] for r in rows}
    if missing: raise ValueError(f'Unindexed models {missing}')
    ranges={i:r['key'] for r in rows if 'lo' in r for i in range(r['lo'],r['hi']+1)}
    items=data(CORE/'doc/world/items.csv')
    assert sum(r['hi']-r['lo']+1 for r in rows if 'lo' in r)==len(items)==len(ranges)
    assert ranges=={int(row['物品ID']):row['美术键'] for row in items}
    return rows


def build():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot',type=Path)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--force',action='store_true')
    parser.add_argument('--rebuild',action='store_true',help='Rebuild all procedural field and item GLBs before rendering changes')
    args=parser.parse_args()
    if args.check and (args.rebuild or args.force):
        parser.error('--check is read only')
    if args.rebuild:
        subprocess.run([sys.executable,'-B',ROOT/'tools/art_catalog.py'],check=True)
        for name in ['cast','starters','studies','actors','bosses','beasts','wildlife','places','town','items']:
            subprocess.run([sys.executable,'-B',ROOT/'tools/field_models'/(name+'.py')],check=True)
    files=sources()
    rows=catalogue(files)
    cache=BOOK/'stamps.json'
    old=load(cache) if cache.exists() else {}
    # A change to the shader finishing pass or projection invalidates all dependent plates.
    # A checkout with CRLF line endings must not invalidate every rendered sheet.
    common=hashlib.sha256(b''.join((MAP/name).read_bytes().replace(b'\r\n',b'\n')
                                  for name in ['studio.gd','finish.gd'])).digest()
    # Only combed hair reads this shader. Do not invalidate scenery, items or
    # untextured town characters when the strand response changes.
    models={key:describe(path) for key,path in files.items()}
    hair=(MAP/'hair.gdshader').read_bytes().replace(b'\r\n',b'\n')
    stamps={}
    for key,path in files.items():
        layers=set(models[key]['materials'])
        dependency=hair if layers.intersection({'tresses','wisps','Filaments'}) else b''
        stamps[key]=hashlib.sha256(common+dependency+path.read_bytes()).hexdigest()
    def valid(k):
        for kind in POSES:
            p=PLATES/(k+'-'+kind+'.webp')
            if not p.is_file() or p.stat().st_size<1024: return False
            with p.open('rb') as f:
                header=f.read(30)
            expected=(768,768) if kind=='render' else (2016,768)
            if (header[:4]!=b'RIFF' or header[8:16]!=b'WEBPVP8 ' or
                int.from_bytes(header[4:8],'little')+8!=p.stat().st_size or
                struct.unpack_from('<HH',header,26)!=expected): return False
        return True
    queue=[dict(key=k,path=str(path),out=str(PLATES/k)) for k,path in files.items()
           if args.force or old.get(k)!=stamps[k] or not valid(k)]
    data_js='const book = '+json.dumps(dict(rows=rows,models=models),
                                ensure_ascii=False,separators=(',',':'))+';\n'
    print(len(rows),'entries,',len(stamps),'shared GLBs,',len(queue),'pending',flush=True)
    if args.check:
        if queue or old!=stamps or (BOOK/'data.js').read_text(encoding='utf8')!=data_js:
            raise SystemExit('Model book requires refresh')
        return
    PLATES.mkdir(parents=True,exist_ok=True)
    if queue:
        bundled=ROOT.parent/'builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe'
        engine=args.godot or os.getenv('GODOT_BIN') or (bundled if bundled.exists() else shutil.which('godot'))
        if not engine: raise SystemExit('Supply Godot 4.4.1 via --godot')
        with tempfile.TemporaryDirectory() as tmp:
            job=Path(tmp)/'models.json'
            job.write_text(json.dumps(queue,ensure_ascii=False),encoding='utf8')
            cmd=[str(engine),'--path',str(PROJECT),'--audio-driver','Dummy','--resolution','128x96','--max-fps','24']
            if os.name=='nt':
                cmd+=['--windowed','--position','-2400,0']
            cmd+=['--script','res://assets/studio.gd','--',str(job)]
            result=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,encoding='utf8',errors='replace',timeout=900)
            if result.returncode or 'ERROR:' in result.stdout or f'STUDIO PASS {len(queue)}' not in result.stdout:
                raise SystemExit(result.stdout[-3600:]+'\n'+'\n'.join(x for x in result.stdout.splitlines() if 'ERROR:' in x)[:400])
    assert all(valid(key) for key in files)
    cache.write_text(json.dumps(stamps,indent=1)+'\n',encoding='utf8',newline='\n')
    (BOOK/'data.js').write_text(data_js,encoding='utf8',newline='\n')
    print('MODEL BOOK PASS')


if __name__=='__main__':
    build()
