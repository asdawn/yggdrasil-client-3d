"""Eyes are inset into the head. The brows follow the actual surface of the brow arch."""
from math import sin, pi, sqrt, atan2
from mesh import Y, clamp, mix, rgb, spline, add
from anatomy import anatomy, sculpt


def surface_z(tris,x,y):
    depth = -.1
    for a,b,c in tris:
        if not min(a[1],b[1],c[1])<=y<=max(a[1],b[1],c[1]):
            continue
        if not min(a[0],b[0],c[0])<=x<=max(a[0],b[0],c[0]):
            continue
        d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1.e-11:
            continue
        u=((b[1]-c[1])*(x-c[0])+(c[0]-b[0])*(y-c[1]))/d
        v=((c[1]-a[1])*(x-c[0])+(a[0]-c[0])*(y-c[1]))/d
        if min(u,v,1-u-v)>=-1.e-4:
            depth=max(depth,a[2]*u+b[2]*v+c[2]*(1-u-v))
    return depth


def head(m, iris_colors=None):
    m.part, m.bind='Face','Head'
    m.material('Complexion','fff7f6',.85 if m.festival else .84)
    mature = getattr(m,"mature",False)
    surface=anatomy(m)
    for s in (-1,1):
        eye(m,s,iris_colors)
        path=[]
        for i in range(24):
            t=i/23
            x=.014+.048*t
            y=(1.622 if m.festival else 1.619)+.0066*sin(2.46*t)+.0006*t-.005*t**5
            if mature:
                y -= .0022*(1-t)
            z=surface_z(surface,x,y)
            path.append((s*x,y,z+.00033,.00012+.00192*(1-t**2)*clamp(t*6+.46),.00085))
        m.tube('Brows',path,axis=Y,steps=30,sides=8)
        if not m.field:
            for i,p in enumerate(path[:-3]):
                x,y,z=p[:3]
                q=path[i+2]
                m.tube('Brows',[(x,y-.0018,z,.00015),(q[0],q[1]+.002,q[2],.00004)],axis=Y,steps=2,sides=4)


# Upper and lower tear line landmarks in the source head's decimetre coordinates.
UPPER=[(.159,6.59,1.25),(.183,6.616,1.254),(.21,6.63,1.264),(.246,6.643,1.274),
       (.284,6.65,1.277),(.322,6.649,1.272),(.354,6.644,1.265),(.379,6.636,1.253),
       (.396,6.627,1.242),(.406,6.611,1.227)]
LOWER=[(.159,6.59,1.25),(.185,6.576,1.243),(.219,6.57,1.251),(.25,6.565,1.259),
       (.284,6.562,1.264),(.324,6.563,1.261),(.355,6.569,1.248),(.375,6.58,1.237),
       (.396,6.595,1.221),(.406,6.611,1.227)]


def eye(m,s,iris_colors):
    mature = getattr(m,"mature",False)
    colors = iris_colors or ("200e16","510e23","ff8943" if m.festival else "d85532")
    def edge(path,t,offset=0):
        x,y,z=spline(path,t)
        return sculpt(s*x,y,z+offset,m.festival,mature)
    def white(u,v):
        a=edge(UPPER,u,-.013)
        b=edge(LOWER,u,-.015)
        x,y,z=mix(a,b,v)
        return x,y+.0013*(1.-v*2.),z+.0018*sin(pi*v)*sin(pi*u)
    m.patch('Ivory',32,10,white,reverse=s<0,color=lambda u,v:mix(rgb('877075'),rgb('fbebde'),min(.87,.38+v)*sin(u*pi)**.4))
    # Curved iris. The limbal ring and radial pigment bands are shaded into the surface.
    radius = .0093 if m.festival else .00725 if mature else .0084
    def iris(u,v):
        x,y,z=white(u,v)
        d=abs(x)-.0331
        h=y-1.60372
        r=sqrt(d*d+h*h)/radius
        return x,y,z+.0003+max(0,1-r*r)*.0007
    def pigment(u,v):
        x,y,z=iris(u,v)
        d=abs(x)-.0331
        h=y-1.60372
        r=sqrt(d*d+h*h)/radius
        if r>1.01:
            return mix(rgb('8d7780'),rgb('e4d4cd'),min(.96,.4+v)*sin(pi*u)**.44)
        k=clamp((r-.38)*14)*clamp((.99-r)*6)
        light=clamp(.35-h*78+.1*sin(7620*d+4131*h))
        if getattr(m, "couture", False):
            a = atan2(h,d)
            light = clamp(light+.14*sin(93*a+5*r)+.1*sin(157*a-8*r)+.13*sin(34*a+r))
        return mix(rgb(colors[0]),mix(rgb(colors[1]),rgb(colors[2]),light),k)
    m.patch('Ivory',62,24,iris,reverse=s<0,color=pigment)
    for u,v,r in [(.445-.063*s,.33,.00147 if m.festival else .00105),(.445+.08*s,.758,.00044)]:
        m.oval('Ivory',add(iris(u,v),(0,0,.00016)),(r,r,.00044),9,5)
    for high,line in [(True,UPPER),(False,LOWER)]:
        points=[]
        for i in range(21):
            t=i/20
            x,y,z=edge(line,t,.004)
            r=(.00092+.00094*t if m.festival else .00076+.00057*t) if high else .00032
            points.append((x,y+(.00015 if high else 0.),z,r*clamp(3*t+.16)))
        if high:
            x,y,z=points[-1][:3]
            points.extend([(x+.002*s,y+.0017,z-.001,.00087),(x+.006*s,y+.004,z-.004,.0001)])
        m.tube('Lashes' if high else 'Lips',points,axis=Y,sides=6,steps=30)
    count=13 if m.field else 32
    for j in range(count):
        u=.13+.84*j/count
        x,y,z=edge(UPPER,u,.004)
        length=.003+.004*u+.0007*sin(j*7.3)
        m.tube('Lashes',[(x,y,z,.00046),(x+s*.38*length,y+.14*length,z+.61*length,.00028),
                          (x+s*.7*length,y+.63*length,z+.85*length,.00005)],sides=4,steps=5)
