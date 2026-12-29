"""Bake local ambient occlusion into the static models' linear vertex colours."""
import numpy as np
from numba import njit


@njit(cache=True)
def visibility(xyz,triangles,weights,size):
    depth=np.full((size,size),-1.e6)
    for i,j,k in triangles:
        x,y,z=xyz[i]
        ax,ay,az=xyz[j]-xyz[i]
        bx,by,bz=xyz[k]-xyz[i]
        det=ax*by-bx*ay
        if abs(det)<1.e-9:continue
        for row in range(max(0,int(y+min(0.,ay,by))),min(size,int(y+max(0.,ay,by))+1)):
            for col in range(max(0,int(x+min(0.,ax,bx))),min(size,int(x+max(0.,ax,bx))+1)):
                u=((col-x)*by-(row-y)*bx)/det
                v=(ax*(row-y)-ay*(col-x))/det
                if min(u,v,1-u-v)<0:continue
                depth[row,col]=max(depth[row,col],z+u*az+v*bz)
    for i in range(len(xyz)):
        x,y,z=xyz[i]
        if weights[i]<=0:continue
        gap=depth[round(y),round(x)]-z
        # Suppress self-intersection on grazing surfaces and ignore distant blockers.
        if gap<1.45/max(.25,weights[i]):
            weights[i]=0
        else:
            weights[i]*=max(0.,1-gap/(size*.187))**1.36


def bake(model,samples=56,size=1024):
    parts=[(mat,group,i) for mats in model.groups.values() for mat,group in mats.items()
           for i in range(len(group))]
    data=[group[i] for _,group,i in parts]
    offsets=np.cumsum([0]+[len(row[0]) for row in data])
    faces=np.concatenate([row[6]+base for row,base in zip(data,offsets)])
    pos=np.concatenate([row[0] for row in data])
    normal=np.concatenate([row[1] for row in data])
    pos-=.5*(pos.min(0)+pos.max(0))
    pos*=(.5*size-2)/np.linalg.norm(pos,axis=1).max()
    total=np.zeros(len(pos))
    # Deterministic Fibonacci sphere sampling. No viewing angle is privileged.
    for i in range(samples):
        y=(2*i+1)/samples-1
        r=np.sqrt(1-y*y)
        a=i*np.pi*(3-np.sqrt(5))
        direction=np.array([r*np.cos(a),y,r*np.sin(a)])
        right=np.array([np.sin(a),0.,-np.cos(a)])
        frame=np.array([right,np.cross(direction,right),direction])
        projected=pos@frame.T+size*.5
        weights=np.maximum(normal@direction,0.)
        visibility(projected,faces,weights,size)
        total+=weights
    shade=np.clip(4*total/samples,0,1)
    for j,(mat,group,i) in enumerate(parts):
        strength={'light':0.,'eye':.19,'jewel':.38,'skin':.62,'edge':.56}.get(mat,.81)
        amount=shade[offsets[j]:offsets[j+1],None]
        row=group[i]
        group[i]=(*row[:2],row[2]*(1-strength*amount),*row[3:])
    return model
