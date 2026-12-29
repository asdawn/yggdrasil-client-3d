"""A shared rest pose for garments, sword and skin. X<0 is the character's right."""
from math import sin, cos, pi, tau
from mesh import O, X, Y, Z, add, mul, clamp, sub, unit
from grip import RIGHT_WRIST, GRIP


def side(s):
    return '_R' if s < 0 else '_L'


def wrist(s):
    return RIGHT_WRIST if s < 0 else (.309,.946,.125)


def rig(m):
    m.bone('Root',None,O)
    m.bone('Hips','Root',(0,.927,0))
    m.bone('Spine','Hips',(0,1.071,0))
    m.bone('Chest','Spine',(0,1.205,0))
    m.bone('Neck','Chest',(0,1.414,0))
    m.bone('Head','Neck',(0,1.506,0))
    for s in (-1,1):
        b = side(s)
        m.bone('Arm'+b,'Chest',(s*.167,1.38,0))
        m.bone('Elbow'+b,'Arm'+b,(s*.241,1.134,.035))
        m.bone('Hand'+b,'Elbow'+b,wrist(s))
        m.bone('Thigh'+b,'Hips',(s*.092,.914,0))
        m.bone('Knee'+b,'Thigh'+b,(s*.098,.51,-s*.055))
        m.bone('Foot'+b,'Knee'+b,(s*.056,.118,-s*.076))
        m.bone('Lock'+b,'Head',(s*.084,1.54,.021))
    m.bone('Sword','Hand_R',GRIP)
    m.bone('Hair','Head',(0,1.508,-.094))
    m.bone('Ends','Hair',(0,1.19,-.2))
    m.bone('Train','Hips',(0,.96,-.135))
    m.bone('Hem','Hips',(0,.944,.026))
    m.bone('Ties','Chest',(0,1.331,.126))

    # The base pose is also the first and last key of the breathing loop.
    times = [4*i/24 for i in range(25)]
    def oscillate(bone,axis,angle,phase=0):
        values = []
        for t in times:
            wave = sin(tau*t/4+phase)-sin(phase)
            half = wave*angle*pi/360
            values.append((*mul(axis,sin(half)),cos(half)))
        m.motion('Idle',bone,times,'rotation',values)
    oscillate('Spine',Y,1.65)
    oscillate('Chest',X,-1.)
    oscillate('Head',Y,-3.8,.32)
    oscillate('Neck',X,1.4,-.55)
    oscillate('Arm_R',Z,-1.35,-.18)
    oscillate('Elbow_R',X,-1.6,.44)
    oscillate('Hand_R',Y,3.8)
    oscillate('Arm_L',Z,1.7,.5)
    oscillate('Hand_L',X,3.,-.43)
    oscillate('Hair',X,2.,-.35)
    oscillate('Ends',Z,5.,-.7)
    oscillate('Lock_L',Z,1.4)
    oscillate('Lock_R',Z,1.6,-.64)
    oscillate('Ties',Z,4.,-.64)
    oscillate('Train',Z,1.4,-.2)
    oscillate('Hem',Z,.65,-.2)
    base = m.nodes[m.bones['Chest']]['translation']
    m.motion('Idle','Chest',times,'translation',[add(base,(0,.005*sin(tau*t/4),0)) for t in times])


def between(a,b,high,low):
    def skin(p):
        w = clamp((p[1]-low)/(high-low))
        return [(a,w),(b,1.-w)]
    return skin


def torso(p):
    return (between('Chest','Spine',1.26,1.11) if p[1]>1.11 else between('Spine','Hips',1.11,.956))(p)


def tailor(m):
    """Fit the gown and the bind pose together. Preserve the sword and both hands."""
    def scale(y):
        t = clamp((y-1.40)/.112)
        t = t*t*(3.-2.*t)
        return .863+.137*t, .907+.093*t

    def fit(p):
        x,y,z = p
        sx,sz = scale(y)
        return (x*sx,y,z*sz)

    fixed = {}
    for s in (-1,1):
        w = wrist(s)
        fixed[m.bones['Hand'+side(s)]] = sub(fit(w),w)
    fixed[m.bones['Sword']] = fixed[m.bones['Hand_R']]
    for verts, _ in m.groups.values():
        for i,(p,n,uv,c,joints,weights) in enumerate(verts):
            if joints[0] in fixed:
                p = add(p,fixed[joints[0]])
            else:
                sx,sz = scale(p[1])
                p = fit(p)
                n = unit((n[0]/sx,n[1],n[2]/sz))
            verts[i] = (p,n,uv,c,joints,weights)
    for i,p in enumerate(m.rest):
        m.rest[i] = add(p,fixed[i]) if i in fixed else fit(p)
    for parent,node in enumerate(m.nodes):
        for child in node.get('children',[]):
            m.nodes[child]['translation'] = sub(m.rest[child],m.rest[parent])
