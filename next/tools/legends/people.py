"""Ten posed studies assembled from anatomical landmarks instead of image coordinates."""
from geometry import *
from anatomy import torso, legs, pose, limb, hand, band, panel, frames, coin_hand
from portrait import portrait
from aqua import aqua
from robin_camoes import robin, camoes
from trimwork import (stitch, lace, ribbon, choker, heartline, filigree,
                      flower, teardrop, eris_costume, eris_sleeve, silk_wrap,
                      shoulder_strap, fluted_cuff)

def start(k,height,cloth,hair,shine,leg,shoe,top=10,trim=None,cuff=None):
    male=k in (25,33)
    skin={25:'d7a685',33:'c68c65',34:'ebbc9c',32:'ffdac4'}.get(k,'ffdac5')
    m=Figure(k,height,male,skin,hair,shine)
    legs(m,leg,shoe,top,trim,cuff)
    torso(m,cloth)
    portrait(m)
    return m

def skirt(m,name,rows,color,folds=18,amp=.041,borders=(),width=pi,ang=0,hem=None,mat='cloth'):
    """Draped sector around the hips. Rows run upward from hem to waistband."""
    m.partname(name)
    rows=np.array([list(row)+[0]*(4-len(row)) for row in rows])
    if not m.male:
        # Preserve the flare of the hem. Only the fitted part follows the
        # smaller waist, hip and rib-cage profiles.
        _,_,_,neck,ribs,waist,hip,_=frames[m.key]
        ys=rows[:,0]
        rows[:,1]*=np.interp(ys,[32,68,89,104,125,136,143],[1,.971,hip,waist,ribs,ribs,neck])
        rows[:,2]*=np.interp(ys,[32,68,89,104,125,136,143],[1,.99,.959,waist,.955,.943,neck])
    prof=PchipInterpolator(rows[:,0],rows[:,1:])
    a=np.linspace(ang-width,ang+width,max(int((4 if m.male else 7)*folds*width/pi),24)+1)[None,:]
    bottom,top=rows[0,0],rows[-1,0]
    def points(t,extra=0):
        y=bottom+(top-bottom)*t
        rx,rz,z=np.moveaxis(prof(y),-1,0)
        f=cos(folds*a+.46*t)
        w=(.13+.87*(1-t)**.64)
        r=1+amp*(f-.3*cos(2*folds*a+.92*t))*w
        if not m.male:
            r+=amp*.35*w*sin(a*5.0+2.1*t)
        return xyz((rx*r+extra)*sin(a),y+(.39*w*f+(hem(a) if hem else 0))*(1-t),z+(rz*r+extra)*cos(a))
    t=np.linspace(0,1,28)[:,None]
    p=points(t)
    tint=(.5-.5*cos(folds*a+.46*t))*.18*(1-t)
    if not m.male:tint=tint*1.68+.12*np.exp(-((t-.995)/.14)**2)
    m.grid(p,mix(color,'181630',tint),mat)
    for offset,h,c in borders:
        u=np.clip((offset+np.linspace(0,h,4)[:,None])/(top-bottom),0,1)
        m.grid(points(u,.185),c,'edge' if c in (gold,light) else 'silk')
    if width<pi:
        for q in (p[:,0],p[:,-1]):
            if not m.male:
                q=q.copy()
                q[-1]*=V(.902,1,.882)
            m.pipe(q,.19,borders[-1][2] if borders else color,'silk',7,side=Z)
    if width==pi:
        m.grid(np.stack([p[0]*[.91,1,.91]+Y,p[0]]),mix(color,ink,.35),mat)
    return p

def brooch(m,pos,r,jewel):
    m.ell(pos,[r,r*1.12,r*.49],gold,'metal',18,10)
    m.ring(pos+Z*(.39*r),(.81*r,.91*r),.14*r,light,Z,22,'edge')
    m.gem(pos+Z*(.47*r),r*.78,r*.88,jewel)

def nightingale():
    navy='252843'; slate='414264'; white='efe5d5'
    m=start(34,169,navy,'41241f','885036',navy,'342733')
    skirt(m,'Navy_gown',[[8,32,29,-2.7],[25,30.85,27.43,-2.3],[61,24.2,21.21,-1.7],
        [85,18.49,14.37,-1.37],[93,17.38,11.95,-.8],[104,12.7,9.13,.5]],navy,
        19,.029,[(1.3,.57,slate),(2.4,.24,slate)])
    skirt(m,'Apron',[[19,33.65,30.61,-2.14],[40,30.13,27.38,-2.18],[68,24,20.52,-1.44],
        [88,19.89,15.46,-1],[103.9,13.72,10.18,.44]],white,16,.017,
        [(0,1.03,pearl),(2.18,.36,'d6c5ac')],1.21,hem=lambda a:1.2*(1-cos(a*2)))
    m.partname('Bodice')
    panel(m,103,125,lambda y:-.52-(y-103)*.006,lambda y:.52+(y-103)*.006,white,.51,'cloth',pearl)
    for s in signs:
        shoulder_strap(m,s,104,.53,104,2.81,1.42,white,pearl)
    a=np.linspace(-.67,.67,26)
    lace(m,m.body(124.87,a,.91),1.61,'f8efe4','dcc4a2',11)
    choker(m,white,pearl,1.53,frames[34][3])
    m.partname('Collar')
    panel(m,135,140.71,-pi,pi,white,.38,'silk')
    a=np.linspace(-pi,pi,105)
    lace(m,m.body(135.22,a,.73),2.14,pearl,'dcc4a2',41)
    brooch(m,m.body(134,0,1.41),1.92,'435374')
    for y in [127.4,130.13,132.4]:m.ell(m.body(y,0,.37),[.43,.43,.42],gold,'metal')
    for s in signs:
        m.pipe(m.body(np.linspace(125,134.2,13),s*.167,.24),.17,slate,'silk',7)
    m.partname('Apron_tie')
    band(m,104,5.2,white,pearl,1.96)
    for s in signs:
        m.pipe([[0,104,-10.8],[s*6,106,-13],[s*9.2,105,-13.33],[s*7.7,102,-13.55],[0,104,-11.13]],
            [1.52,2.08,2.46,2.15,1.3],white,'cloth',10,22,side=Y,depth=.28)
        m.pipe([[0,104,-11.13],[s*4,97,-14.96],[s*5.69,84,-18.84],[s*5.37,69+5*s,-22.2]],
            [1,2.37,2.31,2.61],white,'cloth',12,22,side=X,depth=.18)
    m.ell([0,104,-12.39],[2.58,2.27,1.76],pearl,'cloth')
    pose(m,-1,[-22.36,105.74,.66],[-30.72,84.49,13.61])
    pose(m,1,[22.29,104.86,-2.68],[25.89,80.34,5.44])
    for s in signs:
        wr=limb(m,s,navy,white,'long',pearl)
        fluted_cuff(m,s,pearl,'cfb991',2.34)
        if s==1:hand(m,s);continue
        center=hand(m,s,'grip',axis=Z)
    m.partname('Lantern')
    with m.at(center):
        # The bail passes through the grip and lies in the sagittal plane.
        a=np.linspace(0,pi,27)
        m.pipe(xyz(0,-9.6+9.6*sin(a),7.48*cos(a)),.49,bronze,'metal',9)
        m.loft([[-31.3,8.13,8.13],[-30.27,8.68,8.68],[-28.88,7.59,7.59],[-27.93,6.91,6.91]],bronze,'metal',18)
        m.loft([[-28,6.46,6.46],[-24.88,6.83,6.83],[-16.63,5.77,5.77],[-14.27,5.22,5.22]],'ffb336','glow',24,16)
        m.loft([[-15,7.2,7.2],[-13.95,7.4,7.4],[-11.67,4,4],[-10.55,3.4,3.4],[-8.74,3.3,3.3]],bronze,'metal',22)
        for y,r in [(-30.63,8.57),(-28,7.83),(-14.42,7.4),(-9.61,3.7)]:
            m.ring([0,y,0],r,.41,gold)
        for a in np.arange(6)*tau/6:
            with m.at([0,0,0],rot(Y,a*180/pi)):
                m.pipe([[0,-29,7.4],[0,-24,7.94],[0,-14.2,6.76]],.42,bronze,'metal',7,10)
                m.bar([0,-28.4,7.56],[6.81,-14.8,3.85],.19,gold)
        for s in signs:
            m.bar([0,-9.42,s*7.5],[0,-14.6,s*6.79],.54,gold)
            m.ring([0,-9.42,s*7.5],1.31,.32,light,X)
        for a in np.arange(10)*tau/10:
            with m.at([0,0,0],rot(Y,a*180/pi)):
                m.ell([0,-13.31,6.71],[.62,.47,.27],'5b321f','metal',9,6,rot(X,27))
                m.ell([0,-29.68,8.31],[.32]*3,light,'edge',8,6)
    return m


def cloak(m,c,y,width,trim,neck=136,spread=0):
    m.partname('Cape')
    u=np.linspace(-1,1,53)[None,:]
    v=np.linspace(0,1,26)[:,None]
    w=width*(1-v)+v*(16.1+1.6*m.male)
    z=-(22+spread)*(1-v)-v*14.13-5.2*sin(pi*v)
    p=xyz(u*w,(1-v)*(y+7*u*u)+v*(neck-4.3*u*u),
          z+u*u*(5.92+4.15*v)+1.06*cos(9*pi*u+v))
    m.grid(p,c,'cloth',flip=True)
    for q in [p[:,0],p[:,-1],p[0]]:m.pipe(q,.38,trim,'edge',7,side=Z)
    m.pipe([[-16.6,132,-8.7],[-10,135,-12.4],[0,135.86,-13.16],[10,135,-12.4],[16.6,132,-8.7]],
           [1.23,3.11,3.33,3.11,1.23],c,'cloth',14,20,side=Y,depth=1.68)

def capelet(m,c,trim,hem=120):
    return skirt(m,'Mantle',[[hem,29 if m.male else 25.81,17.12,-.9],[hem+6,28 if m.male else 25.14,15.76,-.6],[135,26.38 if m.male else 22.71,13.2,-.51],
       [139,16.1,10.27,-.68],[142.7,6.68,6.83,.22]],c,13,.024,
       [(0,.97,trim),(2,.34,trim)],hem=lambda a:6.2*cos(a))

def linger():
    blue='60689e'; pale='ded9ee'; red='9d373d'
    m=start(32,165,pale,'28202d','674157',pale,'e9dcce')
    skirt(m,'Underdress',[[12,26,25,-1],[52,22.42,19.1,-1.16],[88,17.46,13.2,-1.36],[104,13.12,10]],pale,
        17,.038,[(.7,.42,gold),(1.6,1,ivory),(3,.46,'b4a3c0')])
    wrap=skirt(m,'Wrap',[[22,29,28,-1.1],[58,26.02,22.47,-1.36],[89,19.42,15,-1.23],[104,14.18,10.09]],
        blue,16,.031,[(0,1.71,pearl),(2.04,.34,gold),(3.6,.33,light)],hem=lambda a:9+9*sin(a))
    m.partname('Silk_collar')
    panel(m,103,134,lambda y:-1.4+.024*(y-103),1.54,blue,.3,'silk')
    band(m,104,6.33,red,light,1.88)
    silk_wrap(m,wrap,pale,blue,red,frames[32][3])
    pose(m,-1,[-23,106,1],[-27.6,119.4,22])
    pose(m,1,[22.13,105.73,1],[14.72,97.73,24.12])
    for s in signs:
        limb(m,s,pale,'7c77b3','long',light)
        sh,el,wr=m.arm[s]
        t=unit(el-sh)
        origin=lerp(sh,el,.51)
        m.pipe([sh-.64*t,sh+t*4,origin-3*t,origin],[4.89,5.31,5.98,6.48],pale,'silk',30,18,ripple=.043)
        for h,r,c in [(0,6.45,blue),(-.91,6.29,gold),(-1.54,6.14,blue)]:
            m.ring(origin+t*h,r,.25,c,t)
        flower(m,origin+Z*6.36-t,1.09,pearl,gold)

    hand(m,1,'cup')
    q=hand(m,-1,'grip')
    m.partname('Jade_staff')
    m.bar(q-Y*(q[1]-.66),q+Y*20,1.43,wood)
    m.bar(q+Y*10,q+Y*21,1.76,gold)
    with m.at(q):
        m.pipe([[0,17,0],[-2,23,1],[-3.37,27.6,-.96],[0,32,0],[3.23,37.6,.4],[.26,41,0],
            [-4.72,40.98,.36],[-7.27,36,0],[-4.57,34.6,1]], [1.53,1.77,2.15,1.25,1.63,2.27,2.13,2.91,1.03],'387355','jewel',14,34)
        for i in range(5):m.ring([0,18+i,0],1.89,.27,light)
        for s in signs:
            m.pipe([[s*1,20,.6],[s*3.9,23,1.46],[s*5.12,26.05,.37],[s*4.17,28.81,.26]],
                   [.62,.43,.36,.07],gold,'metal',9,18)
        flower(m,V(0,26,1.87),3.12,'fef5de',gold,7)
        m.gem([0,26,3.27],1.08,1.47,'55bea5')
        m.ell([-7.29,37,2.43],[.67]*3,gold,'metal')
    return m

def stella():
    blue='28283f'; wine='812634'
    m=start(35,163,blue,'b5b9d7','f4f6ff','e9d7c7','382632',27,gold,'4b3230')
    skirt(m,'Pleats',[[62,26.34,20.27,-.68],[74,23.62,18.52,-.77],[90,18.36,14,-1],
       [104,13.28,9.49]],blue,22,.056,[(.56,.87,gold),(2.3,.41,'ada1a8')])
    skirt(m,'Coat_tails',[[88,20.21,16.02,-1],[100,15,11.5],[105,13.88,9.91]],
       '33334b',9,.035,[(.1,.58,gold)])
    mantle=capelet(m,blue,light,116.51)
    m.partname('Belt')
    band(m,104.5,5,'452d2b',gold,1.84)
    m.ring(m.body(104.5,0,2.43),(3.06,2.1),.43,gold,Z)
    m.gem(m.body(104.5,0,2.69),1.04,1.43,light,'edge')
    for s in signs:
        for y in (110,115.27,120.55):m.ell(m.body(y,s*.42,.44),[.61,.61,.38],gold,'metal')
    m.partname('Cravat')
    def mantle_point(a,y,h=.57):
        return stitch(mantle,.5+a/tau,y)+V(h*sin(a),0,h*cos(a))
    # Ivory shirt front and crossed lapels lie directly on the mantle.
    h=np.linspace(128.61,142.7,21)
    front=np.array([[mantle_point(a,y) for a in np.linspace(-w,w,17)]
                    for y,w in zip(h,np.linspace(.01,.76,len(h)))])
    m.grid(front,ivory,'silk')
    for edge in (front[:,0],front[:,-1]):m.pipe(edge,.4,gold,'edge',7,side=Z)
    pin=mantle_point(0,139.11,1.34)
    for s in signs:
        m.pipe([pin, pin+V(s*2.75,-1.87,1.16),pin+V(s*2.24,-3.12,1.86),pin],
               [.32,.39,.47,.28],'2c4861','silk',8,15)
        m.pipe([pin, mantle_point(s*.05,134.33,1.05),mantle_point(s*.11,130.07,1.1)],
               [.38,.68,.27],'2c4861','silk',9,13,depth=.67)
    brooch(m,pin,1,'38656f')
    m.partname('Ribbon_and_badge')
    lace(m,mantle[0],1.99,pearl,'e2c8ba',47)
    line=[mantle_point(a,126.39+6.17*(a+.1)**2,.93) for a in np.linspace(-1.22,1.02,67)]
    q=ribbon(m,line,[1.91,2.04,2.26,1.93],wine,pearl)
    m.pipe(q[:,5]+.12*Z,.32,pearl,'silk',7,side=Y)
    for path in (q[0],q[-1]):m.pipe(path,.34,gold,'edge',7,side=X)
    p=mantle_point(.51,129.04,1.93)
    for s in signs:
        ribbon(m,[p,p+V(s*1.24,-5.1,1.91),p+V(s*2.22,-10.34,1.76),p+V(s*3,-17.61+s*1.79,.18)],
               [1.07,1.22,1.26,1.31],wine,ivory,X)
    with m.at(p,rot(Y,19)):
        m.gem([0,0,0],3.91,5.06,gold,'metal')
        m.gem([0,0,1.52],3.1,4.01,'394168','silk')
        m.gem([0,0,3.07],1.23,2.52,light,'edge')
    pose(m,-1,[-26,108,7],[-25.68,130.6,18.1])
    pose(m,1,[22.85,105.31,-2.31],[26.23,80.41,5.68])
    for s in signs:limb(m,s,blue,'3a384d','long',gold)
    q=hand(m,-1,'grip',axis=Z)
    hand(m,1)
    m.partname('Lunar_disc')
    center=q+V(7.18,-26,3.78)
    m.pipe([q+3.74*Z,q+V(7,0,3.8),center],.185,light,'silk',6)
    m.ell(center,[5.01,5.01,1.67],gold,'metal',24,12)
    m.ell(center+Z*.67,[4.26,4.26,1.34],blue,'silk',22,12)
    m.ell(center+Z*1.64,[2.95,2.95,1.06],light,'edge')
    m.ell(center+Z*1.92+X*1.21+Y*.55,[2.53,2.53,1.04],blue,'silk')
    for a in np.arange(16)*tau/16:
        m.ell(center+V(cos(a)*3.74,sin(a)*3.74,1.43),[.17]*3,light,'edge',7,5)
    m.gem(center+V(1.35,.89,2.97),.71,1.12,light,'edge')
    return m

def eris():
    blue='453880'
    m=start(39,164,blue,'cac3df','fff5f2',pearl,'60457d')
    skirt(m,'Silver_gown',[[11,31,26,-1],[48,27,22,-1],[80,19.81,16.36,-1],[104,12.8,9.47]],
       'd8c4df',17,.042,[(1,.72,gold),(2.64,1.65,pearl)])
    skirt(m,'Flounce',[[20,34,29.24,-1],[47,30.7,26,-1],[69,26.11,21.98,-1]],
          pearl,16,.031,[(0,1.38,light),(2.28,.6,gold)],
          hem=lambda a:18*np.exp(-((a/.57)**2)))
    outer=skirt(m,'Violet_silk',[[31,36.36,31.86,-1],[67,28.85,24.17,-1],[92,19.12,14.7,-1],[105,14,10.11]],
          blue,16,.035,[(0,1.41,light),(2.28,.6,gold)],
          hem=lambda a:19*np.exp(-((a/.57)**2)))
    band(m,105,4.08,blue,gold,1.79)
    eris_costume(m,outer,blue)
    pose(m,-1,[-23.36,106.6,4.32],[-15.19,128,14.7])
    pose(m,1,[23.89,105.51,-.68],[29.23,81.16,6.27])
    for s in signs:
        limb(m,s,blue,ivory,'draped',gold)
        eris_sleeve(m,s)
    hand(m,1)
    q,r=coin_hand(m,-1)
    m.partname('Coin')
    with m.at(q,r):
        m.ell([0,0,0],[3.49,3.49,.59],gold,'metal',32,12)
        for s in signs:
            m.ring(.36*s*Z,3.01,.26,light,Z)
            m.gem(.58*s*Z,1.33,1.94,light,'edge',rot(Y,90*(1-s)))
            for a in np.arange(12)*tau/12:
                m.ell(V(2.43*cos(a),2.43*sin(a),.46*s),[.158]*3,light,'metal',7,5)
    return m

def lastiara():
    teal='164450'
    m=start(16,170,pearl,'e5a64e','ffeab4',ivory,'6b3f22',18,gold)
    skirt(m,'Ivory_pleats',[[11,31.07,26.8,-1],[49,26.6,22.3,-1],[82,18.4,14.49,-1],[104,13.6,9.76]],
        'f2e1d8',23,.043,[(.24,1.13,light)])
    outer=skirt(m,'Overdress',[[24,36,31,-1],[59,27.58,23.74,-1],[88,19.6,16.4,-1],[104,13.65,10.51]],
        teal,18,.047,[(.2,1.49,gold),(2.14,.59,light)],pi-.44,pi,hem=lambda a:7.37*cos(a))
    m.partname('Pleated_bodice')
    heartline(m,pearl,'d6b9a4',1.68)
    a=np.linspace(-pi,pi,133)
    edge=m.body(m.neckline(a)-.43,a,.43)
    m.pipe(edge,.46,teal,'silk',9,side=Y)
    m.pipe(edge-.54*Y,.21,light,'edge',7,side=Y)
    for i in range(-5,6):
        t=np.linspace(0,1,31)
        a=i*(.154+.032*t)
        q=m.body(104+(m.neckline(a)-104)*t,a,.21)
        m.pipe(q,.169,'b3a1ad' if abs(i)<5 else gold,'silk',7,side=Z)
        m.pipe(q+.23*X,.116,ivory,'silk',6,side=Z)
    pin=choker(m,'30232d',light,1.55,frames[16][3])
    a=np.linspace(0,tau,57)
    lace(m,xyz(4.52*sin(a),142.94,4.92*cos(a)-.57),.96,pearl,'d9c7be',19,Y)
    m.partname('Ruby_ribbon')
    for s in signs:
        m.pipe([pin,pin+V(4*s,.84,.54),pin+V(5*s,.23,0),pin+V(1.14*s,-.74,.04)],
               [.83,1.67,1.23,.52],'792232','silk',12,16,side=Y,depth=.38)
        q=m.body(np.linspace(141,131.84+s*1.22,22),s*np.linspace(0,.28,22),1.09)
        ribbon(m,q,[.95,1.1,1.23,1.49],'802233',ruby,X)
    brooch(m,pin+Z,1.24,ruby)
    teardrop(m,m.body(125,0,1.25),1.46,ruby)
    m.partname('Brocade')
    for s in signs:
        loc=lambda u: u if s>0 else 1-u
        for i in range(11):
            y=34.1+i*6.03
            p=stitch(outer,loc(.002),y)+.28*Z
            m.lock([p,stitch(outer,loc(.017),y+1.66)+.52*Z,
                    stitch(outer,loc(.035),y+3.95)+.22*Z],1.13,gold,.27,X,8,'metal')
            m.ell(p+Y*1.77,[.36]*3,light,'edge',8,5)
        m.pipe(outer[:-2,2 if s>0 else -3]+.27*Z,.21,light,'edge',7,side=X)
    band(m,104,6.27,teal,gold,1.82)
    p=m.body(104,0,2.58)
    brooch(m,p,1.98,ruby)
    filigree(m,p,1.13)
    pose(m,-1,[-23,104,1],[-28,80.1,8.3])
    pose(m,1,[23.2,105.31,-2.31],[27.03,80.91,5.68])
    for s in signs:
        limb(m,s,teal,teal,'glove',gold)
        sh,el,wr=m.arm[s]
        u=unit(wr-el)
        a=unit(el-sh)
        armlet=lerp(sh,el,.33)
        m.pipe([armlet+1.91*a,el-8*a,el-1.03*a,el+6.84*u,wr-u*9.13,wr-u*5.01],
               [4.66,6.47,7.12,7.21,5.67,3.57],teal,'silk',35,30,ripple=.061,twist=1.79)
        with m.at(wr,frame(-u,Z)):
            m.loft([[4.61,3.86,3.86],[6.88,4.81,4.81],[9.21,6.16,6.16]],teal,'silk',32)
            for h,r,c in [(4.69,3.91,light),(6.55,4.81,gold),(9.17,6.18,gold)]:
                m.ring([0,h,0],r,.26,c)
        with m.at(armlet+4.97*Z,frame(-a,Z)):
            filigree(m,V(0,-1.31,.17),.61)
        fluted_cuff(m,s,pearl,light,1.41)
    hand(m,1)
    axis=unit(V(.4,1,-.21))
    grip=hand(m,-1,'grip','432b27',axis)
    m.partname('Straight_sword')
    with m.at(grip,frame(axis,Z)):
        m.bar([0,9,0],[0,-9,0],1.54,'492632','leather')
        m.ell([0,9,0],[2.4]*3,gold,'metal')
        m.pipe([[-9,-10,0],[-4,-8,0],[0,-8.45,0],[4,-8,0],[9,-10,0]],[.51,1.54,1.92,1.54,.51],gold,'metal',10,17)
        m.gem([0,-8.66,1.65],1.93,2.83,ruby)
        for s in signs:
            m.lock([[0,-8.6,1.26],[s*3.7,-6.45,1.08],[s*5.39,-4.68,.5]],1.02,light,.39,X,10,'metal')
        for i in range(4):m.ring([0,4+i,0],1.58,.15,gold)
        m.pipe([[0,-8,0],[0,-18,0],[0,-65,0],[0,-77,0]],[2.8,2.54,1.2,.04],'c2d5df','metal',4,side=X,depth=.34,flat=True)
        m.bar([0,-10,.97],[0,-27,.84],.19,light)
    return m


def plato():
    purple='662653'; white='ebd2ab'
    m=start(33,175,white,'c9bdad','fff2d8','b87b50','81502d',6.7,'c29157')
    skirt(m,'Chiton',[[17,24.35,19.72,-.62],[60,21.43,18.18,-.44],[89,18.81,14.67,-1],[104,16.51,12.06]],
        white,19,.051,[(1.64,.94,ivory),(3.28,.45,gold)])
    m.partname('Himation')
    a=np.linspace(-pi,pi,67)[None,:]
    t=np.linspace(0,1,38)[:,None]
    y0=42+14.45*sin(a+.67)
    y1=121-15.67*sin(a+.2)
    y=lerp(y0,y1,t)
    r=1+.029*sin(31*t+4.4*sin(a)+1.64*cos(2*a))
    p=xyz((27.77-.077*(y-42))*sin(a)*r,y,(23-.072*(y-42))*cos(a)*r)
    m.grid(p,purple,'silk')
    for i in [0,1,-1]:m.pipe(p[i],.48,gold,'metal',7,side=Y)
    for j in range(4):
        path=[[-22,117+2*j,-3.4],[-19,126+2*j,9.6],[-11,129.52+j,15.25],
             [-5,116.23+j*2,18.76],[10,103+2*j,16.61],[18.7,101+2*j,9.74],[19.57,108+2*j,-6]]
        m.pipe(path,3.32,purple,'silk',15,29,side=Z,depth=1.25)
    m.pipe([[-17,125,8],[-10,137,4],[-12,137,-8],[-14,125,-15.66],[-1,114,-19.61],[17,107,-12.87]],
           [5.5,7,7.2,9,8,5],purple,'silk',18,26,side=X,depth=.58)
    for j in range(3):
        m.pipe([[-8,134-2*j,9],[4,130-3*j,13.56],[15,133-2*j,8]],
               [.8,1.29,.6],white,'silk',9,22,side=Y)
    brooch(m,V(-13,131,16.41),3.41,light)
    pose(m,-1,[-24.76,105.46,1.66],[-28.22,79.35,7.48])
    pose(m,1,[27.11,106.38,4.61],[28,129.37,17.13])
    for d in signs:
        limb(m,d,white,white,'rolled')
        a,b,_=m.arm[d]
        color=white if d==1 else purple
        m.ell(a,[7.53,6.32,8.12],color,'silk',22,16)
        m.pipe([a,b+Y*8,b+Y*2],[7.55,9.17,8.37],color,'silk',26,17,ripple=.057)
    hand(m,-1)
    q=hand(m,1,'cup')+Y*7.47
    m.partname('Dodecahedron')
    phi=(1+5**.5)*.5
    points=[]
    for a in signs:
        for b in signs:points.extend([(a,b,-1),(a,b,1),(0,a/phi,b*phi),(a/phi,b*phi,0),(b*phi,0,a/phi)])
    verts=np.array(points)@rot(Y,17).T*4.17+q
    for i,v in enumerate(verts):
        m.ell(v,[.86]*3,light,'metal',8,6)
        for w in verts[:i]:
            if np.linalg.norm(v-w)<5.3:m.bar(v,w,.62,gold)
    return m

def gandalf():
    grey='62606a'; dim='44434e'; string='b49469'
    m=start(25,186,grey,'c4bdaf','fff3da',dim,'463635')
    skirt(m,'Robe',[[9,28.2,24,-1],[48,25.81,22.6,-1],[88,19.45,15.61,-1],[104,16.13,11.64]],
        grey,21,.063,[(1.8,.41,'817d7c')])
    cloak(m,dim,19.42,35.6,'65616b',spread=7.26)
    capelet(m,dim,'736f73',114.86)
    m.partname('Hood')
    m.loft([[94,5.4,4,-18.03],[105,16.67,6.3,-14.47],[127,21.21,9.18,-12.4],[137,15.33,8.81,-10.81],
           [142.37,9.36,7.41,-6.44]],dim,'cloth',30,18)
    for s in signs:
        m.pipe([[s*10,139,4.11],[s*17,132,9.5],[s*17.81,115,9.38],[s*17.74,78,11.2],
                [s*21.27,37,16.73],[s*25.45,19.3,16.17]],[4.7,6.49,5.72,6.28,7.59,.29],dim,'cloth',18,25,depth=.54,ripple=.11)
    brooch(m,V(-10.85,131.83,14.18),3.28,steel)
    m.partname('Belt')
    band(m,104.5,4.3,leather,None,1.72)
    for i in range(3):
        a=np.linspace(0,tau,79)
        m.pipe(xyz(17.34*sin(a),103.24+i*1.22+.37*sin(5*a),13.13*cos(a)),.73,string,'cloth',7)
        m.pipe([[3,104,13.49],[5,98,15],[4.12+i,85,17.2],[7,71+4*i,18.3]],.54,string,'cloth',7,18)
    m.ell([3.67,104.77,13.42],[2.54,2.62,2.15],string,'cloth')
    m.ell([15.64,92.42,12.77],[6.28,8.37,3.08],leather,'leather',19,13)
    pose(m,-1,[-26.37,106.94,3.7],[-30.69,113.26,29.33])
    pose(m,1, [25,105,-.38],[28,79.11,7.12])
    for s in signs:
        limb(m,s,grey,dim)
        sh,el,wr=m.arm[s]
        m.pipe([sh,lerp(sh,el,.65),el,lerp(el,wr,.57)-Y*1.24,wr],
              [6.6,9.51,10.33,9.38,6.45],grey,'cloth',24,22,side=X,ripple=.073,depth=1.16)
    q=hand(m,-1,'grip')
    hand(m,1)
    m.partname('Fire_staff')
    with m.at(q):
        m.pipe([[0,-q[1]+.18,0],[.28,-77,.58],[-.36,-28,.67],[0,0,0],[-.62,26,.57],[0,31.8,0]],
                [1.54,1.63,1.97,1.71,1.91,2.52],wood,'leather',12,26,ripple=.12)
        for i in range(4):
            y=np.linspace(23.5,50.6+2.62*sin(i),22)
            r=np.interp(y,[23,32,40,45,54],[1.2,2.22,5.21,4.48,1.44])
            a=y*.119+i*tau/4
            m.pipe(xyz(r*cos(a),y,r*sin(a)),[.76,1.61,1.59,.41,.07],['9b582b',wood][i%2],'leather',8)
        m.ell([0,40.62,0],[3.21,5.31,3.07],'ffb94b','glow',17,13)
        m.lock([[-1,39,1.47],[.7,44.7,1.07],[-1.36,50,0]],2.38,'ffbb50',.63,X,12,'glow',False)
    return m
