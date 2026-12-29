"""Blight wood elite. The two bracket caps and the hollow crown open separately."""
from math import cos, sin, pi

from rig_mesh import Rig, add


def cap(m, name, center, radius, cant, tone):
    """Rolled lip with ochre gills below it and a sunken spore cup on top."""
    x, y, z = center
    m.joint(name, 'Body', center)
    rings = [
        (.17, -.16, '815031'), (.56, -.14, 'daa948'), (.90, -.235, 'e4bb61'),
        (.99, -.186, 'f5d693'), (1., -.09, 'd69152'), (.964, -.047, 'ba5b31'),
        (.91, .078, '953320'), (.66, .267, tone), (.43, .39, '853224'),
        (.22, .441, 'c46532'), (.132, .404, '782619'), (.058, .316, '421a22'),
    ]

    def point(r, h, a):
        j = r*(1 + .06*cos(a*3+cant) + .037*sin(a*5+1.7))
        u, v = j*cos(a), -j*sin(a)
        rise = cant*u + .087*v + .053*j*sin(4*a-1.) + .015*j*cos(a*13+1.)
        return x+radius*u, y+radius*(h+rise), z+radius*v*.88

    n = 56 if name == 'Crown' else 28
    start = len(m.verts)
    rows = [(x, y+h*radius, z, r*radius, r*radius) for r,h,_ in rings]
    m.sweep(name, tone, rows, n, (0,1,0), deform=lambda i,a,p: point(*rings[i][:2], a))
    for k in range(start,len(m.verts)):
        i, j = divmod(k-start,n)
        # Alternate light and dark ribs without extra overlapping surfaces.
        light = (.49 if j%2 and i in (1,2) else 1.)*(.85+.14*m.norms[k][1])
        if 4 <= i <= 9:
            a = j*2*pi/n
            light *= .89+.14*sin(13*a+1.)+.15*cos(9*a+i*.53)+.08*sin(j*9.+i*4.)
        m.rgb[k] = tuple(light*(c/255)**2.2 for c in bytes.fromhex(rings[i][2]))

    for i in range(21 if name=='Crown' else 8):
        a = i*2.4+x+.19*sin(2*i)
        r = .43 + .44*(.5+.5*sin(i*7.843))
        b = radius*(.032+.034*(1+cos(7*a)))
        h = .39 - .535*(r-.43) - .22*max(r-.66,0.)
        m.oval(name, 'eac690' if i%3 else 'c4864c', point(r,h,a), (b,b*.73,b), 5, 2)


def fungus_king():
    m = Rig()
    m.joint('Body', None, (0,.95,0))
    m.band('Body', 'b58a58', [(0,.32,0,.29,.25),(0,.7,0,.4,.32),
           (0,1.,0,.31,.25),(-.036,1.4,0,.284,.24),(.027,1.87,.014,.35,.311),
           (.03,2.176,0,.392,.357),(0,2.55,-.02,.21,.19)], 13)
    for i in range(10):
        t = i*pi/5
        x, z = sin(t), cos(t)
        m.sweep('Body', '825039' if i%2 else 'd2ad72', [
            (x*.26,.41,z*.21,.041,.057),(x*.38,.73,z*.31,.068,.055),
            (x*.245,1.38,z*.23,.033,.036),(x*.33,1.84,z*.28,.073,.082),
            (x*.21,2.39,z*.186,.024,.027)], 6)
    for s, side in [(-1, 'R'), (1, 'L')]:
        leg = 'Leg'+side
        m.joint(leg,'Body',(s*.19,.63,0))
        m.band(leg,'785139',[(s*.34,.018,.05,.193,.206),(s*.33,.163,.029,.17,.142),
               (s*.294,.32,-.063,.121,.143),(s*.186,.58,0,.182,.185),
               (s*.153,.74,0,.124,.153)],8)
        for i in range(4):
            a = i*1.414
            m.sweep(leg, '9a6b47', [(s*.306,.282,0,.086,.09),
                    (s*(.339+.12*sin(a)),.086,.187*cos(a),.076,.1),
                    (s*(.35+.276*sin(a)),.023,.377*cos(a),.019,.012)],6)

        # A split bark mask around a pair of backlit eyes.
        m.band('Body','4b302a',[(s*.08,1.57,.273,.028,.043),(s*.147,1.86,.281,.148,.077),
               (s*.16,2.144,.264,.18,.096),(s*.115,2.304,.223,.139,.066)],8)
        m.limb('Body','amber:ffcf66',(s*.061,1.897,.359),(s*.209,1.958,.351),.039,.013,7)
        m.limb('Body','b7824a',(s*.014,1.948,.355),(s*.294,2.132,.25),.047,.094,7)
        m.limb('Body','dec57f',(s*.264,1.964,.241),(s*.421,2.348,.229),.061,.016,6)
        hand = 'Claw'+side
        shoulder = (s*.198,1.373+s*.225,0)
        m.joint(hand,'Body',shoulder)
        palm = (s*.752,.825+s*.175,.211)
        m.sweep(hand,'855039',[(*shoulder,.164,.14),(s*.465,1.372+s*.213,0,.2,.21),
                (s*.668,.978+s*.2,-.04,.114,.131),(*palm,.193,.163)],8)
        for i in range(3):
            m.sweep(hand,'bb8853',[(*palm,.079,.06),
                    (*add(palm,(s*(i-1)*.144,-.138,.106)),.061,.055),
                    (*add(palm,(s*(i-1)*.16,-.21,.326-.068*abs(i-1))),.013,.015)],6)

    cap(m,'ShelfR',(-.474,1.32,.009),.548,.17,'ac4925')
    cap(m,'ShelfL',(.524,1.745,-.072),.602,-.158,'b85025')
    cap(m,'Crown',(.012,2.487,-.049),1.02,.042,'b84125')
    # Store a tight cluster inside the cup. The release pose expands it.
    source = (0,2.842,-.048)
    m.joint('Spores','Body',source)
    for i in range(11):
        a = 2.4*i
        r = .042+.034*cos(i*4.3)
        p = add(source,(r*cos(a),-.038+.048*sin(a),r*sin(a)))
        m.oval('Spores','amber:f5cb71' if i%3 else 'eab969',p,.0072-.003*sin(a*3),4,2)
    m.save('fungus_king')


if __name__ == '__main__':
    fungus_king()
