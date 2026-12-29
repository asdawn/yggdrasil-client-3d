extends Control

var chinese=FontFile.new()
var song=FontFile.new()
var latin=FontFile.new()
var set_id
var t=0.
var ratio=1.
var opacity
var gilding=ShaderMaterial.new()

func init(w):
    ratio=w/1920.
    var fonts=OS.get_environment("WINDIR").path_join("Fonts")
    chinese.load_dynamic_font(fonts.path_join("simkai.ttf"))
    song.load_dynamic_font(fonts.path_join("simsun.ttc"))
    latin.load_dynamic_font(fonts.path_join("pala.ttf"))
    gilding.shader=preload("res://gilt.gdshader")

func update_frame(n,local_time,u):
    set_id=n
    t=local_time
    opacity=smoothstep(.062,.214,u)*(1.-smoothstep(.79,.974,u))
    material=gilding if n==13 else null
    if n==13:
        gilding.set_shader_parameter("stamp",t)
        gilding.set_shader_parameter("factor",smoothstep(.18,1.35,t))
    queue_redraw()

func centered(f,s,px,y,gap,color,x=960.,border=0):
    var length=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+gap*(s.length()-1)
    x-=length/2.
    for ch in s:
        var p=Vector2(x,y)
        if border:draw_string_outline(f,p,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px,border,color)
        else:draw_string(f,p,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
        x+=f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+gap

func _draw():
    draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*ratio)
    var lines={0:"父亲出城那天，马颈上系着我的铜铃。",2:"他从来不会误了晚饭。",12:"听，铃响了。"}
    if lines.has(set_id):
        for j in 100:
            draw_rect(Rect2(0,660.+3.*j,1920,3.2),Color(.01,.018,.032,opacity*.78*smoothstep(.0,.95,j*.01)))
        centered(song,lines[set_id],44,887,5.,Color(0,0,0,.45*opacity),961.,5)
        centered(song,lines[set_id],44,886,5.,Color(.99,.946,.831,opacity))
    if set_id!=13:return
    var scale_=1.047-.047*smoothstep(0.,6.,t)
    draw_set_transform(Vector2(960,480)*(1.-scale_)*ratio,0.,Vector2.ONE*ratio*scale_)
    var white=Color(1.,1.,1.)
    var black=Color(.023,.016,.017)
    var gold=Color(.95,.85,.71)
    for j in 5:
        centered(chinese,"遗迹传说",246,551+j*2.,11.,Color(.012,.013,.022,.37),960.,14-j)
    centered(chinese,"遗迹传说",246,556.,11.,Color(.57,.43,.27),961.,5)
    centered(chinese,"遗迹传说",246,552.,11.,Color(1.,1.,.94),960.,5)
    centered(chinese,"遗迹传说",246,554.,11.,Color(.55,.46,.33),960.,3)
    centered(chinese,"遗迹传说",246,551.,11.,white,960.,1)
    centered(chinese,"遗迹传说",246,551.,11.,white)
    centered(latin,"RELIQUIA",36,280.,25.,gold)
    var reveal=smoothstep(1.1,2.36,t)
    var shade=Color(1.,.96,.91,reveal)
    centered(song,"失声的铜铃",55,694.,17.+(1.-reveal)*16.,Color(.03,.02,.03,reveal),960.,4)
    centered(song,"失声的铜铃",55,694.,17.+(1.-reveal)*16.,shade)
    for d in [-1.,1.]:
        for y in [266.,675.]:
            var v=Vector2(960.+d*(214. if y<500. else 222.),y)
            var col=Color(1.,.87,.66,.97 if y<500. else reveal)
            draw_colored_polygon(PackedVector2Array([v-Vector2(9,0),v-Vector2(0,5),v+Vector2(9,0),v+Vector2(0,5)]),col)
            draw_line(v,v+Vector2(d*(179.+reveal*140.),0),col,1.4,true)
            draw_line(v+Vector2(13*d,6),v+Vector2(68*d,6),col,1.,true)
