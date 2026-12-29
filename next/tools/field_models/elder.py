"""A hollow tree with one living crown and a dead, sweeping limb."""
from math import sin, cos, pi
from random import Random
from rig_mesh import Rig, add, sub, mul, unit, cross


def branch(m, bone, path, tone='886044', n=8, vertical=False):
    """Keep the bark furrows continuous across bends and flared roots."""
    start = len(m.verts)
    def groove(i,a,p):
        variation = 1+.084*sin(3*a+i*.42)+.048*cos(5*a+.09*i)
        core = path[i][:3]
        return add(core,mul(sub(p,core),variation))
    m.sweep(bone,tone,[(*p,p[3]) for p in path],n,(0,1,0) if vertical else None,deform=groove)
    for k in range(start,len(m.rgb)):
        i,j = divmod(k-start,n)
        intensity = .88+.27*sin(5.7*j+.2*i)+.33*cos(3.5*j)
        m.rgb[k] = mul(m.rgb[k],intensity)
    if n>=10:
        # Grow buttresses along existing vertices. Taper both ends into the
        # host limb so the ridges follow its bends even in a full swing.
        for j in range(0,n,2):
            rows = []
            for i,p in enumerate(path):
                tip = i in (0,len(path)-1)
                v = m.verts[start+i*n+j]
                center = add(p[:3],mul(sub(v,p[:3]),.89 if tip else .98))
                width = p[3]*(.091 if tip else .206+.053*sin(j+i))
                rows.append((*center,width,width*.77))
            m.sweep(bone,['be9056','583829','976434','79462a'][j//2%4],rows,5)


def leaf(m, bone, p, a, size, lift, tint):
    """Two-sided folded blade with a raised vein down its centre."""
    end = add(p,(size*cos(a),size*lift,size*sin(a)))
    ctr = add(mul(add(p,end),.5),(0,.17*size,0))
    edge = (size*.27*sin(a),0,-size*.27*cos(a))
    mid = add(ctr,(0,-size*.125,0))
    points = [p, add(mid,edge), end, sub(mid,edge), ctr]
    faces = m.parts['matte']
    b = m.joints[bone][0]
    rgb = tuple((c/255)**2.2 for c in bytes.fromhex(tint))
    normal = unit(cross(edge,sub(end,p)))
    for side in [1,-1]:
        start = len(m.verts)
        for j,v in enumerate(points):
            m.verts.append(v)
            m.bones.append((b,0,0,0))
            m.weights.append((1.,0.,0.,0.))
            m.norms.append(mul(normal,side))
            m.rgb.append(mul(rgb,[.38,.86,1.,.63,.95][j]))
        for j in range(4):
            faces.append((start+j,start+(j+side)%4,start+4))


def foliage(m, bone, base, width, rand):
    # Branches share one autumn palette. The shaded interior closes gaps
    # between fans without alpha cards or an extra material.
    x,y,z = base
    rr = rand.uniform
    m.band(bone,'854321',[(x,y+h*width,z,w*width,w*.82*width)
           for h,w in [(-.35,.21),(-.12,.67),(.106,.69),(.217,.37),(.335,.12)]],9)
    for i in range(20):
        a = i*2.4+rr(-.27,.27)
        r = rr(.035,.19) if i<6 else rr(.28,.641)
        root = add(base,(width*r*cos(a),width*(.316-.44*r),width*r*.76*sin(a)))
        for off in (-.52,0.,.52):
            tint = rand.choice(['ad4c22','c67e28','df9e32','d7ad48','8d3820','d77623'])
            leaf(m,bone,root,a+off,width*rr(.37,.71),rr(-.06,.48) if i<6 else rr(-.33,.4),tint)


def heart(m):
    # The trunk bends round the central hollow. A dark inner wall and three
    # ridges of resin remain visible between the two twisting halves.
    m.band('Body','362322',[(.018,.82,.069,.14,.142),(.02,1.4,.045,.255,.172),
           (.05,2.,.038,.238,.134),(.109,2.28,0,.201,.179)],10)
    for side in [-1,1]:
        branch(m,'Body',[(0,.83,0,.24),(.246*side,1.28,.094,.155),
               (.339*side,1.69,.113,.153),(.149*side+.032,2.098,.084,.182),
               (.146,2.494,0,.151)],'895b39',10,True)
        branch(m,'Body',[(side*.12,.666,.248,.05),(side*.22,1.206,.171,.083),
               (side*.298,1.553,.246,.049),(side*.283,1.814,.233,.043),
               (side*.08,2.182,.146,.026)],'c18e50',6,True)
        m.limb('Body','amber:f6be48',(side*.067,2.157,.322),(side*.243,2.222,.251),.034,.017,7)
        branch(m,'Body',[(side*.017,2.188,.322,.05),(side*.292,2.348,.25,.108),
               (side*.516,2.42,.089,.038),(side*.602,2.687,.114,.011)],'bb8750',7)
    m.oval('Body','c8681c',(0,1.589,.206),(.144,.285,.106),8,5)
    m.band('Body','amber:dd8021',[(0,1.41,.287,.013,.015),(-.032,1.609,.293,.04,.043),
           (.018,1.737,.28,.024,.032),(.015,1.826,.228,.009,.011)],7)
    for i in [-1,0,1]:
        h = 1.14+.148*i
        m.band('Body','bf6a21',[(.064*i,h,.279,.017,.019),(.064*i,h+.048,.28,.038,.029),
               (.047*i,h+.191,.276,.015,.014),(.048*i,1.532,.26,.04,.033)],6)


def elder_tree():
    m = Rig()
    rand = Random(702)
    m.joint('Body',None,(0,1.,0))
    branch(m,'Body',[(0,.403,0,.316),(-.026,.656,0,.49),
           (0,.993,0,.356),(.011,1.17,.042,.197)],n=14,vertical=True)
    heart(m)
    for s,side in [(-1,'R'),(1,'L')]:
        joint = 'Leg'+side
        m.joint(joint,'Body',(s*.246,.664,0))
        branch(m,joint,[(s*.386,.044,.041,.255),(s*.324,.288,.02,.22),
               (s*.308,.501,-.076,.182),(s*.23,.781,0,.21)],n=10,vertical=True)
        for j in range(6):
            a = j*pi/3+.318
            x,z = sin(a),cos(a)
            branch(m,joint,[(s*.31,.53,0,.089),(s*.344+.13*x,.296,.113*z,.139),
                   (s*.368+.27*x,.079,.322*z,.083),
                   (s*.388+.33*x,.049,.481*z,.043),
                   (s*.431+.397*x,.013,.565*z,.009)],rand.choice(['704837','896141','a6794b']),6)

    # Dead hand sweeps from -X across +Z. Its thin branch tips are decorative.
    m.joint('Sweep','Body',(-.232,1.89,.019))
    branch(m,'Sweep',[(-.213,1.914,.019,.233),(-.613,1.733,-.042,.253),
           (-.859,1.249,-.086,.182),(-1.196,1.088,.227,.177),
           (-1.332,1.015,.449,.125)],'79513c',11)
    branch(m,'Sweep',[(-.601,1.715,0,.121),(-.866,1.891,-.007,.095),
           (-.967,2.167,.021,.048),(-1.1,2.309,.007,.015)],'926441',7)
    branch(m,'Sweep',[(-.979,1.14,-.071,.11),(-1.292,1.318,-.063,.085),
           (-1.372,1.617,-.168,.017)],'926441',6)
    for i in range(4):
        branch(m,'Sweep',[(-1.236,1.077,.296,.126),(-1.48,1.368-i*.212,.393,.086),
               (-1.57+.068*i,1.469-i*.267,.673-.06*i,.068),
               (-1.51+.102*i,1.588-i*.269,.846-.079*i,.016)],'ab804f',7)
    m.joint('Brace','Body',(.271,1.962,0))
    branch(m,'Brace',[(.268,1.959,0,.231),(.676,1.769,0,.242),
           (.751,1.265,-.12,.157),(.85,.837,.192,.17)],n=11)
    for i in range(3):
        branch(m,'Brace',[(.85,.919,.169,.089),(.745+.127*i,.641,.323,.072),
               (.647+.16*i,.544,.55,.017)],'a47446',7)
    for j,point in [('Sweep',(-.67,1.864,.062)),('Brace',(.583,1.956,.032))]:
        for k in range(8):
            a = k*2.4
            leaf(m,j,point,a,.22+.114*cos(4*a),.16+.326*sin(3*a),'8d9a48' if k%2 else '798038')

    m.joint('Canopy','Body',(.053,2.149,-.068))
    branch(m,'Canopy',[(.033,2.084,0,.314),(.044,2.446,-.058,.357),(.193,2.716,-.07,.228),
           (.247,3.019,-.041,.148),(.594,3.414,.093,.064)],'815736',12)
    for x,y,z,r in [(.06,3.446,.042,.47),(.452,3.504,-.152,.481),
            (.729,3.378,.153,.536),(1.136,3.133,.08,.388),(.384,3.097,.456,.362),
            (.727,3.131,-.351,.415),(-.203,3.22,-.243,.327)]:
        branch(m,'Canopy',[(.143,2.597,-.06,.139),(.136+x*.56,y-.379,z*.654,.082),
               (x,y,z,.031)],'765031',7)
        foliage(m,'Canopy',(x,y,z),r,rand)
    branch(m,'Canopy',[(.04,2.41,-.044,.151),(-.394,2.72,-.111,.105),
           (-.766,2.823,-.154,.076),(-.997,3.133,.001,.021)],'966841',7)
    branch(m,'Canopy',[(-.426,2.707,-.111,.066),(-.453,2.937,-.138,.046),
           (-.698,3.174,-.164,.009)],'b9864a',6)
    m.save('elder_tree')


if __name__ == '__main__':
    elder_tree()
