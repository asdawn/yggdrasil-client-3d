"""Rebuild the ten GLBs, the offline viewer, and review renders from this archive."""
import base64
import hashlib
import json
from pathlib import Path
import struct
import argparse

from geometry import ART, OUT
import people

MODELS = (people.aqua, people.linger, people.gandalf, people.robin, people.lastiara,
          people.stella, people.eris, people.camoes, people.plato, people.nightingale)


def records():
    chars=json.loads((ART/'manifest.json').read_text('utf-8-sig'))['characters']
    assert len(chars)==len(MODELS)
    for char,make in zip(chars,MODELS):
        ref=char['draft']
        assert hashlib.sha256((ART/ref['image']).read_bytes()).hexdigest().upper()==ref['sha256'].upper()
        yield char,make


def export():
    for char,make in records():
        model=make()
        assert model.key==char['id']
        model.write()


def review():
    from render import render
    keys=[c['id'] for c,_ in records()]
    women=[38,32,16,35,39,34]
    render([38],[0,41,90,180],OUT/'aqua.png',780,4,aa=2,full_span=2.02)
    render([38],[0,-46,90],OUT/'aqua-portrait.png',542,3,aa=2,focus=(1.487,.647))
    render(women,[0],OUT/'women.png',706,3,aa=2)
    render(women,[0],OUT/'busts.png',522,3,aa=2,focus=(1.293,.993))
    render(women,[0],OUT/'faces.png',455,3,aa=2,focus=(1.535,.534))
    render([39],[0,47,90,160],OUT/'eris.png',685,4,aa=2)
    render(keys,[9],OUT/'lineup.png',580,5,aa=2)
    render(keys,[-90],OUT/'profiles.png',580,5,aa=2)
    render([34],[0,43,90,-90,181],OUT/'nightingale.png',704,5,aa=2)
    render([34],[0,55,90,-90],OUT/'portrait.png',562,4,aa=2,focus=(1.531,.416))
    render([34],[0,43,90,-90,181],OUT/'clay.png',704,5,aa=2,clay=True)
    render([36,37],[0,36,90,180],OUT/'details.png',728,4,aa=2)
    render([36,37],[0],OUT/'robin-camoes.png',760,2,aa=2,focus=(1.424,1.15))
    render([36,37],[0,66,136],OUT/'robin-camoes-clay.png',574,3,aa=2,clay=True)


def viewer():
    data=[]
    pack=[]
    for c,_ in records():
        raw=(OUT/f"{c['id']}.glb").read_bytes()
        magic,version,size,n=struct.unpack_from('<4s3I',raw)
        assert magic==b'glTF' and version==2 and size==len(raw)
        gl=json.loads(raw[20:20+n])
        prims=[p for mesh in gl['meshes'] for p in mesh['primitives']]
        bounds=[gl['accessors'][p['attributes']['POSITION']] for p in prims]
        height=max(b['max'][1] for b in bounds)
        assert 1.5<height<2.1 and abs(min(b['min'][1] for b in bounds))<.012,(c['id'],height)
        assert all('COLOR_0' in p['attributes'] and 'TEXCOORD_0' not in p['attributes'] for p in prims)
        assert 'images' not in gl
        count=sum(gl['accessors'][p['indices']]['count']//3 for p in prims)
        row={k:c[k] for k in ('id','name','track','main','sub')}
        face=next(m for m in gl['meshes'] if m['name']=='Face')
        head=gl['accessors'][face['primitives'][0]['attributes']['POSITION']]
        row['faceCenter']=round((head['min'][1]+head['max'][1])/2,4)
        row.update(parts=len(gl['meshes']),triangles=count,height=round(height,4),
                   file=str(c['id'])+'.glb',sha256=hashlib.sha256(raw).hexdigest())
        data.append(row)
        pack.append(base64.b64encode(raw).decode())
    (OUT/'models.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n','utf-8')
    html=Path(__file__).with_name('viewer.html').read_text('utf-8')
    portraits=[base64.b64encode((ART/'approved-2d'/f"{c['id']}.png").read_bytes()).decode() for c in data]
    html=html.replace('/*ROSTER*/',json.dumps(data,ensure_ascii=False)).replace('/*GLBS*/',json.dumps(pack))
    html=html.replace('/*PORTRAITS*/',json.dumps(portraits))
    html=html.replace('/*POSTER*/',json.dumps(base64.b64encode((OUT/'lineup.png').read_bytes()).decode()))
    (OUT/'index.html').write_text(html,'utf-8')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stages',nargs='*',metavar='models|renders|viewer')
    stages={'models':export,'renders':review,'viewer':viewer}
    for stage in parser.parse_args().stages or stages:
        stages[stage]()
