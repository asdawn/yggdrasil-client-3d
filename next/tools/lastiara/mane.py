"""Hair shell with combed layers of tapered, UV-aligned ribbons and loose flyaways."""
from math import sin, cos, tau, pi, sqrt
from random import Random
from mesh import add, mul, sub, unit, cross, Z, spline, clamp
from rig import between, side


def card(m,keys,seed,tone=1.,normal=Z,outer=True,steps=28):
    # Parallel the width to the hairline while following the curved scalp.
    # Sample the path continuously, even when building the lower resolution mesh.
    frames={}
    def ribbon(u,t):
        if t not in frames:
            p=spline(keys,t)
            tangent=unit(sub(spline(keys,min(1,t+.002))[:3],spline(keys,max(0,t-.002))[:3]))
            out=normal(t) if callable(normal) else normal
            right=unit(cross(out,tangent))
            n=unit(cross(tangent,right))
            frames[t]=(p,right,n)
        p,right,n=frames[t]
        a=2*u-1
        width=max(.00009,p[3])
        lift=width*(.245*(1.-a*a)+.032*sin(a*6+seed+t*3)+a*.26*sin(6*t+seed))
        return add(p[:3],add(mul(right,width*a),mul(n,lift)))
    def shade(u,t):
        # Darker roots, occlusion under neighbouring locks and warm tips.
        k=tone*(.71+.27*clamp(t*6.)+.09*sin(pi*t*2.8+seed*.12))*(.95+.05*sin(u*pi))
        return (k,k*.955,k*.88)
    width=6 if outer else 10
    m.patch('Filaments' if outer else 'Hair',width,steps,ribbon,uv=lambda u,t:(u,t),
            color=shade)


def hair(m):
    m.part,m.bind='Hair','Head'
    rng=Random(216)
    def scalp(u,v):
        a=tau*u
        a2=1.808-.731*cos(a)+.08*cos(3*a)
        b=v*a2+.002
        r=.003*sin(17*a-.75*v)*v
        return ((.094+r)*sin(b)*sin(a),1.609+.133*cos(b),.012+(.117+r)*sin(b)*cos(a))
    m.patch('Hair',88,25,scalp,uv=lambda u,v:(u*8,v),close=True,
            color=lambda u,v:(.75,.69,.59))
    # From the asymmetric part across the temples. Broken ends frame the cheek.
    for s in (-1,1):
        def mirror(row):
            return [(s*x,y,z,w) for x,y,z,w in row]
        for i in range(10):
            a=i/9.
            p=mirror([(-.013*s,1.688+.049*a,.103-.105*a,.009),
                      (.016,1.699+.04*a,.108-.098*a,.017),
                      (.051+.011*a,1.689+.03*a,.099-.111*a,.023),
                      (.079+.019*a,1.66+.005*a,.082-.11*a,.026),
                      (.086+.017*a,1.625-.02*a,.04-.086*a,.027),
                      (.095,1.579-.05*a,.0-.078*a,.016),
                      (.114,1.52-.065*a,-.046-.06*a,.0002)])
            card(m,p,i+3,.92+.08*cos(i*3),lambda t:unit((s*t,1-t,.67-.5*a)),i%3!=1,22)
        m.bind=between('Head','Lock'+side(s),1.55,1.46)
        for i in range(5):
            a=i/4
            p=mirror([(-.014*s+.006*a,1.684+.023*a,.104,.006),
                      (.017,1.685+.013*a,.115,.013),
                      (.048+.006*a,1.67+.015*a,.116,.017),
                      (.066+.014*a,1.638+.01*a,.095,.013),
                      (.075+.014*a,1.59,.082-.017*a,.009),
                      (.084+.01*a,1.539,.084-.012*a,.009),
                      (.105+.006*a,1.46,.102-.025*a,.014),
                      (.101+.026*a,1.391,.122-.016*a,.009),
                      (.08+.028*a,1.325,.157-.031*a,.006),
                      (.108+.019*a,1.23+.07*a+s*.029,.157-.023*a,.0001)])
            card(m,p,i+1,1.02+.09*sin(i*9),lambda t:unit((s*.25,.5-t*.5,1)),i!=2,40)
        # Slim, separate S-curves slide in front of the heavier layer.
        for i in range(5 if not m.field else 2):
            a=i*.25
            p=mirror([(-.012*s,1.688,.113,.001),(.031,1.666+.012*a,.123,.006),
                      (.057-.009*a,1.649,.118,.006),(.068+.01*a,1.602,.102,.003),
                      (.067+.014*a,1.559,.091,.0036),(.072+.01*a,1.512,.11,.002),
                      (.094+.022*a,1.446-.042*a,.122,.00007)])
            card(m,p,i+2,1.+.12*sin(i),Z,True,28)
        m.bind='Head'
    # Thin off-centre fringe swept under the circlet.
    for i in range(7 if not m.field else 4):
        f=i/6
        card(m,[(-.026,1.705,.099,.004),(-.018,1.68,.118,.012),
                (.004,1.653+.012*f,.126,.01),(.03+.01*f,1.642+.012*f,.124,.008),
                (.057,1.627+.014*f,.107,.004),(.063+.009*f,1.596+.012*f,.097,.00015)],
             i,.94+.14*f,Z,True,28)
    if not m.festival:
        # Light wisps from the parting leave both irises visible as the head lifts.
        for s in (-1,1):
            for i in range(5):
                u=i/4
                p=[(-.012*s,1.685,.109,.004),
                   (s*(.003+.018*u),1.658,.13,.009),
                   (s*(.016+.022*u),1.638+.011*u+.004*s,.129,.008),
                   (s*(.038+.014*u),1.626+.012*u+.004*s,.124,.004),
                   (s*(.055+.005*u),1.620+.013*u,.111,.0001)]
                card(m,p,i+2,.94+.10*u,Z,True,23)
            for i in range(3):
                m.tube('Sunlight',[(s*.022,1.67,.124,.00038),
                       (s*(.048+i*.005),1.636,.12,.0006),
                       (s*(.069+i*.003),1.59,.093,.00045),
                       (s*(.068+i*.006),1.538,.101,.00026),
                       (s*(.055+i*.007),1.48,.115,.00006)],sides=5,steps=28)
    def weights(p):
        if p[1]>1.32:
            return between('Head','Hair',1.56,1.409)(p)
        return between('Hair','Ends',1.29,1.07)(p)
    m.bind=weights
    # Overlapping internal mantle and a continuous outside surface of loose waves.
    def fall(u,v):
        a=(u-.5)*2
        f=abs(a)
        w=.075+.181*v+.018*sin(12*v+3*a)
        h=.962-.15*f*f+.052*sin(a*7.)
        x=a*w+.074*v*v+.026*sin(11*v+1.9*a)*v
        y=1.641-v*h
        z=.007-.12*sqrt(1.025-.8*a*a)-.28*v**1.3+.088*f*v+.022*sin(a*15+v*6)*v
        return (x,y,z)
    m.patch('Hair',82,36,fall,reverse=True,uv=lambda u,v:(7.*u,v),
            color=lambda u,v:(.69,.6,.46))
    for layer in range(3):
        count=(10 if m.field else 15) + layer*2
        for i in range(count):
            a=2*i/(count-1)-1.
            f=abs(a)
            phase=rng.uniform(-.85,.85)
            front = layer==0
            path=[]
            for j in range(11):
                t=j/10
                x,y,z=fall((a+1)/2,t)
                w=(.029+.03*t)*(1.04-.25*layer)
                w*=clamp((1.-t)*4)*clamp(.55+t*2)
                x+=(.019*phase+.025*sin(14*t+a*2+phase*2))*t
                y+=t*t*(.086*phase-.036+.105*(layer-1)*.4)
                z+=(.034 if front else -.017*layer)+.015*sin(16*t+phase+a*4)
                if j == 0:
                    x,y,z,w=.037*a,1.72+.016*(1-f*f),-.021,.009
                if j == 1:
                    x,y,z,w=.064*a,1.682-.016*f,-.09+.044*f*f,.025
                path.append((x,y,z,w+.0002))
            card(m,path,i,.76+layer*.095+rng.uniform(-.063,.063),
                 lambda t:unit((a*.65,.85*clamp(1-5*t),1 if front else -1)),layer==2,34)
    # Wind opens the silhouette on the right. Mix thick, medium and fine sections.
    for s in (-1,1):
        amount=9 if m.field else 17
        for i in range(amount):
            a=i/(amount-1)
            amp=.15+.241*a
            end=rng.uniform(.61,.91)+.116*a
            w=rng.uniform(.008,.023) if i%3 else .004
            sway=.047*cos(i*2.41)
            p=[(.082*s,1.654,-.002,.012),(.097*s,1.563,-.041,.017),
               (s*(.112+.05*a),1.445,-.092,.021),
               (s*(.151+.087*a)+.003,1.32-.06*a,-.139,w*1.46),
               (s*amp*.85+.059,1.137+sway,-.214,w*1.28),
               (s*amp+.063,1.016+sway,-.292,w),
               (s*amp+.048,end+.059,-.305,w*.59),
               (s*(amp-.038)+.067,end,-.312,.0001)]
            card(m,p,i,rng.uniform(.86,1.13),unit((s*.49,0,1)),True,32)
        # Single escaped hairs are modelled separately to hold up in profile.
        for i in range(4 if m.field else 13):
            a=rng.uniform(0,1)
            w=.00036+rng.random()*.00042
            base=.158+.135*a
            m.tube('Sunlight',[(s*.069,1.685,.062,w), (s*(.102+.018*a),1.582,.012,w),
                 (s*(.123+.018*a),1.486,-.03,w),(s*base,1.271,-.17,w*.86),
                 (s*(base+.099)+.089,1.049+.083*a,-.247,w*.62),
                 (s*base+.135,.818-.098*a,-.312,.00005)],sides=4,steps=32)
