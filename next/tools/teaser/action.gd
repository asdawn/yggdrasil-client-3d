extends "res://guardian.gd"

func setup(n):
    prepare(n)
    build(n)

func sample(t,u):
    frame(t,u)
    animate(t,u)
    cam.rotate_object_local(Z,roll)
    cam.position+=Vector3(cos(73.*t),sin(64.*t),sin(128.*t)*.5)*shake

func build(n):
    if n in [3,4,6,7,8,9,10]:arena()
    if n in [8,9,10]:blade_fx()
    if n in [5,6]:
        projectile()
        if n==5:
            for mesh in archer.find_children("*","MeshInstance3D",true,false):
                if mesh.mesh.resource_name=="Longbow" or "Longbow" in mesh.name:
                    mesh.set_surface_override_material(3,invisible())
            for i in 2:bows.append(rod(self,O,X,.0018,ivory))
        else:
            for i in 6:
                var track=grp(arrow)
                track.rotation.x=i*PI/3.
                rod(track,Vector3(.8,.018,0),Vector3(-3.-i*.62,.1+i*.03,.11),.008,dustgold,.0)
func animate(t,u):
    if shot in [3,4,6,7,8,9,10]:rise(t,u)
    if shot==5:draw_bow(t,u)
    if shot in [8,9,10]:blade_scene(t,u)

func halo(parent,p,s,tint,streak=.0):
    var m=ShaderMaterial.new()
    m.shader=preload("res://halo.gdshader")
    m.set_shader_parameter("tint",c(tint))
    m.set_shader_parameter("streak",streak)
    var mesh=QuadMesh.new()
    mesh.size=Vector2.ONE*s
    var n=piece(parent,mesh,p,m)
    n.cast_shadow=0
    return n

func invisible():
    var m=StandardMaterial3D.new()
    m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    m.albedo_color=Color(0.,0.,0.,0.)
    return m

func absolute(s,b,q):
    var i=s.find_bone(b)
    var p=s.get_bone_global_pose(s.get_bone_parent(i)).basis.get_rotation_quaternion()
    s.set_bone_pose_rotation(i,p.inverse()*q)

func aim(s,b,rest,dir):
    absolute(s,b,Quaternion(rest.normalized(),dir.normalized()))

func projectile():
    arrow=grp(self)
    rod(arrow,O,X*.843,.007,hot)
    rod(arrow,X*.78,X*.916,.033,ivory,.0,5)
    for j in 4:
        var n=grp(arrow)
        n.rotation.x=j*TAU/4.
        rod(n,Vector3(.013,.015,0),X*.206,.01,dustgold,.003,5)
        rod(n,Vector3(.759,.051,0),X*.905,.009,hot,.0,5)
        rod(n,Vector3(.762,.051,0),X*.833,.005,hot,.01,5)
    bloom=halo(arrow,X*.848,.52,"ffd469",1.3)
    magic=omni(arrow,X*.71,"ffb531",.4,1.)
    for j in 23:
        var pivot=grp(arrow)
        pivot.rotation.x=TAU*j/23.
        var p=Vector3(r(.04,.86),r(.023,.067),0)
        rod(pivot,p,p-X*r(.016,.054),.0013,hot,.0001,5)

func draw_bow(t,u):
    var s=pose("a",t)
    var lift=ramp(.04,1.59,t)
    var pull=ramp(.61,2.71,t)
    var loose=ramp(3.12,3.243,t)
    var recover=ramp(3.23,3.69,t)
    var breath=.009*sin(t*2.14)
    turn(s,"Head",Vector3(-2.*lift,24.+41.*lift,-5.*pull))
    turn(s,"Mantle",Vector3(7.+9.*pull,3.+7.*cos(t*2.),-3.))
    turn(s,"Spine",Vector3(2.*lift,-6.*pull,-2.*pull))
    var ld=Vector3(.68+.256*lift,-.47+.608*lift-.092*recover,.297)
    var lf=Vector3(.83+.17*lift,-.42+.594*lift-.093*recover,.21)
    aim(s,"UpperArm.L",Vector3(.105,-.26,.01),ld)
    aim(s,"Forearm.L",Vector3(.1455,-.16,.12),lf)
    aim(s,"Hand.L",Vector3(.05,-.03,.03),lf)
    absolute(s,"Bow",Quaternion(Z,-.276*(1.-lift)-.093*recover))
    var center=bone(s,"Bow")
    var hand=center.origin
    var xdir=center.basis.x
    var up=center.basis.y
    var distance=.295+.469*pull
    var nock=hand-distance*xdir+up*.024
    var far=hand-xdir*.118
    var elbow=s.get_bone_global_pose(s.find_bone("UpperArm.R")).origin
    var end=nock+Vector3(-.126,.045,-.045)*loose+Y*breath
    var diff=end-elbow
    var reach=clampf(diff.length(),.048,.594)
    var arcdir=diff.normalized()
    var bend=(Vector3(-.2,-.96+1.39*pull,.46)-arcdir*Vector3(-.2,-.96+1.39*pull,.46).dot(arcdir)).normalized()
    var ahead=(.28*.28-.322*.322+reach*reach)/(2.*reach)
    var fore=arcdir*ahead+bend*sqrt(maxf(0.,.28*.28-ahead*ahead))
    aim(s,"UpperArm.R",Vector3(-.074,-.27,-.01),fore)
    aim(s,"Forearm.R",Vector3(-.002,-.236,.11),diff-fore)
    aim(s,"Hand.R",Vector3(.006,-.059,.027),diff-fore)
    var finger=bone(s,"Hand.R")*Vector3(.006,-.059,.027)
    var release_point=finger.lerp(far,loose)
    for i in 2:between(bows[i],far+up*(.841*(1.-2.*i)),release_point)
    arrow.position=finger+xdir*maxf(.0,t-3.116)*10.
    arrow.quaternion=Quaternion(X,(hand+up*.042-nock).normalized())
    magic.light_energy=.13+.44*pull
    bloom.scale=Vector3.ONE*(.24+.63*pull+.145*sin(t*7.69)+1.2*loose)
    var punch=exp(-abs(t-3.181)*14.)
    flash=.24*punch
    shake=.013*punch
    torch.light_energy=.039+.058*pull
    var close=ramp(.05,2.99,t)
    var eye=Vector3(-.41+1.16*u,1.215+.323*lift,1.796-.78*close+.24*recover)
    view(eye,Vector3(.178+.096*u+.21*recover,1.271+.187*lift,.093),37.-close*11.,-1.,.19,.97)
    roll=.091-.189*pull+.17*recover

const AXIS=Vector3(.086,.775,.647)
var brights=[]
var crescent

func blade_fx():
    trail=piece(self,ImmediateMesh.new(),O,null)
    trail.cast_shadow=0
    crescent=ShaderMaterial.new()
    crescent.shader=preload("res://crescent.gdshader")
    trail.material_override=crescent
    gate=grp(self)
    for i in 3:
        var h=halo(gate,Z*(.26+i*.25),.42 if i<2 else .92,"33e6fc",.48 if i==2 else .0)
        brights.append(h)
    rod(gate,Z*.156,Z*.787,.012,ivory,.004)
    for i in 53:
        var n=grp(gate)
        var z=r(.04,.82)
        var d=r(.039,.138)
        rod(n,Vector3(0,d,z),Vector3(.02,d*.86,z+.046),.003,aether,.0001)
        flares.append(n)
    magic=omni(gate,Z*.376,JADE,.12,1.71)
    if shot!=10:
        # Film this insert on the opposite side of the arena, facing into the key.
        hero.rotation.y=.0
        hero.position=Vector3(0,.109,-.6)
        dust(Vector3(0,1.57,.0),Vector3(1.96,1.66,1.43),208,.011,mint,.61)
        torch=omni(self,Vector3(-.47,1.77,.39),"ffd18b",.103,1.5)
    else:
        echo=grp(self)
        for i in 5:
            var a=grp(echo)
            a.rotation.z=i*.064
            for j in 42:
                var q=float(j)/42.
                var p=Vector3(0,cos(PI*q),-sin(PI*q))*(1.-.051*i)
                var w=Vector3(0,cos(PI*(q+1./42.)),-sin(PI*(q+1./42.)))*(1.-.051*i)
                var b=sin(PI*(q+.013))
                rod(a,p,w,b*(.031 if i==0 else .012),ivory if i==0 else aether,-1.,7)
                if i==1 and j%5==0:halo(a,p,.72,"03b7ef")
        for j in 40:
            var q=PI*r(.07,.93)
            var p=Vector3(r(-.1,.1),cos(q),-sin(q))
            rod(echo,p,p+Vector3(.06,-.08,r(.23,.84)),r(.003,.012),mint,.0)

func sword_pose(time):
    var wind=ramp(.06,2.26,time)
    var stroke=ramp(2.49,3.4,time)
    var wrist=ramp(2.68,3.46,time)
    var pull=ramp(1.33,2.59,time)
    var relax=ramp(3.54,5.85,time)
    var s=pose("h",time)
    var arch=sin(pull*PI)
    turn(s,"Spine",Vector3(14.-wind*22.+38.*stroke-18.*relax,7.-24.*wind+29.*stroke,-1.-7.*pull+16.*stroke))
    turn(s,"Chest",Vector3(-3.*wind+10.*stroke,-9.*wind+17.*stroke,-3.*arch))
    turn(s,"Head",Vector3(-15.+wind*12.-26.*stroke+11.*relax,-10.+22.*wind-29.*stroke,5.-14.*stroke))
    turn(s,"Hair",Vector3(6.+9.*stroke+6.*sin(time*2.),14.*wind+7.*cos(time*1.4),8.*arch))
    turn(s,"Mantle",Vector3(4.+9.*wind+18.*sin(stroke*PI)-14.*stroke,-15.*wind+35.*stroke+8.*sin(time*3.),6.))
    turn(s,"WingR",Vector3(5.,8.*arch,11.+sin(time*5.4)*7.))
    turn(s,"WingL",Vector3(12.*pull,-12.*stroke,-16.))
    turn(s,"Hem",Vector3(13.*wind,5.*arch,-6.))
    turn(s,"ArmL",Vector3(-19.+35.*wind+18.*stroke,-4.,25.+19.*wind+13.*stroke-21.*relax))
    turn(s,"ElbowL",Vector3(-14.-18.*stroke,0.,9.))
    turn(s,"ThighR",Vector3(-7.-15.*stroke,0,-11.))
    turn(s,"CalfR",Vector3(11.+22.*stroke,0,0))
    turn(s,"ThighL",Vector3(5.+5.*stroke,0,9.))
    # Steer upper arm and forearm separately so the wrist always moves with the hilt.
    var upper=Vector3(-11.-99.*wind-12.*pull+55.*stroke+20.*relax,-12.+13.*wind+18.*stroke,-18.+13.*wind)
    var front=Vector3(-4.-28.*wind-11.*pull+77.*stroke-12.*relax,-19.+11.*wind+19.*stroke,0.)
    var hand=Vector3(-3.-33.*wind-16.*pull+126.*wrist-15.*relax,-18.+14.*wind+22.*stroke,-13.+16.*wind-13.*stroke)
    absolute(s,"ArmR",Quaternion.from_euler(upper*PI/180.))
    absolute(s,"ElbowR",Quaternion.from_euler(front*PI/180.))
    absolute(s,"HandR",Quaternion.from_euler(hand*PI/180.))
    return bone(s,"Sword")

func blade_scene(t,u):
    var tt=u*2.+(shot-8)*2.
    if shot==9:
        var m=trail.mesh
        m.clear_surfaces()
        m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
        for i in 29:
            var w=i/28.
            var past=sword_pose(tt-.535*(1.-w))
            for k in 2:
                m.surface_set_uv(Vector2(w,float(k)))
                m.surface_add_vertex(past*(AXIS*(.091+.86*k)))
        m.surface_end()
        crescent.set_shader_parameter("stamp",tt)
        crescent.set_shader_parameter("energy",ramp(2.42,2.89,tt)*(1.-ramp(3.45,3.95,tt)))
    var trans=sword_pose(tt)
    var power=ramp(.37,1.85,tt)*(1.-ramp(3.43,4.82,tt))
    gate.position=trans.origin
    gate.quaternion=Quaternion(Z,(trans.basis*AXIS).normalized())
    gate.visible=power>.004
    gate.scale=Vector3(maxf(.001,power),maxf(.001,power),1.)
    magic.light_energy=.31*power
    for i in brights.size():
        brights[i].scale=Vector3.ONE*(.49+.13*sin(tt*14.+i)+.29*power)
    for i in flares.size():
        var a=tt*3.+i*2.39996
        flares[i].rotation.z=a
        flares[i].position.z=.16*sin(tt*6.+i)
    match shot:
        8:
            var top=ramp(.14,.92,u)
            view(Vector3(-.78+.51*u,1.34+.41*top,1.31-.31*u),Vector3(-.216+.126*top,1.51+.212*top,-.36),27.-2.*top,-1.,.184,.824)
            roll=-.112+.178*u
        9:
            var strike=ramp(.28,.753,u)
            hero.position.z=-.6
            view(Vector3(-2.87-.6*u,1.25-.31*u,1.23-2.13*u),Vector3(0.,1.52-.17*strike,-.043),49.5-u*3.,-1.,.083,2.64)
            roll=.127-.197*strike
            hue="c4fbff"
            var hit=exp(-abs(t-1.324)*10.)
            shake=hit*.069
            flash=.37*hit
        10:
            var q=clampf(t/.99,0.,1.4)
            echo.position=Vector3(.03,1.35+3.84*q,-.36-2.06*q)
            echo.rotation=Vector3(-.06,-.174,.61)
            echo.scale=Vector3.ONE*(1.15+2.32*q)
            echo.visible=t<1.064
            hero.position.x=0.
            flash=maxf(flash,.21*(1.-ramp(.0,.16,t)))
