"""Orthographic raster proofs from the actual GLB geometry and vertex colours."""
import json,struct,sys
import numpy as np
from PIL import Image
from numba import njit
from geometry import OUT,rot,Y

def read(key):
    data=(OUT/f'{key}.glb').read_bytes()
    n=struct.unpack_from('<I',data,12)[0]
    gl=json.loads(data[20:20+n])
    assert 'textures' not in gl and 'images' not in gl
    def buf(i):
        a=gl['accessors'][i]
        view=gl['bufferViews'][a['bufferView']]
        idx=a['componentType']==5123
        d=np.frombuffer(data,'<u2' if idx else '<f4',count=a['count']*(1 if idx else 3),
                        offset=view['byteOffset']+28+n)
        return d.reshape(-1,3)
    for mesh in gl['meshes']:
        for part in mesh['primitives']:
            p,normal,c=[buf(part['attributes'][s]) for s in ('POSITION','NORMAL','COLOR_0')]
            t=buf(part['indices'])
            assert t.max()<len(p) and np.allclose(np.linalg.norm(normal,axis=1),1,atol=2e-4)
            yield mesh['name'],p,normal,c,t,gl['materials'][part['material']]['name']

@njit(cache=True)
def draw(frame,depth,xy,n,c,tris,spec,glow):
    h,w=depth.shape
    for i,j,k in tris:
        x,y,z=xy[i];ax,ay=xy[j,0]-x,xy[j,1]-y;bx,by=xy[k,0]-x,xy[k,1]-y
        det=ax*by-bx*ay
        if abs(det)<1.e-9:continue
        for yy in range(max(0,int(y+min(0.,ay,by))),min(h,int(y+max(0.,ay,by))+1)):
            for xx in range(max(0,int(x+min(0.,ax,bx))),min(w,int(x+max(0.,ax,bx))+1)):
                b=((xx-x)*by-(yy-y)*bx)/det;d=(ax*(yy-y)-ay*(xx-x))/det;a=1-b-d
                if min(a,b,d)<-1.e-6:continue
                zz=a*z+b*xy[j,2]+d*xy[k,2]
                if zz<depth[yy,xx]:continue
                depth[yy,xx]=zz
                nx=a*n[i,0]+b*n[j,0]+d*n[k,0]
                ny=a*n[i,1]+b*n[j,1]+d*n[k,1]
                nz=a*n[i,2]+b*n[j,2]+d*n[k,2]
                if nz<0:nx,ny,nz=-nx,-ny,-nz
                key=max(0.,ny*.61+nx*(-.53)+nz*.59)
                fill=max(0.,nx*.9+ny*.4-nz*.2)
                edge=max(0.,.85*nx+.40*ny-.35*nz)**3+.33*max(0.,-nx-.36*nz)**4
                specular=max(0.,-.296*nx+.342*ny+.89*nz)**39*spec
                f=.36+.76*key+.30*fill+glow
                for q in range(3):
                    albedo=a*c[i,q]+b*c[j,q]+d*c[k,q]
                    frame[yy,xx,q]=min(255.,255*(max(0.,albedo*f+specular+.37*edge))**.4545)

@njit(cache=True)
def shade(frame,depth,px):
    h,w=depth.shape
    for y in range(h):
        for x in range(w):
            z=depth[y,x]
            if z<-1:continue
            acc=0.
            for i in range(12):
                ang=i*.5235987756
                val=0.
                for r in (.004,.012,.024,.045,.084):
                    xx=x+round(np.cos(ang)*px*r)
                    yy=y+round(np.sin(ang)*px*r)
                    if 0<=xx<w and 0<=yy<h:
                        dz=depth[yy,xx]-z
                        if dz>0:
                            val=max(val,min(1.,dz/r)*max(0.,1.-dz*3.6))
                acc+=val
            for k in range(3):frame[y,x,k]*=1.-acc*.038

def render(keys,angles,path,h=640,cols=0,aa=1,clay=False,focus=None,full_span=2.19):
    cols=cols or len(angles);width=int(h*(.82 if focus else .614))
    proof=np.empty((h*((len(keys)*len(angles)+cols-1)//cols),width*cols,3),np.uint8)
    H,W=h*aa,width*aa
    yy,xx=np.ogrid[:H,:W]
    light=np.exp(-((yy/H-.42)**2+(xx/W-.45)**2)*3.75)
    base=np.array([24,35,45])+light[:,:,None]*48
    if not focus:base-=np.exp(-((yy/H-.94)**2*4300+(xx/W-.5)**2*23))[:,:,None]*29
    index=0
    for key in keys:
        parts=list(read(key))
        for yaw in angles:
            R=rot(Y,yaw)
            tile=np.array(base,dtype='uint8');depth=np.full((H,W),-100.)
            center,span=focus or (.97*full_span/2.19,full_span)
            px=H/span
            for name,p,n,c,t,mat in parts:
                xy=(p-[0,center,0])@R.T*[px,-px,1.]+[W*.5,H*.5,0.]
                if xy[:,1].min()>H or xy[:,1].max()<0:continue
                spec={'metal':.52,'edge':.52,'hair':.071,'silk':.08,'eye':.12,'jewel':.5}.get(mat,.016)
                draw(tile,depth,xy,n@R.T,np.full_like(c,[.78,.73,.67]) if clay else c,t,
                     .06 if clay else spec,0. if clay or mat!='glow' else .89)
            shade(tile,depth,px)
            a,b=divmod(index,cols)
            if aa>1:tile=tile.reshape(h,aa,width,aa,3).mean((1,3)).round().astype('uint8')
            proof[a*h:(a+1)*h,b*width:(b+1)*width]=tile
            index+=1
    Image.fromarray(proof).save(path)

if __name__=='__main__':
    render(sys.argv[1:],[0,46,90,172],'.cache/legends-check.png',490,aa=2)
