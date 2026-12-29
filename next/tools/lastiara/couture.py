"""Lastiara in court dress. Build separately from the field and standard editions."""
from math import sin, cos, tau, pi
from pathlib import Path

from mesh import Model, X, Y, Z, add, mul, unit
from grip import GRIP, U, D, N
from rig import rig, tailor, between
from textiles import materials
from wardrobe import dress, train
from mane import hair
from portrait import head
from regalia import sword, crown, stone


class CourtDress(Model):
    couture = True

    def patch(self, mat, nu, nv, point, **options):
        if not options.get('swept') and mat in ('dress', 'coat', 'sleeve', 'Velvet'):
            nu, nv = nu*2, nv*2
        elif mat == 'Ivory' and nu == 62:
            nu, nv = 320, 128
        elif mat in ('Hair','Filaments') and nu <= 10:
            # Offset fine individual strands along the normals of the sculpted hair cards.
            for i in range(3):
                path = []
                for j in range(nv+1):
                    t = j/nv
                    u = .14+.345*i+.07*sin(7*t+i*4)
                    p = point(u,t)
                    out = unit((p[0], max(0,p[1]-1.61), p[2]+.045))
                    k = sin(pi*t)**.7
                    path.append((*add(p,mul(out,k*(.0005+.00065*i))), .00018*k))
                self.tube(('Honey','Sunlight','Flax')[i],path,sides=4,steps=nv)
            nu, nv = nu*2, nv*2
        super().patch(mat,nu,nv,point,**options)
        if mat == 'Velvet' and point.__name__ == 'yoke':
            necklace(self,point)


def necklace(m,yoke):
    def front(u,v,lift=.003):
        return add(yoke(u,v),mul((sin(tau*u),.35,cos(tau*u)),lift))
    for s in (-1,1):
        for row in range(2):
            def loop(t):
                return front(s*(.004+.228*t),.49+.119*row+.045*sin(t*pi)-.184*t,.004)
            m.tube('Gold',[loop(i/48) for i in range(49)],.001,7,48,Y)
            for i in range(23):
                r = (.0034 if row else .0021)*(1-.29*i/23)
                m.oval('Pearl' if i%4 or not row else 'Ruby',loop(i/23),(r,)*3,10,7)
        for i in range(9):
            u = s*(.009+i*.025)
            def leaf(t):
                return front(u+.007*sin(t),.353+.061*cos(t),.002)
            m.tube('Champagne',[leaf(tau*j/20) for j in range(21)],.00076,6,20,Z)
            m.oval('Pearl',front(u,.35),(.0021,)*3,9,6)
    stone(m,(0,1.389,.128),.010,.015,.005)
    m.oval('Pearl',(0,1.37,.132),(.0037,.005,.0037))


def embroidery(m):
    m.part, m.bind = 'Mantle', between('Spine','Train',1.094,.97)
    # The leaf garland tracks the same pleats and skin weights as the train.
    def pos(u,v):
        p = train(u,v)
        return add(p,mul(unit((p[0]-.028,.22,p[2]+.052)),.0023))
    for i in range(32):
        def arc(t):
            return pos((i+t)/32,.891+.039*sin(pi*t))
        m.tube('Champagne',[arc(j/24) for j in range(25)],.0016,6,24,Y)
        for j in range(1,8):
            m.oval('Pearl',arc(j/8),(.0024,)*3,7,5)
        for s in (-1,1):
            line = [pos((i+.5+s*.197*sin(pi*t/24))/32,
                        .927-.073*t/24) for t in range(25)]
            m.tube('Gold',line,.0018,7,24,X)
        m.oval('Champagne',pos((i+.5)/32,.895),(.004,.008,.004),10,7)
    for s in (-1,1):
        for i in range(13):
            v = .093+i*.058
            def border(t):
                u = .021+.006*sin(t)
                return pos(u if s>0 else 1-u,v+.024*cos(t))
            m.tube('Champagne',[border(tau*j/24) for j in range(25)],.0011,6,24,Z)
            m.oval('Pearl',border(pi),(.003,)*3,9,6)


def jewelwork(m):
    m.part,m.bind = 'Diadem','Head'
    for s in (-1,1):
        for i in range(5):
            def chain(t):
                a = (.26+.397*(i+t))*s
                h = .009+.042/(1+1.7*(i+t))-.022*sin(pi*t)
                return (.118*sin(a),1.669+h-.021*(1-cos(a))-.01*cos(4*a),.14*cos(a)+.004)
            m.tube('Gold',[chain(j/26) for j in range(27)],.0008,7,26,Y)
            for j in range(1,10):
                m.oval('Pearl',chain(j/10),(.00195,)*3,9,6)
            m.oval('Ruby',chain(0),(.0028,.0042,.0028),12,8)
        for i in range(17):
            a = s*(i+1)*.064
            p = (.116*sin(a),1.668-.021*(1-cos(a))-.01*cos(4*a),.138*cos(a)+.004)
            m.oval('Pearl',p,(.0022,)*3,9,6)
    m.part,m.bind = 'Longsword','Sword'
    for d in (-1,1):
        def blade(t,x):
            return add(GRIP,add(mul(D,t),add(mul(U,x),mul(N,d*(.0082-.0048*(t-.21))))))
        for i in range(10):
            a = .251+.054*i
            for s in (-1,1):
                line = [blade(a+.054*j/20,s*.006*sin(pi*j/20)) for j in range(21)]
                m.tube('Gold',line,.00092,6,20,N)
            m.oval('Champagne',blade(a+.027,0),(.002,.007,.001),8,6,(U,D,N))


if __name__ == '__main__':
    model = CourtDress()
    import sys
    # The standalone exporter creates large acyclic buffers. Release them on process exit.
    import gc
    gc.disable()
    low_carry_pose = '--low-carry' in sys.argv
    model.carry = low_carry_pose
    model.mature = low_carry_pose or '--mature' in sys.argv
    rig(model)
    materials(model)
    model.material('Pearl','fff2da',.22,.16)
    model.material('Honey','ad642b',.52,.04)
    model.material('Flax','ffe2a4',.44,.05)
    dress(model)
    embroidery(model)
    head(model, ('1a0918','761027','ff9143'))
    hair(model)
    crown(model)
    sword(model)
    jewelwork(model)
    if model.mature:
        from grip import turn_grip, RIGHT_WRIST
        from mesh import sub
        shift = add(sub(RIGHT_WRIST,turn_grip(RIGHT_WRIST)),(-.005,-.037,.021))
        for (part,mat),(vertices,_) in model.groups.items():
            if part in ('Hands','Longsword'):
                for i,(p,n,uv,c,j,w) in enumerate(vertices):
                    if j[0] in (model.bones['Sword'],model.bones['Hand_R']):
                        vertices[i] = (add(p,shift),n,uv,c,j,w)
        hand = model.bones["Hand_R"]
        model.rest[hand] = add(model.rest[hand],(-.005,-.037,.021))
        k = model.bones['Sword']
        model.rest[k] = add(model.rest[k],shift)
    tailor(model)
    if low_carry_pose:
        from stance import low_carry
        low_carry(model)
    model.write(Path(__file__).resolve().parents[2]/'art/3d'/('lastiara_carry.glb' if low_carry_pose else 'lastiara_mature.glb' if model.mature else 'lastiara_couture.glb'))
