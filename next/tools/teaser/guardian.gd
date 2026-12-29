extends "res://sets.gd"

const HOME=Vector3(0,5.21,-7.36)
var bronze
var lava
var iris
var glare
var chest
var heraldry
var bodies=[]
var palms=[]
var waves=[]
var hit_light
var target
var echo
var flare_mat

# A plate has a tapered octagonal perimeter, a ridge and a bevel.
func plate(parent,at,scale_,mat,angles=O,split=true):
    var st=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.set_smooth_group(-1)
    var h=[Vector3(.67,1.,.0),Vector3(1.,.49,0),Vector3(.88,-.68,0),Vector3(.27,-1.,0),Vector3(-.35,-1.,0),Vector3(-.96,-.53,0),Vector3(-1.,.5,0),Vector3(-.6,1.,0)]
    for i in 8:
        var a=h[i]*.5
        var b=h[(i+1)%8]*.5
        var u=a*.71+Z*.34
        var w=b*.71+Z*.34
        var p=a*.86-Z*.43
        var q=b*.86-Z*.43
        for vtx in [p,q,b,b,a,p,a,b,w,w,u,a,u,w,Vector3(.012,.058,.5),q,p,-Z*.5]:
            st.add_vertex(vtx*scale_)
    st.generate_normals()
    var mesh=piece(parent,st.commit(),at,mat)
    mesh.rotation=angles
    if split:
        var dir=(mesh.global_position-HOME+Vector3(r(-1.,1.),r(-.5,2.),r(-1.,1.))).normalized()
        bodies.append([mesh,at,angles,mesh.global_basis.inverse()*dir*r(2.,7.),Vector3(r(-4.,4.),r(-4.,4.),r(-4.,4.))])
    return mesh

func guardian():
    bronze=weathered("9c5936",.8,2.)
    lava=paint("fa410b",0.,1.,3.8)
    giant=grp(self,HOME)
    chest=grp(giant)
    skull=grp(chest,Vector3(0,1.73,.84))
    plate(chest,Vector3(0,-.5,0),Vector3(4.11,3.29,2.25),charcoal)
    plate(chest,Vector3(0,-2.04,0),Vector3(2.66,1.29,1.74),rubble)
    for i in 3:
        plate(chest,Vector3(0,-1.05-i*.54,.85),Vector3(2.11-.26*i,.69,.81),charcoal)
    plate(chest,Vector3(0,-2.66,0),Vector3(3.07,1.18,1.85),charcoal)
    plate(skull,-Z*.08,Vector3(2.04,2.32,1.98),charcoal)
    plate(skull,Vector3(0,-.18,.73),Vector3(1.36,1.56,.79),night)
    for s in [-1.,1.]:
        var side=grp(chest)
        side.scale.x=s
        for i in 3:
            plate(side,Vector3(1.29,-.55+i*.47,.9),Vector3(1.88,.674,.685),rubble if i==2 else charcoal,Vector3(.05,.23,.49-.095*i))
            rod(side,Vector3(.31,-1.27+i*.54,1.1),Vector3(2.,-.47+i*.4,.77),.033,lava)
        plate(side,Vector3(1.14,-2.95,.5),Vector3(1.,1.97,1.13),rubble,Vector3(-.2,.21,.36))
        plate(side,Vector3(1.27,-3.54,.18),Vector3(1.28,1.87,1.5),charcoal,Vector3(-.25,0,.25))
        plate(side,Vector3(1.53,-4.64,.41),Vector3(1.52,1.6,1.53),rubble,Vector3(.21,.14,.2))
        plate(side,Vector3(1.54,-5.16,.98),Vector3(1.64,1.,2.18),charcoal)
        for i in 4:
            var a=Vector3(1.71+i*.47,.95+.39*sin(i*1.09),-.09)
            var b=a+Vector3(.27+i*.23,1.12+.52*cos(i),-.46)
            rod(side,a,b,.44,charcoal,.0,5)
            rod(side,a.lerp(b,.25),a.lerp(b,.37),.358,bronze,.331,5)
        plate(side,Vector3(2.39,.69,.16),Vector3(2.45,1.76,2.52),rubble,Vector3(.29,.2,.16))
        plate(side,Vector3(2.56,.49,1.),Vector3(2.34,1.3,1.48),charcoal,Vector3(.14,.29,.16))
        for j in 3:
            var a=Vector3(1.72+.39*j,.6,1.54)
            rod(side,a,a+Vector3(.42,.28,-.017),.031,fire,.022,6)
        var arm=grp(chest,Vector3(s*2.65,.31,0))
        var elbow=grp(arm,Vector3(s*.46,-1.87,0.))
        var palm=grp(elbow,Vector3(-s*.42,-1.9,0))
        plate(arm,Vector3(.25*s,-.97,0),Vector3(1.3,2.1,1.34),charcoal)
        plate(elbow,Vector3(0,-.34,0),Vector3(1.68,1.79,1.67),rubble)
        for j in 3:
            var center=Vector3(-s*.14*j,-.3-.58*j,0)
            plate(elbow,center,Vector3(1.85-.21*j,1.1,1.83-.15*j),charcoal,Vector3(0.,.2,.12))
            hoop(elbow,center-Y*.2,.91-j*.09,.056,bronze,Y,12)
            hoop(elbow,center-Y*.29,.88-j*.09,.024,lava,Y,12)
        plate(palm,O,Vector3(1.61,1.31,1.45),charcoal)
        for j in 4:
            var w=grp(palm,Vector3((j-1.5)*.362,-.36,.41))
            plate(w,-Y*.219,Vector3(.38,.87,.64),rubble)
            plate(w,Vector3(0,-.55,-.264),Vector3(.35,.396,.839),charcoal)
            palms.append(w)
        plate(palm,Vector3(-s*.6,-.32,.6),Vector3(.52,.92,.54),rubble,Vector3(.63,.1,-.39*s))
        fists.append([arm,elbow,palm])
        # Swept horns curve up from the temples.
        var mask=grp(skull)
        mask.scale.x=s
        var arc=[Vector3(.69,.24,0),Vector3(1.35,.48,.15),Vector3(1.76,1.,.23),Vector3(2.07,1.71,.12),Vector3(2.19,2.33,-.4)]
        for i in 4:
            var a=arc[i]
            var b=arc[i+1]
            var w=.48-i*.12
            rod(mask,a,b,w,charcoal,w-.12,7)
            rod(mask,a,a.lerp(b,.18),w+.027,bronze,w+.008,7)
            rod(mask,a.lerp(b,.23),a.lerp(b,.29),w-.008,lava,w-.018,7)
        for i in 3:
            var x=.19+.25*i
            rod(mask,Vector3(x,.58,.433-.092*i),Vector3(x*1.43,1.89-.23*i,.03),.292,rubble,.015,5)
        plate(mask,Vector3(.58,.326,.91),Vector3(1.24,.52,.684),bronze,Vector3(.22,.41,.37))
        plate(mask,Vector3(.614,.491,.848),Vector3(1.11,.613,.61),charcoal,Vector3(.21,.41,.37))
        plate(mask,Vector3(.66,-.45,.84),Vector3(.72,1.38,.698),rubble,Vector3(.13,.32,-.34))
        for i in 3:
            plate(mask,Vector3(.163+.113*i,-.46,.994),Vector3(.117,1.44-.27*i,.36),bronze if i==2 else charcoal,Vector3(.17,.08,-.129))
        for i in 3:
            rod(mask,Vector3(.59+i*.061,-.71+i*.18,1.083),Vector3(.821+i*.062,-.56+i*.18,1.084),.021,lava)
    plate(skull,Vector3(0,.7,.67),Vector3(.69,1.38,.92),charcoal)
    plate(skull,Vector3(0,.41,1.04),Vector3(.274,1.33,.419),bronze)
    core=grp(chest,Vector3(0,0,1.26))
    for rad in [.69,.81,1.01]:
        hoop(core,O,rad,.064 if rad<1. else .106,bronze,Z,12)
    orb(core,O,Vector3(.65,.65,.15),lava)
    sigil(core,3,Z*.177,.924,hot)
    for i in 12:
        var pivot=grp(core)
        pivot.rotation.z=i*TAU/12.
        plate(pivot,Y*.861,Vector3(.38,.39,.31),charcoal)
    iris=grp(skull,Vector3(0,.008,1.126))
    for s in [-1.,1.]:
        var eye=grp(iris,Vector3(s*.453,0,-.032))
        eye.rotation=Vector3(-.061,s*.31,s*.33)
        orb(eye,O,Vector3(.35,.103,.11),fire)
        orb(eye,Z*.034,Vector3(.26,.064,.11),hot)
        eyes.append(eye)
    glare=omni(skull,Vector3(.22,.01,1.5),"ff480d",.0,2.28)
    torch=omni(chest,Vector3(.06,.1,2.07),"ff5c23",1.6,4.3)
    heraldry=grp(chest,Vector3(0,2.14,-1.58))
    for radius in [2.64,2.71,3.17,3.29]:
        hoop(heraldry,O,radius,.032,bronze if radius>2.69 else fire,Z,96)
    for j in 24:
        var rot=grp(heraldry)
        rot.rotation.z=j*TAU/24.
        sigil(rot,j,Y*2.947,.43,lava)
        rod(rot,Y*3.27,Y*(3.74 if j%3 else 4.42),.12,bronze,.0,4)

func arena():
    hills(1.16)
    plaza(7,19)
    line_of_ruins(7,6.6,9.,3.5)
    altar(world,Vector3(0,.102,-.77),2.7)
    for i in 42:
        var s=signf(r(-1.,1.))
        var p=Vector3(s*r(7.,26.),-.2,r(-31.,1.))
        var piece_=column_at(p,r(4.,16.))
        piece_.rotation.z=r(-.48,.46)
    for i in 119:
        var a=TAU*i/119.
        var p=Vector3(sin(a)*r(4.3,8.),r(-.1,9.),-6.+cos(a)*r(3.,6.))
        var nn=box(world,p,Vector3.ONE*r(.04,.33),rubble)
        shards.append([nn,p,r(.37,.99)])
    dust(Vector3(0,5,-2.),Vector3(12,8,9),948,.06,fire,2.7)
    dust(Vector3(0,2.,-2.),Vector3(6,4,4),260,.041,dustgold,2.1)
    if shot in [3,4,6,7,10]:guardian()
    if shot in [3,7,8,9,10]:
        hero=actor("h",BLADE)
        hero.rotation.y=PI-.06
        hero.position=Vector3(0,.11,.12)
    if shot in [6,7,10]:
        for i in 215:
            var rock=i%3==0
            var s=pow(r(.16,1.),2.)
            var n=box(self,O,Vector3.ONE if rock else Vector3(.09,2.42,.09),rubble if rock else (aether if shot==10 else hot))
            var dir=Vector3(r(-1.,1.),r(-.56,1.36),r(-.34,.97)).normalized()
            if shot==7:dir.y=abs(dir.y)*1.3
            fragments.append([n,dir*r(2.8,14.),s*(.53 if rock else .176),r(.42,1.12),rock])
        for k in 3:
            waves.append(hoop(self,O,1.,.008 if k==0 else .003,aether if shot==10 else dustgold,Y if shot==7 else Z,120))
        hit_light=omni(self,O,JADE if shot==10 else "ff5e1d",.01,9.3)

func explode(point,t):
    for i in fragments.size():
        var spec=fragments[i]
        var n=spec[0]
        var age=t/spec[3]-.06*sin(i*.39)
        n.visible=age>0. and age<1.
        if not n.visible:continue
        n.position=point+spec[1]*t-Y*8.*t*t
        n.scale=Vector3.ONE*(spec[2]*(1.-ramp(.35,1.,age)))
        if spec[4]:n.rotation=Vector3(i+t*5.,i*.436-t*6.,t*2.978)
        else:n.quaternion=Quaternion(Y,(spec[1]-Y*16.*t).normalized())
    for j in waves.size():
        var n=waves[j]
        var age=t-.051*j
        n.visible=age>0. and age<.55
        if n.visible:
            n.position=point
            n.scale=Vector3.ONE*maxf(.01,10.*pow(age,.67))
            n.mesh.inner_radius=1.-.012*(1.-age/.55)
            n.mesh.outer_radius=1.+.012*(1.-age/.55)
    var kick=exp(-abs(t)*7.)
    hit_light.position=point
    hit_light.light_energy=kick*78.
    flash=kick*.58
    shake=.19*kick

func rise(t,u):
    for i in shards.size():
        var k=shards[i]
        var n=k[0]
        var f=t*k[2]
        n.position=k[1]+Vector3(.38*sin(f*2.+i),f*1.18,cos(f*1.3+i))
        n.rotation=Vector3(f*3.+i,i*f*.061,i*6.1+f*1.3)
    if not giant:return
    var awake=1.
    var lift=1.
    if shot==3:
        lift=ramp(.09,.96,u)
        awake=.0
    if shot==4:awake=ramp(.316,.56,u)
    giant.position=HOME
    giant.position.y=HOME.y-4.6*(1.-lift)+.063*cos(t*2.)
    chest.rotation=Vector3(.19-.21*lift,-.103*sin(t*1.84),.02*sin(t*3.))
    skull.rotation=Vector3(-.5+.32*lift+.159*awake,-.07+.097*sin(t*1.683),-.046*sin(t*2.64))
    for eye in eyes:eye.scale.y=.004+.986*awake
    glare.light_energy=awake*(2.18+.16*sin(t*14.))
    heraldry.rotation.z=t*.07
    for j in 2:
        var sign_=j*2.-1.
        fists[j][0].rotation=Vector3(-.37-.31*(1.-lift),.18*sign_,sign_*(.14+.09*cos(t*2.61+j)))
        fists[j][1].rotation=Vector3(-.45-.129*sin(t*1.55+j),.21*sign_,-sign_*.28)
    match shot:
        3:
            turn(pose("h",t),"Head",Vector3(-11.-10.*u,0,0))
            view(Vector3(1.76-1.3*u,1.6-.93*u,4.57+.5*u),Vector3(-.12,2.36+2.22*lift,-5.8),48.+u*5.,-1.,.021,16.)
            shake=.03*sin(lift*PI)
            roll=-.072+.099*u
        4:
            var p=skull.global_transform*Vector3(.305,.03,1.11)
            var hot_=exp(-abs(t-1.05)*7.)
            shake=.034*hot_
            flash=.122*hot_
            view(p+Vector3(1.97-1.49*u,.16-.38*u,2.44-1.05*u),p,38.-u*12.,-1.,.127,1.39)
            roll=-.22+.17*u
        6:
            var point=core.global_position+Z*.37
            var dt=t-1.053
            var pos=point+Vector3(-1.84,-3.1,13.63)*clampf(-dt,.0,1.2)
            var dir=(Vector3(1.84,3.1,-13.63)).normalized()
            arrow.position=pos-dir*.885
            arrow.quaternion=Quaternion(X,dir)
            arrow.visible=dt<.05
            var back=Vector3(-.63+.24*u,.32+.11*u,1.31)
            view(pos+back+Z*(1.4*ramp(.57,1.,u)),pos+dir*.81,34.+u*12.,-1.,.075,2.48)
            roll=.31-.53*u
            chest.rotation.x+=.13*ramp(0.,.27,dt)
            explode(point,dt)
        7:
            var windup=ramp(.0,.43,u)
            var impact=ramp(.457,.723,u)
            var dt=t-2.115
            var hand=fists[0]
            skull.rotation.x=-.3+.5*windup-.58*impact
            chest.rotation.x=.04+.246*windup-.733*impact
            chest.rotation.y=-.196+.76*impact
            giant.position+=Vector3(.02,-1.37*impact,1.88*ramp(.23,.68,u))
            hand[0].rotation=Vector3(-1.21-1.34*windup+2.11*impact,.0,.16)
            hand[1].rotation=Vector3(-.74+.26*impact,.21,-.25)
            fists[1][0].rotation.z=.45+.49*impact
            var pt=Vector3(-1.61,.37,-1.35)
            giant.position+=(pt+Y*.77-hand[2].global_position)*ramp(.536,.718,u)
            var evade=ramp(.497,.784,u)
            hero.position=Vector3(.03+1.67*evade,.11,.34+.36*evade)
            var leap=sin(PI*evade)
            hero.position.y+=leap*.37
            var rig=pose("h",t)
            turn(rig,"ThighL",Vector3(-29.*leap,0,24.*leap))
            turn(rig,"ThighR",Vector3(14.*leap,0,-19.*leap))
            turn(rig,"CalfL",Vector3(47.*leap,0.,0.))
            turn(rig,"CalfR",Vector3(14.*leap,0.,0.))
            turn(rig,"Spine",Vector3(3.+24.*evade,4.,-8.*evade))
            turn(rig,"ArmL",Vector3(-20.,-4.,22.))
            turn(rig,"Mantle",Vector3(18.*evade,-24.*impact,4.))
            view(Vector3(3.12-1.71*u,1.62-.873*u,3.05+u*1.15),Vector3(-.73,3.28+windup*1.71-3.84*impact,-3.08),53.+5.*impact,-1.,.02,11.)
            roll=-.103-.1*windup+.3*impact
            explode(pt,dt)
        10:
            var dt=t-.925
            var split=ramp(-.11,.92,dt)
            var pt=core.global_position+Z*.4
            for e in bodies:
                e[0].position=e[1]+e[3]*split-Y*2.1*split*split
                e[0].rotation=e[2]+e[4]*split
            giant.rotation.x=.071+.45*split
            giant.position+=Vector3(0,split*.62,-split*2.38)
            giant.scale=Vector3.ONE*(1.-.42*split)
            view(Vector3(-2.09+1.75*u,.66+.92*u,4.98+1.31*u),Vector3(.02,3.88,-5.63),52.-6.*u,-1.,.027,14.)
            roll=.078-.148*u
            explode(pt,dt)
            hue="dbfffe"
            flash=maxf(flash,ramp(.67,1.,u))
