"""Bind the three archived studies to the Windows humanoid, in their own rest poses.
Run with Python + numpy. Source meshes, bind-space colours and material slots stay
in models/legends. Everything in models/field can be regenerated offline.
"""
from collections import defaultdict
from pathlib import Path
import hashlib
import json
import struct

import numpy as np

root = Path(__file__).resolve().parents[1]
models = root / 'models'
# Stature, shoulder offset, shoulder height, hip scale and posed elbow/wrist
# landmarks in the original sculpt's cm coordinates (tools/legends/{people,aqua}).
LANDMARKS = {
    35: ('glacier', 163, 14.41, 132.76, .915, (-26,108,7), (-25.68,130.6,18.1), (22.85,105.31,-2.31), (26.23,80.41,5.68)),
    38: ('tide', 165, 14.68, 132.86, .939, (-26.44,107,5), (-39,93,22.37), (18.72,104.6,-3.35), (28.78,82.62,7.98)),
    39: ('grace', 164, 14.33, 132.68, .924, (-23.36,106.6,4.32), (-15.19,128,14.7), (23.89,105.51,-.68), (29.23,81.16,6.27)),
}
FOCI = {35: ('Lunar_disc', 'R', (-.19,1.065,.245)),38: ('Wand','L',(.44,.63,.11)),39: ('Coin','R',(-.111,1.347,.154))}
HEAD = {'Face','Ears','Eyes','Lips','Hairline','Hat','Blue_loop','Fringe','Indigo_veil'}
SKIRT = {'Pleats','Coat_tails','Royal_skirt','Violet_lining','Silver_gown','Flounce','Violet_silk','Gold_chain'}
TYPES = {'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
DT = {5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}


def unpack(path):
    raw=path.read_bytes()
    n=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+n])
    data=raw[n+28:]
    def access(idx):
        a=doc['accessors'][idx]
        v=doc['bufferViews'][a['bufferView']]
        off=v.get('byteOffset',0)+a.get('byteOffset',0)
        dtype=np.dtype(DT[a['componentType']])
        size=TYPES[a['type']]
        return np.ndarray((a['count'],size),dtype,buffer=data,offset=off,
                          strides=(v.get('byteStride',size*dtype.itemsize),dtype.itemsize))
    return doc,access


def smooth(t):
    u=np.clip(t,0,1)
    return u*u*(3-2*u)


def unit(v):
    return v/np.linalg.norm(v)


def rig(idx):
    name,height,x,y,pelvis,*arms=LANDMARKS[idx]
    scale=height/16960
    joints={}
    world={}
    nodes=[]
    def bone(key,parent,position,metric=False):
        p=np.array(position,dtype=float)*(1 if metric else scale)
        world[key]=p
        joints[key]=len(nodes)
        if parent:
            nodes[joints[parent]].setdefault('children',[]).append(len(nodes))
            p=p-world[parent]
        nodes.append(dict(name=key,translation=p.tolist()))
    bone('Root',None,(0,0,0))
    bone('Hips','Root',(0,91,0))
    bone('Spine','Hips',(0,104,0))
    bone('Chest','Spine',(0,119,0))
    bone('Neck','Chest',(0,136,0))
    bone('Head','Neck',(0,145,0))
    bone('Hair','Head',(0,159,-7))
    bone('Ends','Hair',(0,130,-13))
    bone('Overskirt','Hips',(0,97,-10))
    for sign,side in [(-1,'R'),(1,'L')]:
        shoulder=np.array([x*sign,y,-1.23])
        e,w=map(np.array,arms[:2] if sign<0 else arms[2:])
        # Recover the same two-bone elbow solution as anatomy.pose.
        length=np.linalg.norm(w-shoulder)
        upper=np.linalg.norm(e-[16.5*sign,134.26,-1.23])
        lower=np.linalg.norm(w-e)
        axis=unit(w-shoulder)
        u=(length**2+upper**2-lower**2)/(2*length)
        normal=e-shoulder
        e=shoulder+u*axis+unit(normal-axis*(normal@axis))*np.sqrt(max(0.,upper**2-u**2))
        gap=6.39 if idx==38 else 8.973
        bone('Arm_'+side,'Chest',shoulder)
        bone('Elbow_'+side,'Arm_'+side,e)
        bone('Hand_'+side,'Elbow_'+side,w)
        bone('Thigh_'+side,'Hips',(sign*7.7*pelvis,88,-.95))
        bone('Knee_'+side,'Thigh_'+side,(sign*(gap*.63+3.3),48,2.25-sign*1.7))
        bone('Foot_'+side,'Knee_'+side,(sign*gap,7.1,-sign*3.2))
        bone('Toe_'+side,'Foot_'+side,(sign*gap,2,14-sign*3.2))
        bone('Apron_'+side,'Hips',(sign*8,96,9))
    prop,side,tip=FOCI[idx]
    bone('SpellFocus','Hand_'+side,tip,True)
    return name,world,joints,nodes


def skin(part,p,bones,ids,idx):
    x,y,z=p.T
    side='R' if part.endswith('_0') else 'L'
    group=part[:-2] if part.endswith(('_0','_2')) else part
    data={}
    def weight(key,value=1.):
        data[key]=np.broadcast_to(value,(len(p),))
    if part in HEAD:
        weight('Head')
    elif part=='Tresses':
        long=smooth((1.40-y)/.43)
        short=smooth((1.57-y)/.34)
        weight('Head',1-short)
        weight('Hair',short*(1-long))
        weight('Ends',short*long)
    elif part in SKIRT:
        # Weight front folds toward either knee. Keep the waistband planted
        # and let the rear folds trail the legs instead of bisecting the seam.
        hem=smooth((.949-y)/(.57 if idx==39 else .22))
        left=smooth((x+.116)/.232)
        front=smooth((z+.152)/.254)
        weight('Hips',1-hem)
        weight('Apron_L',left*front*hem)
        weight('Apron_R',(1-left)*front*hem)
        weight('Overskirt',(1-front)*hem)
    elif group in ('Leg','Boot','Knee_boot'):
        knee=smooth((bones['Knee_'+side][1]+.061-y)/.122)
        ankle=smooth((.155-y)/.079)
        weight('Thigh_'+side,1-knee)
        weight('Knee_'+side,knee-ankle)
        weight('Foot_'+side,ankle)
    elif group in ('Upper_arm','Shoulder','Sleeve','Folded_sleeve','Tailored_sleeve','Puffed_sleeve','Hand'):
        a,b,c=[bones[key+'_'+side] for key in ('Arm','Elbow','Hand')]
        if group=='Hand':
            weight('Hand_'+side)
        else:
            # The two folded right sleeves already bend past ninety degrees.
            # Project to both segments, avoiding a vertical cutoff at the elbow.
            def along(u,v):
                t=np.clip((p-u)@(v-u)/np.dot(v-u,v-u),0,1)
                return t,np.linalg.norm(p-u-t[:,None]*(v-u),axis=1)
            proximal,d0=along(a,b)
            distal,d1=along(b,c)
            elbow=smooth(.5+(d0-d1)*6.2) if group!='Upper_arm' else 0.
            wrist=smooth((distal-.84)/.18)*elbow
            shoulder=.36*(1-smooth(proximal/.26))*(1-elbow)
            weight('Chest',shoulder)
            weight('Arm_'+side,1-shoulder-elbow)
            weight('Elbow_'+side,elbow-wrist)
            weight('Hand_'+side,wrist)
    elif part==FOCI[idx][0]:
        weight('Hand_'+FOCI[idx][1])
    elif part=='OffHand':
        weight('Hand_R' if idx==38 else 'Hand_L')
    elif part=='Neck':
        head=smooth((y-1.32)/.145)
        weight('Chest',1-head)
        weight('Neck',.65*head)
        weight('Head',.35*head)
    else:
        top=smooth((y-1.016)/.15)
        bottom=1-smooth((y-.907)/.101)
        weight('Hips',bottom)
        weight('Spine',1-top-bottom)
        weight('Chest',top)
    joint=np.zeros((len(p),4),np.uint16)
    weights=np.zeros((len(p),4),np.float32)
    for j,(key,col) in enumerate(data.items()):
        joint[:,j]=ids[key]
        weights[:,j]=np.clip(col,0,1)
    assert np.allclose(weights.sum(1),1.,atol=1.e-6)
    return joint,weights


def tailor(idx):
    path=models/'legends'/f'{idx}.glb'
    source,get=unpack(path)
    name,world,ids,nodes=rig(idx)
    joint_count=len(nodes)
    materials=source['materials']
    mats={v['name']:i for i,v in enumerate(materials)}
    surfaces=defaultdict(lambda:defaultdict(list))
    for node in source['nodes']:
        if 'mesh' not in node:
            continue
        part=node['name']
        dest='Body'
        if part==FOCI[idx][0]:
            dest='MainHand'
        elif part in {'Mantle','Cravat','Ribbon_and_badge','Green_bow','Sailor_collar','Ruby_pendant','Dress_lace'}:
            dest='StockTorso'
        for pr in source['meshes'][node['mesh']]['primitives']:
            attr=pr['attributes']
            p,n,color=(get(attr[k]) for k in ('POSITION','NORMAL','COLOR_0'))
            joint,weight=skin(part,p,world,ids,idx)
            surfaces[dest][pr['material']].append((p,n,color,joint,weight,get(pr['indices']).flatten()))
    # Keep the actual offhand slot usable. The shared book is invisible until
    # equipped. Position the book at the free hand, away from the prop.
    book,lookup=unpack(models/'field/moon.glb')
    off=next(m for m in book['meshes'] if m['name']=='OffHand')
    center=world['Hand_R' if idx==38 else 'Hand_L']+np.array([-.03,.018,.10] if idx==38 else [.084,-.018,.162])
    for pr in off['primitives']:
        key=book['materials'][pr['material']]['name']
        mat=mats[{'folio':'leather','gold':'metal','gem':'jewel'}[key]]
        use,tri=np.unique(lookup(pr['indices']).flatten(),return_inverse=True)
        attr=pr['attributes']
        p,n,col=(lookup(attr[k])[use] for k in ('POSITION','NORMAL','COLOR_0'))
        p=(p-[.318,.834,.15])*.81+center
        joint,weight=skin('OffHand',p,world,ids,idx)
        surfaces['OffHand'][mat].append((p,n,col,joint,weight,tri))
    asset=source['asset']
    asset['generator']='Reliquia | Legends field bind 1'
    asset.setdefault('extras',{}).update(legend=idx,sculpt=hashlib.sha256(path.read_bytes()).hexdigest())
    scene=[0]
    mesh_list=[]
    views=[]
    access=[]
    blob=bytearray()

    def put(values,kind,component=5126,position=False):
        arr=np.ascontiguousarray(values,dtype=DT[component]).reshape(-1,TYPES[kind])
        assert np.isfinite(arr).all()
        desc=dict(bufferView=len(views),componentType=component,count=len(arr),type=kind)
        if position:
            desc.update(min=arr.min(axis=0).tolist(),max=arr.max(axis=0).tolist())
        views.append(dict(buffer=0,byteOffset=len(blob),byteLength=arr.nbytes))
        blob.extend(arr.tobytes())
        blob.extend(bytes(-len(blob)%4))
        access.append(desc)
        return len(access)-1

    bind=np.repeat(np.eye(4)[None],joint_count,axis=0)
    bind[:,3,:3]=-np.array(list(world.values()))
    inv=put(bind,'MAT4')
    count=0
    for group,by_material in surfaces.items():
        primitives=[]
        for mat,chunks in by_material.items():
            p,n,col,joints,weights=[np.concatenate(ch) for ch in list(zip(*chunks))[:5]]
            offsets=np.cumsum([0]+[len(row[0]) for row in chunks[:-1]])
            indices=np.concatenate([off+row[-1] for off,row in zip(offsets,chunks)])
            assert 0<=indices.min()<=indices.max()<len(p)
            count+=len(indices)//3
            length=np.linalg.norm(n,axis=1,keepdims=True)
            n=n/np.maximum(length,1.e-8)
            n[length[:,0]<1.e-8]=[0,1,0]
            attr=dict(POSITION=put(p,'VEC3',position=True),NORMAL=put(n,'VEC3'),
                      COLOR_0=put(np.clip(col,0,1),'VEC3'),JOINTS_0=put(joints,'VEC4',5123),
                      WEIGHTS_0=put(weights,'VEC4'),TEXCOORD_1=put(p[:,:2],'VEC2'))
            primitives.append(dict(attributes=attr,indices=put(indices,'SCALAR',5123 if len(p)<65536 else 5125),material=mat))
        scene.append(len(nodes))
        nodes.append(dict(name=group,mesh=len(mesh_list),skin=0))
        mesh_list.append(dict(name=group,primitives=primitives))
    doc=dict(asset=asset,scene=0,scenes=[dict(nodes=scene)],nodes=nodes,materials=materials,meshes=mesh_list,
             skins=[dict(joints=list(range(joint_count)),skeleton=0,inverseBindMatrices=inv)],
             buffers=[dict(byteLength=len(blob))],bufferViews=views,accessors=access)
    header=json.dumps(doc,separators=(',',':')).encode()
    header+=b' '*(-len(header)%4)
    out=models/'field'/(name+'.glb')
    out.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(header)+len(blob),len(header),b'JSON')+
                    header+struct.pack('<I4s',len(blob),b'BIN\0')+blob)
    print(idx,name,joint_count,'bones',count,'triangles',out.stat().st_size,'bytes')


if __name__=='__main__':
    for idx in LANDMARKS:
        tailor(idx)
