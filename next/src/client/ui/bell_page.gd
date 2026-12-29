extends RefCounted
const Art = preload("res://view/journey_art.gd")
const Grid = preload("res://view_math.gd")
const GOLD := Color("ffce79")
const MINT := Color("8de4c4")
const LIGHT := Color("fff1d6")
const DIM := Color("a0b9ca")
const INK := Color("0b1925")
const STONE := Color("1b3240")
const MAIN := Rect2(476,487,342,51)
const SECOND := Rect2(834,487,270,51)
const EXTRA := Rect2(834,549,270,46)
const CLOSE := Rect2(1024,63,139,52)

static func line(c,x: int,y: int,t: String,tint:=LIGHT,px:=18,width:=650) -> void:
	c.draw_string(ThemeDB.fallback_font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)

static func row(i: int) -> Rect2:
	return Rect2(147,149+i*49,276,44)

static func button(c,rect: Rect2,label: String,enabled: bool) -> void:
	c.draw_rect(rect,Color("1d4945") if enabled else STONE)
	c.draw_rect(rect,MINT if enabled else DIM,false,1)
	line(c,int(rect.position.x)+14,int(rect.position.y)+33,label,MINT if enabled else DIM,17,int(rect.size.x)-22)

static func click(s,pos: Vector2) -> void:
	var field = s.map_view
	var b = field.bell
	for j in b.choices(field).size():
		if row(j).has_point(pos):
			s.field_mouse.visit(s,b.choices(field)[j])
			return
	if b.workshop and b.near(field) and preload("res://ui/workshop.gd").click(s,pos):
		return
	if EXTRA.has_point(pos) and b.choice in [1,4,5,6] and b.near(field) and not b.workshop:
		if b.choice==6:
			if s.field_mouse.books&2:
				if field.map_key=="royalia":
					s._server_interact()
				else:
					b.note("已领取第二本技能书。")
			elif s.live_job!=90 and s.field_mouse.beasts>=10 and s.field_mouse.fangs>=5:
				s._claim_hunt()
			else:
				b.note("英灵通过升级恢复剑技。" if s.live_job==90 else "还需要猎证。")
		else:
			b.opened = false
			if b.choice==1:
				s._server_interact(1)
			else:
				s._push_panel("商店" if b.choice==4 else "修理")
	elif MAIN.has_point(pos):
		if b.choice in b.choices(field) and not b.near(field):
			s.field_mouse.visit(s,b.choice)
		else:
			b.key(s,KEY_ENTER)
	elif SECOND.has_point(pos):
		b.key(s,KEY_X)
	elif CLOSE.has_point(pos) or not Rect2(119,60,1042,594).has_point(pos):
		b.key(s,KEY_ESCAPE)

static func page(c,field) -> void:
	var b = field.bell
	var options: Array = b.choices(field)
	var i: int = b.choice
	c.draw_rect(Rect2(0,0,1280,720),Color("050d17ac"))
	c.draw_rect(Rect2(119,60,1042,594),INK)
	c.draw_rect(Rect2(119,60,1042,594),Color("bf9862"),false,2)
	line(c,149,107,"失声的铜铃    /    "+field.title(),GOLD,25)
	line(c,790,104,"旧铜片    %d"%b.bronze,MINT,20)
	line(c,1030,104,"收起   ×",MINT)
	c.draw_line(Vector2(147,129),Vector2(1131,129),Color("466071"),1)
	for j in options.size():
		var n: int = options[j]
		c.draw_rect(row(j),Color("265049") if n==i else STONE)
		line(c,162,178+49*j,str(j+1),GOLD)
		line(c,199,178+49*j,b.NAMES[n],LIGHT,18,92)
		line(c,297,178+49*j,b.JOBS[n],MINT if n==i else DIM,16,120)
	if b.workshop and i==5 and b.near(field):
		preload("res://ui/workshop.gd").page(c,field)
		return
	if i<0 or i not in options:
		line(c,170,179,"井下营地",MINT)
		line(c,485,225,"井壁刻字",GOLD,27)
		line(c,485,290,"燕子往北飞，水向高处流。")
		line(c,485,340,"营地按 Q 下井。调查甬道里的割茧刀能加快救援。")
	else:
		var art_id: int = 9 if i==9 else (15 if i==10 else i)
		var portrait := Art.tile("bell",art_id)
		var speech: Array = b.talk(field)
		Art.glow(c,Vector2(986,264),177,Color("c59a5444"))
		if portrait:
			c.draw_texture_rect(portrait,Rect2(882,145,220,220),false)
		line(c,476,196,b.NAMES[i],GOLD,32)
		line(c,476,237,b.JOBS[i]+"    ·    (%d, %d)"%[b.at(i).x,b.at(i).y],MINT,19)
		line(c,476,289,"在身边" if b.near(field) else "点击前往，抵达后自动交谈",DIM,17)
		line(c,476,404,speech[0])
		line(c,476,440,speech[1])
		var near: bool = b.near(field)
		button(c,MAIN,"前往"+b.NAMES[i] if not near else speech[3],not near or speech[2]>0 or i==5)
		if near and i in [1,4,5,6]:
			var label: String = {1:"绕行出城",4:"AQUA 商店  ·  买卖",5:"修理主手",6:"交猎证  ·  领书"}.get(i)
			if i==6 and field.field_mouse:
				var f = field.field_mouse
				label = "查看看板  ·  领取西井书" if f.books&2 else "交猎证  %d/10  牙 %d/5"%[mini(f.beasts,10),f.fangs]
				if f.books&2 and field.map_key!="royalia":
					label = "已领取第二本技能书"
			button(c,EXTRA,label,true)
		if near and i==5:
			button(c,SECOND,"打开工坊",true)
		if near and i==4:
			button(c,SECOND,"买法力药   1 铜片",b.bronze>0)
		if Time.get_ticks_msec()<b.expires:
			line(c,476,579,b.message,GOLD,16,348)
	line(c,149,627,"行程    /    "+b.objective(field),MINT,18,965)

static func scenery(c,cam: Vector2,actors: Array) -> void:
	var b = c.bell
	if c.map_key=="royalia" and not c.road_flags&b.Route.DRIVER:
		Art.prop(c,Art.SPLINTERS,Grid.design_of(Vector2(b.at(8))+Vector2(0.5,0),cam),85,c.tick_now)
	for i in b.choices(c):
		if i==10:
			continue
		var pt := Grid.design_of(Vector2(b.at(i))+Vector2(0.5,0),cam)
		if not Rect2(-110,-20,1500,861).has_point(pt):
			continue
		if i==3:
			var lamp := pt+Vector2(Grid.K,0)
			var lit: bool = b.steps&b.BREAD!=0
			Art.actor(c,Art.tile("bell",15),lamp,101,0,Color.WHITE if lit else Color("938b85"),false)
			if lit:
				var flicker := 0.0 if Art.Comfort.reduced else 3.0*sin(c.tick_now*0.41)
				Art.glow(c,lamp-Vector2(17,59),41+flicker,Color("ffc561a9"))
		if i==9:
			var empty: bool = b.carrying() or b.steps&b.SCOUT!=0
			Art.actor(c,Art.tile("bell",10),pt-Vector2(Grid.K*(0.5 if empty else 1.0),8),177 if empty else 147,0,Color.WHITE,false)
			if empty:
				continue
		var tex := Art.tile("bell",i)
		var extent := 133 if i<9 else 154
		if i==11:
			Art.actor(c,tex,pt,extent,0,Color.WHITE,false)
		else:
			actors.append([tex,pt,extent,i])
		if not b.ready:
			continue
		var name_at := pt-Vector2(55,extent+24)
		c.draw_rect(Rect2(name_at,Vector2(110,26)),Color("0d1725df"))
		var title: String = b.NAMES[i]
		c.draw_string(ThemeDB.fallback_font,name_at+Vector2(0,19),title+"  ·  谈",HORIZONTAL_ALIGNMENT_CENTER,110,16,GOLD)
	if b.carrying() and c.map_key=="grassland":
		Art.actor(c,Art.tile("bell",9),Vector2(773,373),98,0,Color.WHITE,false)

static func prompt(c) -> void:
	var b = c.bell
	if b.opened:
		return
	var i: int = b.nearest(c)
	if i<0:
		return
	var hint: String = "点击  "+b.NAMES[i]+"  ·  "+b.JOBS[i]+"    /    交谈或查看行程"
	c.draw_rect(Rect2(335,554,610,37),Color("0d1725ec"))
	c.draw_string(ThemeDB.fallback_font,Vector2(338,579),hint,HORIZONTAL_ALIGNMENT_CENTER,604,17,GOLD)
