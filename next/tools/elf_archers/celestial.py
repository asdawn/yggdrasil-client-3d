"""High-tier lunar archer. Wing feathers, light trails, armour and bow are 3D meshes."""
from mesh import *

signs=(-1,1)
gold='c78b45'
brass='804320'
shine='ffe3a0'
ivory='f1f8ff'
steel='a0bcd9'
blue='425989'
night='142039'
ice='92eaff'
hair='ffeabe'
root='b77b38'

def in_space(s=1,p=V(0,0,0)):
    m.transform=np.diag([s,1,1]),p
def rim(line,w=.48,c=gold,light=True,steps=13):
    line=curve(line,steps)
    m.pipe(line,w,c,'metal',7,side=Z)
    if light:
        m.pipe(line+Z*w*.8,[.022,.24*w,.32*w,.022],shine,'edge',5,side=Z)
def crystal(p,w,h,c=ice,R=None):
    R=np.eye(3) if R is None else R
    m.gem(p,w*1.19,h*1.22,brass,'metal',R,sides=4)
    m.gem(p+R@Z*w*.17,w,h,shine,'edge',R,sides=4)
    m.gem(p+R@Z*w*.32,w*.82,h*.85,blue,'metal',R,sides=4)
    m.gem(p+R@Z*w*.51,w*.67,h*.71,c,'frost' if c==ice else 'jewel',R,sides=6)
def scroll(points,w=2.3,c=steel,outline=gold,shine_line=True,depth=.39,steps=15):
    path=curve(points,steps)
    t=np.linspace(0,1,steps)
    r=w*(.015+sin(np.pi*t)**.85)*(1.29-.62*t)
    tangent=unit(np.gradient(path,axis=0))
    u=unit(np.cross(Z,tangent))
    v=np.cross(tangent,u)
    m.pipe(path,r*depth,c,'metal',10,side=Z,depth=1/depth)
    if outline:
        for d in signs:
            m.pipe(path+d*r[:,None]*u*.967,[.03,.22,.172,.025],outline,'edge',6,side=Z)
    if shine_line:m.pipe(path+r[:,None]*depth*v,[.06,.24,.1,.014],shine,'edge',6,side=Z)
def hair_and_helm():
    m.group('Sun_Silk','Head')
    H,base=a.H,a.hh
    m.transform=H,base
    def scalp(p,b,y):
        p[:,:,1]+=np.clip(cos(b)*6-2,-6.6,4)*(1-(y-11)/14)
        return a.mixed(root,hair,(.62+.16*sin(23*b+.14*y)+.11*sin(b*11-y*.74))[:,:,None])
    m.loft([(11,9.14,10.68,-.84),(16,9.42,11,-1),(20,8.46,9.37,-.94),(23,5.47,6.23,-1),(24.57,.45,.7,-1)],
           hair,'hair',60,16,scalp)
    def lock(p,w,c,detail=1):
        p=curve(p,23)
        t=np.linspace(0,1,len(p))
        r=w*(.012+(.33+.71*sin((t+.01)*2.65)**.5)*(1-t**3))
        m.pipe(p,r*.68,c,'hair',10,side=Z,depth=1.47,ripple=.058)
        if not detail:return
        f=unit(np.gradient(p,axis=0))
        u=unit(np.cross(Z,f))
        v=np.cross(f,u)
        for x in [-.59,.11,.7]:
            m.pipe(p+r[:,None]*(x*u+np.sqrt(1-x*x)*.677*v),r*.042,ivory if x>0 else 'd6a054','hair',5)
    for s in signs:
        m.transform=H@np.diag([s,1,1]),base
        for j in range(9):
            x=j*1.04
            p=[[.08+x*.41,23.2,-2],[x,18,-10+.057*x*x],[x+.82,7,-11+.052*x*x],
               [x*1.29+1,-5,-11+.39*x],[x*1.61+2,-18,-13.6+.62*x],
               [x*1.58+s*5,-31,-14.62],[x*2.24+s*4,-43-3*cos(x),-11],[x*1.8+s*9,-53+6*sin(x),-14]]
            lock(p,2.16+.25*sin(x),a.mixed(hair,root,.41-.032*j),0)
        for j in range(6):
            x=j/5
            p=[[.1,24,1],[3.8+x*2.72,22,6.8-4*x],[7.36+x*1.91,17,7.24-4*x],
             [8.36+x*1.52,11.8,5.64-4*x],[9+x*2.48,3,6.24-4*x],
             [11+x*4.64,-5,7.34-3*x],[11+x*7.12,-14,11.53-4*x],
             [7.3+x*7.48,-22,15.28-x*5.13],[7.2+x*9.3+s*1.94,-30-x*5,17.2-x*6.1],
             [3.7+x*11.22+s*2,-34-8*x-3*sin(j*7),15.39-x*6]]
            if s<0 and j>1:
                for k in range(5,10):
                    p[k][0]+=sin(k-5)*2-1.19*(5-k)
                    p[k][2]-=(k-5)*2
            else:
                for k in range(5,10):
                    p[k][2]+=(2.55,6.2,6.44,4.44,2.46)[k-5]
                    p[k][0]+=1.91*sin(k*1.26+j*.25)
            lock(p,1.36-.14*x,a.mixed(hair,root,.06*j))
        for i in range(4):
            u=i*.8
            lock([[.42,23.81,2.36],[2.46+u,21.74,8.44],[5.2+u,17,9.49-u],[7.87+u,9,6.47-u],
                  [7.24+u,2.72,7.37],[9.2+u,-6.32,10.63],[6.44+u,-14-u,13.64],[4.2+u,-16.3-u,15.36]],.91-.136*i,hair)
        m.group('Solar_Circlet','Head')
        rim([[0,14.45,10.2],[5,15.54,10],[9,16.91,6.13],[9.46,14.6,1.34]],.51)
        scroll([[0,13.4,10.27],[4.4,15.58,10.68],[7.97,17.92,9.1],[8.4,21.2,6.22]],1.26,gold,shine)
        scroll([[0,16,10.51],[2.46,19,11.33],[.18,23.7,8.66]],1.16,brass,gold)
        for j in range(3):
            p=V(5.2+.7*j,15.84-j*.24,9.46-j*1.03)
            scroll([p,p+V(4.15,3.34,.29),p+V(8.64+1.34*j,12-j*3.42,-3.14)],1.32,ivory,steel,False)
        m.group('Sun_Silk','Head')
    m.transform=H,base
    m.group('Solar_Circlet','Head')
    crystal(V(0,17.23,11.48),1.86,3.86,'c02847')
    crystal(V(0,13.41,10.31),.79,1.29,'ffb355')
    in_space()

def cuirass():
    m.group('Torso',a.blend('Spine','Chest',116,132))
    rows=[(88,15,10.4,-.76),(96,15.64,11.5,-.66),(102,12.73,9.22,-.17),(110,10.84,8.14),(116,11.7,8.8),(122,13.17,9.24),
          (129,14.39,10.83,1),(134,15.31,10.68,.93),(139,16.65,8.71),(142,16.16,6.87),(145,7.54,5.58),(148,4.35,4.32),(154,4.1,4.03,1.11)]
    def shape(p,b,y):
        x=p[:,:,0]
        p[:,:,2]+=np.maximum(0,cos(b))**.54*(3.39*np.exp(-((abs(x)-6.08)/5.84)**2-((y-130.2)/5.46)**2)
              +.34*np.exp(-((abs(x)-3.56)/2.91)**2-((y-107)/8)**2)-.24*np.exp(-(x/.61)**2-((y-106)/5)**2))
        # The fitted blue underlayer follows the sculpted chest.
        seam=(y>119.2)&(y<134.66-.036*(abs(x)-9.9)**2)
        return np.where(seam[:,:,None],rgb(night),rgb(a.skin))
    m.loft(rows,a.skin,'skin',64,60,shape)
    m.ell([0,104,8.75],[.23,.48,.15],'ad6750','skin',8,6)
    m.group('Cuirass','Chest')
    a.band(146.3,5.3,5.16,1.12,gold,'metal',.46)
    crystal(V(0,144.77,6.34),1.69,2.38)
    # The front panels branch into sweeping, raised gold ridges.
    for s in signs:
        in_space(s)
        rim([[0,144,6.33],[5,144.7,6.6],[12,143,6.26],[16,140,4.24]],.27)
        m.ell([6.43,129.17,9.89],[8.44,6.63,6.42],steel,'metal',30,18,rot(Z,14))
        scroll([[-.46,124,12],[3.38,128.6,16.41],[10.77,133.74,14.41],[17.16,138.91,6.52]],2.24,ivory,gold)
        rim([[0,123.5,12.5],[1.35,127.5,16.56],[7,132.3,16.1],[13.52,136,12.26],[16.54,140.73,5.73]],.71)
        rim([[0,121,11.23],[4.33,122.6,12.76],[11,124.4,11.41],[15.82,128,6]],.82)
        scroll([[.11,119.2,11.03],[7.14,122.39,12.9],[12.53,127,11.6],[15,134,7.58]],2.24,blue,gold)
        scroll([[2.46,120.82,12.63],[6.12,124.75,15.39],[6.34,128,16.4],[9.98,132,15.25]],.84,gold,shine)
        rim([[1.36,118.36,11.22],[8.43,120.2,9.45],[12.71,124.35,6.91],[13.05,130,-1.3]],.51)
        rim([[0,119.6,11.81],[4.4,119.3,11.05],[11.38,123.07,8.92]],.44)
        for j in range(2):
            scroll([[.47,118.07,11.54],[4.3+j*2,121-j*1.15,11.2],[7.33+j*3,120.64,9.1-j]],.71,gold,brass)
    in_space()
    crystal(V(0,121.74,12.72),2.84,4.55)
    # High-waisted, sectional hip guard over a dark fitted underlayer.
    m.group('Vanguard','Hips')
    m.loft([(83,8.91,8.84),(87,14.71,11.48,-1),(92,16.72,12.54,-.71),(97,16.18,11.61),(100,14.37,10.31)],
           night,'silk',36,16)
    a.band(100,15.13,11.62,4.21,blue,'metal',drop=3.76)
    for s in signs:
        in_space(s)
        scroll([[0,83,10.72],[5.32,90.92,12.38],[12.61,96.64,9.81],[18,105.64,2.13]],4.72,steel,gold)
        scroll([[.05,83,11.56],[4.67,92.16,14.36],[14.21,98,8.71],[16.72,106.64,5.61]],1.95,ivory,brass)
        rim([[0,94,14.51],[8,95,13.66],[14.25,99.11,8.95],[17.05,104.83,3.69]],.68)
        rim([[0,98.37,12.72],[7.4,100,11.72],[15.44,103.91,6.35]],.81)
        for j in range(3):
            p=V(11.43+j,96.54-j*3.15,7.09-j*1.77)
            scroll([p,p+V(5.16,1.58,1.36),p+V(9.22+j,9.52-j*2.24,-3.27)],2.31,ivory if j==0 else blue,gold)
            scroll([p,p+V(5.4,-4.81,1),p+V(7.36+j,-12.54,-1)],2.55,steel,gold)
    in_space()
    crystal(V(0,96,14.31),3.13,4.88)
    scroll([[0,84,11],[0,89,14],[0,94,14.5]],2.15,gold,brass)
    # Hip armour ends here.

def greaves():
    for s in signs:
        hip,knee,ankle=a.leg[s]
        suf='.L' if s>0 else '.R'
        def centre(y):
            p=lerp(ankle,knee,(y-10)/41) if y<51 else lerp(knee,hip,(y-51)/40)
            return V(p[0],y,p[2])
        def add(rows,c,mat):
            m.loft([(y,w,d,centre(y)[2]+z,centre(y)[0]) for y,w,d,z in rows],c,mat,26,19)
        m.group('Thigh_Guard',a.blend('Shin'+suf,'Thigh'+suf,46,56))
        add([(48,4.73,5.43,0),(55,4.91,5.66,0),(63,6.12,7.1,0),(76,7.55,8.91,.21),(88,8.26,10.41,-.37),(94,7.04,9,-.51)],a.skin,'skin')
        add([(42,5.65,6,-.5),(51,5.21,6.41,0),(58,5.71,6.7,0),(70,7.54,8.68,0),(76,7.98,9.51,.22)],night,'silk')
        for y,w,d in [(73,8.05,9.79),(76,8.27,10.02)]:
            p=centre(y)
            a.band(y,w,d,1.14,gold,'metal',p[2]+.22,p[0],3.3*s,2.63)
        m.group('Star_Greaves','Shin'+suf)
        add([(6,3.89,4.91,.4),(11,3.62,4.39,0),(20,3.72,4.42,-.31),(34,5.27,6.38,-.66),(40,5.86,6.58,-.63),(47,5.21,5.82,-.14),(52,5.69,6.39,-.12)],blue,'metal')
        def pt(y,x,z):return centre(y)+V(s*x,0,z)
        scroll([pt(6,0,5.66),pt(16,0,4.63),pt(32,0,5.75),pt(47,0,6.05)],3.72,steel,brass)
        for j in signs:
            rim([pt(10,0,5),pt(25,j*2.38,4.61),pt(37,5*j,3.44),pt(45,5.7*j,1.6)],.43)
            scroll([pt(31,0,6.34),pt(41,4*j,6.14),pt(49,7*j,3.63),pt(57,7.51*j,1.87)],1.73,brass,gold)
            scroll([pt(37,0,6.35),pt(41,4.74*j,6.64),pt(48,6.68*j,4.81)],1.47,gold,shine)
        scroll([pt(36,0,6.61),pt(49,0,6.58),pt(55,0,6.79),pt(65,0,8.2)],5.91,steel,gold)
        scroll([pt(43,0,8.46),pt(50,0,9.15),pt(59,0,8.68)],3.36,ivory,gold,False)
        crystal(pt(41,0,8.63),2.21,4.42)
        for j in range(3):
            p=pt(44+4*j,3.2,6.12)
            scroll([p,p+V(5.83*s,3.12,.47),p+V((9.72-j)*s,7.36+3*j,-2.34)],2.23,steel if j!=1 else gold,brass)
            rim([p,p+V(5.76*s,3.81,1.42),p+V((9.77-j)*s,7.58+3*j,-2.18)],.31)
        m.group('Sabatons','Foot'+suf)
        m.transform=rot(Y,14*s),ankle-10*Y
        m.loft([(0,3.31,3.82,-1.44),(3,3,3.72,-1.38),(6,3.34,4,-1.21)],brass,'metal',18)
        m.loft([(0,3.71,7.46,10.12),(1.14,4.56,8.53,10.6),(3.46,4.37,8.91,9.51),(6.71,4.24,9.14,4.47),
                (10,3.93,5.29,.52),(13,3.43,4.37,0)],blue,'metal',26,17)
        a.band(1.26,4.63,8.71,.86,gold,'metal',10.58)
        scroll([[0,1.1,19.31],[0,6,14.4],[0,9.18,7.67],[0,16,4.7]],3.5,steel,gold)
        for j in signs:
            rim([[0,1,19.53],[3.33*j,4.68,14.7],[3.84*j,7.66,6.52],[0,14.27,4.97]],.39)
        in_space()

def gauntlets():
    for s in signs:
        suf='.L' if s>0 else '.R'
        h,e,w,p=a.arm[s]
        m.group('Arms',a.blend('Forearm'+suf,'UpperArm'+suf,111,120))
        m.pipe([h,lerp(h,e,.34),lerp(h,e,.82),e,lerp(e,w,.3),lerp(e,w,.67),w],
              [5.43,4.73,3.49,3.51,3.88,2.93,2.28],a.skin,'skin',19,26,side=Z)
        m.group('Moon_Pauldrons','UpperArm'+suf)
        a.sleeve_band(h,e,.49,5.16,4.92,night,'silk')
        for t in [.39,.6]:a.sleeve_band(h,e,t,5.19 if t<.45 else 4.77,.73,gold)
        in_space(s)
        for j in range(3):
            q=V(17.46+1.64*j,141.44-j*4.38,.11)
            m.ell(q,[8.43-j*.64,5.01,7.7-j*.54],[steel,blue,steel][j],'metal',22,12,rot(Z,-21))
            scroll([q+V(-5.18,-2.27,6),q+V(1.29,1,7.61-j*.49),q+V(8.13,-.73,5.63),q+V(11.46,-4,2.81)],2.26,ivory if j!=1 else steel,gold)
            rim([q+V(-5,-2.06,6.61),q+V(1,-1.43,7.97-j*.49),q+V(8.13,-2.18,5.69),q+V(11.51,-3.97,2.7)],.48)
        for j in range(3):
            q=V(11.16+j*2,139.83-j*1.76,7.4)
            scroll([q,q+V(5.61,5.94,.52),q+V(9.02+2*j,15.67-3*j,-2.34)],2.06,gold if j!=1 else steel,brass)
        crystal(V(17.33,141.23,9.14),1.62,3.34,R=rot(Z,-26))
        in_space()
        m.group('Star_Vambraces','Forearm'+suf)
        m.pipe([e,lerp(e,w,.19),lerp(e,w,.52),w],[4.46,5.47,4.26,2.93],blue,'metal',18,14,side=Z)
        for t,r in [(.06,5.35),(.18,5.83),(.85,3.8),(.97,3.31)]:
            a.sleeve_band(e,w,t,r,1.27,gold)
        line=[w+Z*2.84,lerp(e,w,.52)+Z*4.37,e+Z*5.81,e+V(5.14*s,6,1.32)]
        scroll(line,4.41,steel,gold)
        scroll([line[0],line[1]+Z*1.75,line[2]+Z*1.04],2.37,ivory,brass)
        scroll([line[1],line[2]+V(3*s,0,0),line[3]+V(2.9*s,0,0)],2.16,gold,brass)
        crystal(line[1]+Z*2.66,1.61,3.09,R=rot(Z,-31*s))
        m.group('Gauntlets','Hand'+suf)
        m.pipe([w,p],[2.99,3.23],night,'silk',14,side=Z,depth=1.23)
        m.ell(p,[4.11,3.27,2.66],brass,'metal',16,11)
        for j in range(4):
            q=p+X*(j*1.88-2.81)-Y*(.25*abs(1.5-j))
            m.pipe([q+V(-.43*s,2.54,.46),q+V(0,.28,2.81),q+V(.13,-2.4,2.23),q+V(.32,-3.31,.51)],
                  [.85,.88,.73,.46],blue,'metal',9,10)
            m.ell(q+V(0,1.03,2.76),[.83,1.12,.64],steel,'edge',8,6)
            m.ell(q+V(0,-1.05,2.83),[.86,.41,.27],gold,'edge',8,6)
        m.pipe([p+V(3.23*s,3,0),p+V(4.24*s,.5,1.46),p+V(3.19*s,-1.52,.65)],[1.32,1.21,.64],gold,'metal',10,8)
    # End of the arm armour.

def greatbow():
    m.group('Lunar_Bow','Bow')
    p=a.arm[1][3]
    grip=rot(Z,8.15)
    m.transform=grip,p
    m.bar([-16,0,0],[16,0,0],1.54,night,'leather',14)
    for i in range(-7,8):
        m.bar([i*1.7,0,0],[i*1.7+.45,0,0],1.69,gold,'metal',12)
    for s in signs:
        m.transform=grip@np.diag([s,1,1]),p
        path=curve([[9,0,0],[17,-2,0],[26,-1.6,0],[38,3.56,0],[54,11.28,0],[64,17,0],[72.4,17.62,0]],30)
        m.pipe(path,[2.31,2.67,2.13,1.84,1.35,.96,.06],steel,'metal',12,side=Z,depth=1.25)
        for d in signs:
            u=unit(np.cross(Z,np.gradient(path,axis=0)))
            line=path+u*d*np.linspace(3.06,.08,len(path))[:,None]
            m.pipe(line,[.57,.77,.46,.31,.035],gold,'edge',7,side=Z)
        m.pipe(path+Z*np.linspace(2.4,.21,len(path))[:,None],[.19,.38,.21,.031],ice,'frost',6,side=Z)
        for j in range(3):
            q=V(10.01+6.71*j,-.54+j*.61,1.15)
            scroll([q,q+V(3.37,5.34,-.1),q+V(5.88,11.46,0),q+V(10+2*j,15-j*2.24,-1)],2.32,brass,gold)
            scroll([q+Z*1.47,q+V(5.5,6.64,1.45),q+V(11,10.54-j*2.55,.65)],1.52,steel,gold)
            scroll([q,q+V(3.28,-4.54,1),q+V(7.23,-10.46+j*2.85,0)],1.73,gold,brass)
        scroll([[42,6,1],[54,7.92,1],[60,13.86,.7],[67,14.44,.36]],1.38,gold,brass)
        scroll([[50,10,0],[56,15.84,.6],[69,19,0],[76,18,0]],1.61,gold,brass)
        crystal(V(18,-.38,3.31),3.13,5.65,R=rot(Z,-28))
        crystal(V(49,10.5,1.69),1.26,2.92,R=rot(Z,-43))
        m.bar([0,17,0],[67,17,0],.102,'eaf6ff','light',6)
    in_space()
    nock=V(-6,103.53,27)
    tip=V(6.42,51.6,27.7)
    m.bar(nock,tip,.41,ice,'starlight',8)
    for d in signs:
        q=tip+V(-4.73+d*3.19,12,0)
        a.leaf([tip,q,q+V(-2.66,4.1,0)],1.54,ice,ivory,'frost')
    crystal(lerp(tip,nock,.19),1.97,5.91,R=rot(Z,19))

def luminous_wings():
    m.group('Sapphire_Pinion','Mantle')
    rng=np.random.default_rng(117)
    def feather(path,width,veil=False):
        path=curve(path,21)
        t=np.linspace(0,1,len(path))
        w=width*(.02+sin(t*np.pi)**.74)*(.99+.08*cos(t*6.28))
        v=unit(np.cross(Z,np.gradient(path,axis=0)))
        u=np.array([-1,-.88,-.49,-.09,0,.26,.61,.91,1])
        q=path[:,None,:]+v[:,None,:]*u[None,:,None]*w[:,None,None]+Z*(1-abs(u))[None,:,None]*(1.82*sin(t*np.pi))[:,None,None]
        fac=(.22+.51*t[:,None]+.57*sin(np.pi*t[:,None])**2)*(.56+.44*sin(np.pi*u*.91)**2)
        c=a.mixed('64caff','061498',np.clip(fac[:,:,None],0,1))
        m.grid(q,c,'veil' if veil else 'azure')
        for j in [0,4,8]:
            m.pipe(q[:,j],[.081,.236 if j else .34,.17,.028],ice,'frost' if j or veil else 'starlight',5,side=Z)
        if not veil:
            for k in range(6,16,3):
                m.pipe([q[k,4],q[k+1,2],q[k+3,0]],[.025,.126,.014],ice,'frost',5,7,side=Z)
    for s in signs:
        in_space(s)
        for j in range(9):
            r=V(5.3,124-j*.9,-21)
            end=V(84.2+3.7*sin(j*.78)-j*1.15,207.4-j*11.33,-31.6-j*.56)
            mid=lerp(r,end,.52)+V(-4,4-1.45*j,-.63)
            feather([r,mid,lerp(mid,end,.63)-Y*(9-j*.73),end],10.9-j*.42,True)
        for j in range(9):
            r=V(9.71,129-j*1.76,-19.14+j*.31)
            end=V(78.5+6.62*sin(j*.76)-j*2.63,200.86-j*10.82,-25.19+j*.41)
            mid=lerp(r,end,.54)+V(-4.6,5.22-1.14*j,0)
            feather([r,mid,lerp(mid,end,.61)-Y*(11.69-j*1.03),end],7.82-j*.34)
        for j in range(6):
            r=V(9.64,127.6-j*1.61,-16.93)
            end=V(45.71+8*sin(j*.71),176.37-j*11.89,-17.41)
            feather([r,lerp(r,end,.53)+V(-6.87,1.98,-.36),end],5.13)
        for j in range(3):
            end=V(55.66-8.52*j,98.49-16.44*j,-24-j)
            feather([[10,121,-21],[33+j*2,119,-22],[49-3*j,107-7*j,-18],end],6.24-j*.52,True)
        # Curved transparent streamers lift free of the feathers.
        for j,pts in enumerate([[[16,127,-15],[52,150,-14],[79,144,-11],[75,127,-12],[62,126,-10]],
                                [[21,134,-17],[44,115,-16],[56,98,-11],[49,83,-9],[53,71,-9]],
                                [[18,146,-17],[41,174,-23],[72,189,-24],[86,207,-25]]]):
            line=curve(pts,31)
            m.pipe(line,[.04,.25,.54,.31,.02],blue,'veil',9,side=Z,depth=4.87)
            m.pipe(line+Z*.72,[.045,.16,.26,.03],ivory,'starlight',6,side=Z)
        # Fine inlaid arcs, diamond specks and six-point glints.
        for j in range(5):
            line=curve([[9,120,-15],[26+j*4,151-j*7,-14],[59.7+j*2,168-j*10,-16],[80-j,195-j*13,-22]],28)
            m.pipe(line,[.035,.184,.054],'c4eaff','frost',5,side=Z)
        for j in range(118):
            x=rng.uniform(22,81)
            y=rng.uniform(108+.007*(x-50)**2,148+.676*x)
            if 126<y<146 and x<32:continue
            p=V(x,y,rng.uniform(-15,-4))
            r=rng.uniform(.064,.39)
            m.gem(p,r,r*1.41,ivory,'starlight',sides=4)
            if j%9==0:
                m.gem(p,.21,r*7,ivory,'starlight',sides=4)
                m.gem(p,r*5,.17,ivory,'starlight',sides=4)
        for j in range(3):
            scroll([[5,120,-22],[16,133+j*2,-23],[21+j*6,145-j*3,-20]],2.5,steel,gold)
    in_space()
    m.group('Astral_Harness','Chest')
    m.ell([0,130,-10.24],[12.7,10.64,7.67],blue,'metal',20,14)
    crystal(V(0,130,-19.62),5.2,9.89,R=rot(Y,180))
    for s in signs:
        in_space(s)
        rim([[0,130,-19],[6,137,-19],[12,138,-18],[15,135,-14]],.94)
    in_space()

def sculpt(source):
    global a,m
    a=source
    m=a.m
    hair_and_helm()
    cuirass()
    greaves()
    gauntlets()
    greatbow()
    luminous_wings()
    # Extend the lower leg while keeping the feet and skeleton in registration.
    for surfaces in m.groups.values():
        for chunks in surfaces.values():
            for p,no,*_ in chunks:
                p[:,1]+=.071*np.clip(p[:,1]-.09,0,.81)
                no[:,1]/=np.where((p[:,1]>.09)&(p[:,1]<.958),1.071,1)
                no[:]=unit(no)
    for k,(idx,p,parent) in m.joints.items():
        p[1]+=.071*np.clip(p[1]-9,0,81)
