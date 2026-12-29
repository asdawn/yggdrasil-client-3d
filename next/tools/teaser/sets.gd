extends "res://cinema.gd"

const BLADE="sword_pair_v4/Lastiara_Jade_Guard"
const TRAVEL="sword_pair_v4/Lastiara_Jade_Travel"
const ARCHER="elf_archers/02_Wildwood_Ranger"
const JADE="75ffe6"
var bell
var string
var birds=[]
var ribbons=[]
var fragments=[]
var chains=[]
var wheel
var archer
var hero
var giant
var skull
var eyes=[]
var core
var fists=[]
var trail
var fir=[]
var flares=[]
var arrow
var dawn=false
var shot=0
var flash=0.
var roll=0.
var shake=0.
var hue="fff2cf"
var hot
var aether
var dustgold
var current
var shadow
var magic
var projectiles=[]
var staffs=[]
var bell_letters=[]
var bows=[]
var deco
var shards=[]
var bloom
var vane=[]
var gate

func make_bell():
    var n=grp(self)
    var patina=weathered("397370",.79,4.2)
    for spec in [[.0,.29,.282,.037],[.057,.28,.237,.082],[.14,.23,.197,.092],[.26,.195,.166,.155],[.365,.166,.15,.071],[.424,.15,.099,.055],[.461,.10,.033,.033]]:
        cone(n,Y*spec[0],spec[1],spec[2],spec[3],brass,80)
    for spec in [[-.01,.286,.013],[.017,.284,.009],[.09,.241,.009],[.136,.222,.012],[.302,.19,.006],[.324,.18,.012],[.356,.166,.006],[.415,.14,.009]]:
        hoop(n,Y*spec[0],spec[1],spec[2],gold)
    hoop(n,Y*.522,.065,.014,brass,Z)
    hoop(n,Y*.522,.064,.004,gold,Z)
    cone(n,Y*.0,.246,.245,.044,night,70)
    orb(n,-Y*.014,Vector3.ONE*.059,brass)
    for i in 12:
        var ring=grp(n)
        ring.rotation.y=i*TAU/12.
        var pane=box(ring,Vector3(0,.225,.196),Vector3(.004,.14,.005),gold)
        pane.rotation.x=-.2
        var gem=orb(ring,Vector3(0,.144,.215),Vector3(.014,.018,.014),patina,12)
        var letter=sigil(ring,i,Vector3(.051,.226,.19),.119,gold)
        letter.rotation=Vector3(-.18,.26,0.)
        bell_letters.append(letter)
    for i in 36:
        var rot=grp(n)
        rot.rotation.y=TAU*i/36.
        var obj=box(rot,Vector3(0,.055,.261),Vector3(.018,.018,.005),gold)
        obj.rotation.z=PI*.25
    var cord=paint("a8232b",.3,.54)
    for i in 4:hoop(n,Vector3(0,.592+.009*i,0),.022,.007,cord)
    for i in 2:
        var prev=Vector3(0,.606,-.003*i)
        for j in 26:
            var t=(j+1.)/26.
            var end=Vector3((.93+.31*i)*t,.604+.27*pow(t,.64)+.054*sin(t*9+i*1.7),.13*sin(6*t+i*.45))
            var link=rod(n,prev,end,.01,cord)
            ribbons.append([link,prev,end,i])
            prev=end
    return n

func bell_set(is_dawn):
    dawn=is_dawn
    water()
    if dawn:
        hills(.81)
    for i in 28:
        var a=i*TAU/28.
        var d=r(4.8,13.)
        var n=column_at(Vector3(d*sin(a),-.6,d*cos(a)),r(2.,7.))
        n.rotation.z=r(-.28,.28)
    for i in 52:
        var at=Vector3(r(-5,5),0,r(-3,1))
        if at.length()<1.3:continue
        var n=box(world,at,Vector3.ONE*r(.035,.4),slab)
        n.rotation=Vector3(r(0,2),r(0,2),r(0,2))
    bell=make_bell()
    torch=omni(self,Vector3(.5,.58,.28),"ffae4b",.92,1.6)
    glow_at=omni(self,Vector3(-.2,.19,-.23),JADE,.87,2.)
    dust(Vector3(0,.7,.12),Vector3(2.4,.98,1.25),269,.009,dustgold,.35)
    dust(Vector3(0,.54,.25),Vector3(2.,.69,1.),148,.004,mint,.3)
    current=grp(self,Vector3(0,.018,0))
    for rr in [.75,.79,1.03,1.36,1.4]:
        hoop(current,O,rr,.0026,mint)
    for i in 12:
        var rotor=grp(current)
        rotor.rotation.y=TAU*i/12.
        sigil(rotor,i,Vector3(0,0,1.192),.277,mint).rotation.x=-PI*.5

func column_at(p,h):
    var n=grp(world,p)
    column(n,O,h,true)
    return n

func bell_frame(t,u):
    var b=ramp(.0,.85,u)
    var rise=ramp(.04,.81,u)
    var ding=sin(t*8.)*exp(-t*.94)
    bell.position=Vector3(0,.006+(.28 if dawn else .13)*rise+.014*sin(t*2.),0)
    bell.rotation=Vector3(-.31+rise*.21,lerpf(-1.38,.61,u),-.41+.33*b+(.6*ding if dawn else .08*sin(3*t)))
    for s in ribbons:
        var p=s[1]
        var q=s[2]
        for k in [0,1]:
            var h=p if k==0 else q
            h.y+=h.x*.18*sin(h.x*7.-t*3.+s[3])
            h.z+=h.x*.23*cos(t*3.4-h.x*9.)
            if k==0:p=h
            else:q=h
        between(s[0],p,q)
    var on=ramp(.36,.84,u) if not dawn else 1.-ramp(.4,1.,u)
    for i in bell_letters.size():bell_letters[i].material_override=mint if on>i/16.+.15 else gold
    current.rotation.y=t*.33
    current.position.y=lerpf(-.026,.015,on)
    current.scale=Vector3.ONE*(.4+.8*on)
    sea.set_shader_parameter("ripple",fposmod(t*1.45,3.7))
    glow_at.light_energy=.03+.35*on
    torch.light_energy=(.31 if dawn else .054)+.024*sin(4*t)
    if dawn:
        flash=1.-ramp(0.,.384,t)
        hue="dbfffe"
        view(Vector3(-.9+u*1.25,.22+.64*u,1.57+u*.87),Vector3(0,.495,0),32.,-1.,.21,.59)
    else:
        view(Vector3(.62-u*.94,.85-.45*b,2.45-u*1.07),Vector3(-.32+.2*b,.325+.087*b,0),32.-u*4.,-1.,.18,.49)

func city():
    water(-3.)
    hills(1.)
    var dark=paint("1e4140",0.,.87)
    for i in 135:
        var xx=r(-36.,36.)
        var zz=r(-49.,-14.)
        if abs(xx)<(7.+abs(zz)*.12):continue
        var height=r(2.,9.)*(1.-smoothstep(24.,49.,abs(zz))*.45)
        var size_=Vector3(r(2.,4.7),height,r(2.5,4.1))
        var pos=Vector3(xx,height/2.-3.2,zz)
        box(world,pos,size_,stone if i%2 else slab)
        var roof=cone(world,pos+Y*(height/2.+.46),size_.x*.74,0.,1.15,weather_roof(),4)
        roof.rotation.y=PI/4.
        for k in [-1,0,1]:
            box(world,pos+Vector3(k*size_.x*.268,height*.27,size_.z*.505),Vector3(.29,.7,.1),dark)
    for sign_ in [-1,1]:
        for k in 6:
            var start=Vector3((10.+4.*k)*sign_,-2.8,-13.-k*4.)
            var hh=r(6.,12.5)
            cone(world,start+Y*hh*.5,1.95,1.65,hh,stone,12)
            cone(world,start+Y*hh,1.93,1.93,.51,slab,12)
            cone(world,start+Y*(hh+1.64),1.94,.025,3.1,brass,12)
            rod(world,start+Y*(hh+2.5),start+Y*(hh+4.5),.037,gold)
    for i in 18:
        var bird=grp(world)
        for s in [-1.,1.]:
            var wing=grp(bird)
            rod(wing,O,Vector3(s*.25,.035,-.07),.034,dark,.055,6)
            rod(wing,Vector3(s*.25,.035,-.07),Vector3(s*.52,-.042,-.18),.055,dark,0.,6)
        birds.append([bird,Vector3(r(-12.,3.),r(4.,9.),r(-30.,-16.))])

func weather_roof():return paint("8d3f2e",.21,.71)

func balcony(pair=false):
    city()
    plaza(4,6)
    for side in [-1.,1.]:
        for i in 5:
            var p=Vector3(side*4.58,0.,4.-i*2.89)
            column(world,p,6.25,false,"981c2c" if i%2==0 else "")
            if i!=4:box(world,p+Vector3(0,6.49,-1.44),Vector3(1.6,.48,3.1),stone)
        for i in 11:
            var n=grp(world,Vector3(side*r(5.2,8.5),-3.,r(-13.,2.)))
            var ht=r(4.,9.)
            var mat=paint("253b32",0.,1.)
            rod(n,O,Y*ht,.21,wood,.06)
            for k in 6:
                var h=(k+1.)/6.
                orb(n,Y*ht*(.27+.6*h),Vector3(.66-.4*h,ht*.21,.72-.45*h),mat,8)
        for i in 2:
            var p=Vector3(side*(1.8+i*4.),0,-8.)
            column(world,p,1.2)
            cone(world,p+Y*1.42,.25,.64,.42,brass)
            var mesh=QuadMesh.new()
            mesh.size=Vector2(1.47,1.66)
            var fx=ShaderMaterial.new()
            fx.shader=preload("res://flame.gdshader")
            timer.append(fx)
            var flame=piece(world,mesh,p+Y*2.31,fx)
            flame.cast_shadow=0
            var lumen=omni(world,p+Y*1.91,"ffa032",1.57,3.)
            fir.append(lumen)
    hero=actor("h",TRAVEL)
    hero.rotation.y=PI
    hero.position=Vector3(-.59 if pair else 0.,0.,-3.6)
    if pair:
        archer=actor("a",ARCHER)
        archer.rotation.y=PI-.36
        archer.position=Vector3(.87,.0,-3.51)
    dust(Vector3(0,2.,-1),Vector3(7,3.6,8.),590,.031,dustgold,1.7)
    dust(Vector3(0,2.,-1),Vector3(7,3.6,8.),112,.128,paint("ce7033",.4,.69),3.,true)

func wind(t):
    for i in birds.size():
        var b=birds[i][0]
        b.position=birds[i][1]+Vector3(t*2.81,sin(t*2.+i*.6)*.22,t*.16)
        b.rotation.z=.22*sin(1.8*t+i)
        b.get_child(0).rotation.z=-.51*cos(t*6.+i)
        b.get_child(1).rotation.z=.51*cos(t*6.+i)
    for j in fir.size():
        fir[j].light_energy=1.34+.4*sin(j+t*11.)+.28*cos(t*4.3-j)

func facing():
    hero=actor("h",TRAVEL)
    hero.rotation.y=.41
    for i in 12:
        var x=r(-10,10)
        column(world,Vector3(x,-1.,r(-10,-4.)),r(5.,10.),false,"8c1725")
    dust(Vector3(0,1.6,0),Vector3(1.9,1.5,2.2),208,.012,dustgold,.65)
    dust(Vector3(0,1.7,-.1),Vector3(2.,1.5,1.5),32,.056,paint("d97927",.31,.66),1.4,true)

func grove():
    archer=actor("a",ARCHER)
    for i in 88:
        var p=Vector3(r(-10.,11.),0,r(-11.,-2.))
        if p.z> -4. and abs(p.x)<2.: continue
        var dir=Vector3(r(-1.,1.),r(5.,12.),r(-1.,1.))
        rod(world,p-Y,dir+p,r(.11,.55),wood,.13,9)
        for j in 4:
            var t=p+dir*r(.49,.76)
            var b=t+Vector3(r(-1.8,1.8),r(.46,1.8),r(-1.8,1.8))
            rod(world,t,b,.098,wood,.012,8)
            orb(world,b,Vector3(r(.51,1.48),.44,r(.7,1.25)),paint(["2d5834","638f37","a3a839"][j%3]),9)
    for i in 8:
        column_at(Vector3(r(-12,10),0,r(-8,-4)),r(3.,10.))
    dust(Vector3(0,1.6,0),Vector3(3.,2.4,2.2),379,.016,dustgold,1.2)
    dust(Vector3(0,1.6,0),Vector3(3.,2.4,2.2),66,.086,paint("96c346",.11,.59),2.,true)
    torch=omni(self,Vector3(0,1.32,.43),JADE,.24,1.3)

func prepare(n):
    shot=n
    init([0,1,1,2,2,3,2,2,2,2,2,1,1,5][n])
    dustgold=paint("ffb64b",.0,.4,2.5)
    hot=paint("ffd17e",0.,.8,7.)
    aether=paint("5ffff8",.0,.3,5.)
    match n:
        0:bell_set(false)
        1:balcony()
        2:facing()
        5:grove()
        11:bell_set(true)
        12:balcony(true)
        13:seal()
        _:pass

func frame(t,u):
    flash=0.
    roll=0.
    shake=0.
    tick(t)
    match shot:
        0,11:bell_frame(t,u)
        1,12:
            wind(t)
            var rig=pose("h",t*1.3)
            turn(rig,"Head",Vector3(4.*u,-13.*u,0))
            turn(rig,"Mantle",Vector3(6.+sin(t*2.6)*4.,-6.,2.*cos(t*3.)))
            if shot==1:
                view(Vector3(-2.35+2.63*u,2.65-1.94*u,6.7-7.47*u),Vector3(.18,1.54,-5.),42.-u*6.,-1.,.016,8.)
            else:
                pose("a",t)
                view(Vector3(-.13-.83*u,1.18+1.4*u,-.31+4.*u),Vector3(.27,1.52,-4.74),37.+u*5.,-1.,.013,9.)
        2:
            var rig=pose("h",t)
            turn(rig,"Head",Vector3(5.-10.*ramp(.35,1.95,t),-10.+34.*ramp(.51,1.94,t),-4.+5.*u))
            turn(rig,"Hair",Vector3(4.*sin(t*3.),10.,2.))
            view(Vector3(1.21-.84*u,1.49+.12*u,.36+.68*u),Vector3(.11,1.516,.02),29.-u*10.,-1.,.32,.279)
        5:
            pose("a",t)
            view(Vector3(.3,1.4,1.71),Vector3(.18,1.31,0),38.)
        13:
            for i in vane.size():
                vane[i].rotation.z=t*(.04+i*.015)*(-1. if i%2 else 1.)
            wheel.rotation.z=-t*.085
            view(Vector3(.16*cos(u*PI),.17*sin(u*TAU),6.2+1.16*u),O,42.,-1.,.09,3.1)
        _:view(Vector3(0,1.,3.),Y,45.)


func seal():
    var metal=weathered("7a5534",.65,.6)
    var teal=paint("1c6d79",0.,.6,.55)
    var edge=paint("c88942",0.,.6,.43)
    env.fog_density=.025
    wheel=grp(world)
    omni(self,Vector3(0,2.6,2.3),"e6a251",2.,5.)
    for radius in [1.97,2.06,2.57,2.62,3.57,3.62]:
        hoop(wheel,O,radius,.018 if radius<3. else .009,metal,Z,140)
    for i in 72:
        var d=grp(wheel)
        d.rotation.z=i*TAU/72.
        box(d,Vector3(0,2.7,0),Vector3(.013,.18 if i%3 else .35,.01),edge if i%6==0 else metal)
        if i%3==0:
            sigil(d,i/3,Y*2.31,.34,teal if i%2 else metal)
    for i in 3:
        var orbit=grp(world)
        vane.append(orbit)
        var plane=grp(orbit)
        plane.rotation=Vector3(.62+i*.18,.16+.3*i,i*2.09+.5)
        var radius=3.86+.258*i
        hoop(plane,O,radius,.018,metal,Z,176)
        hoop(plane,O,radius-.083,.006,edge,Z,176)
        for k in 18:
            var n=grp(plane)
            n.rotation.z=TAU*k/18.
            orb(n,Y*radius,Vector3(.042,.079,.042),gold)
    dust(Vector3(0,0,1.2),Vector3(7,4,3.),760,.019,dustgold,.68)
    dust(Vector3(0,0,-.5),Vector3(7.,4.8,3.),710,.012,mint,.27)
