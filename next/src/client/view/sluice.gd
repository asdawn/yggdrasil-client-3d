extends RefCounted

const Art = preload("res://view/journey_art.gd")
const Bar = preload("res://ui/road_bar.gd")
const GOLD := Color("ffce70")
const JADE := Color("6ce5c2")
const RED := Color("ff8065")
const BLUE := Color("90dfff")
const INK := Color("0e1928ee")

static func receive(c,s: Dictionary,p: Dictionary) -> void:
	c.hint = "你被盯上了。站到铜盘上，等红圈锁定。" if s.Target==p.ID else "队友被盯上了，先离开铜盘。"
	if s.Phase=="crush":
		c.hint = "锁定！离开红圈，等巨螯砸下。"
	elif s.Phase=="stun":
		c.hint = "破甲！现在攻击。双盘全亮可止水，回 1 生命。"
	for ev in s.Events:
		if ev.Kind=="plate":
			c.sound.cue("loot",s.End.X)
		if ev.ID==p.ID and ev.Kind=="hit":
			c.hit_at = s.Tick
	if p.HP<=0:
		c.hint = "已倒下。队友仍可推进。"

static func sprite(c,id: int,at: Vector2,size: int) -> void:
	var tex := Art.tile("bell",id)
	if tex:
		c.draw_texture_rect(tex,Rect2(at-Vector2.ONE*size*0.5,Vector2.ONE*size),false)

static func paint(c) -> void:
	var s: Dictionary = c.state
	var v: Dictionary = s.Vault
	var p: Dictionary = s.Players[0]
	var crab: Vector2 = c.point(s.Beast)
	var mark: Vector2 = c.point(s.End)
	Art.arena(c,true,s.Tick)
	sprite(c,14,c.point(s.Objects[2].At),164)
	for j in [3,4]:
		c.draw_object(s.Objects[j])
	for i in 2:
		var at: Vector2 = c.point(s.Objects[i].At)
		var lit: bool = (v.Plates&(1<<i))!=0
		c.draw_dashed_line(at,crab,JADE if lit else Color("c8905066"),3,14)
		Art.glow(c,at,105,Color(JADE if lit else GOLD,0.25))
		sprite(c,13,at,99)
		c.draw_arc(at,52,0,TAU,52,JADE if lit else GOLD,3)
		c.label(at.x-33,at.y+73,"闸已开" if lit else "引螯至此",16,JADE if lit else GOLD)
	if s.Phase!="stun":
		var locked: bool = s.Phase=="crush"
		var tint := RED if locked else GOLD
		c.draw_dashed_line(crab,mark,tint,3,13)
		c.draw_circle(mark,80,Color(tint,0.23))
		c.draw_arc(mark,80,0,TAU,64,tint,3)
		c.draw_arc(mark,73,-PI/2,-PI/2+TAU*minf(s.Left/(24.0 if locked else 60.0),1),64,tint,6)
		if locked:
			if c.Comfort.contrast:
				c.draw_arc(mark,80,0,TAU,64,Color.BLACK,9)
				c.draw_arc(mark,80,0,TAU,64,Color.WHITE,5)
			for i in [1,-1]:
				var delta := Vector2(48,48*i)
				c.draw_line(mark-delta,mark+delta,RED,3)
	else:
		Art.glow(c,crab,122,Color(JADE,0.34))
		c.draw_arc(crab,98,-PI/2,-PI/2+TAU*s.Left/66.0,64,JADE,5)
	c.draw_beast("crab",crab,mark,179)
	c.draw_party(crab)
	c.label(45,47,"西井   /   旧水道",29,GOLD)
	c.label(45,80,"引落螯击中铜盘，在破甲时进攻",18,BLUE)
	c.label(474,44,"铜螯守闸者    %d / 120"%s.Bull,22)
	c.draw_rect(Rect2(474,61,330,10),Color("485361"))
	c.draw_rect(Rect2(474,61,330*s.Bull/120.0,10),RED)
	c.label(931,45,"生命 %d/3     开闸 %d/2"%[p.HP,int(v.Plates&1)+int(v.Plates>>1)],21,JADE)
	c.label(931,79,"%.1f 秒   ·   下一间  织潮蛛后"%(v.Elapsed/20.0),17,BLUE)
	c.label(45,607,"%s    %.2f 秒"%[{"bait":"追踪","crush":"落螯","stun":"破甲"}[s.Phase],s.Left/20.0],22,RED if s.Phase=="crush" else GOLD)
	c.label(275,607,c.hint,19)
	c.label(935,607,p.Kit.Name+"   /   "+Bar.show_recovery(p),18,JADE)
	c.label(45,650,Bar.PRIMARY[p.Kit.Job]+"       "+["","Shift 格挡","Shift 耗火护身","Shift 半蓄重新瞄准"][p.Kit.Job]+"   %.1f 秒"%(p.Cooldown/20.0),19,JADE)
	c.label(615,650,"只开一闸也可过关，另一侧会在蛛后战涨水。",18)
	c.label(45,695,"WASD 移动    Esc 撤回营地    F8 预警    F9 动态    F10 声音",18)
	c.draw_tech(p)
	if s.Done:
		c.panel(Rect2(289,267,702,152))
		c.label(342,324,"倒在旧水道。等红圈停下，再离开铜盘。",23,GOLD)
		c.label(342,378,"Enter  返回营地      Ctrl + Q  再试",19)

static func tide(c,s: Dictionary) -> void:
	var mask: int = s.Vault.Plates
	if mask==3:
		return
	var remaining: int = 120-s.Vault.Elapsed%120
	if remaining>40:
		return
	var upper := (mask&1)==0
	var rect := Rect2(85,145 if upper else 410,1110,115)
	c.draw_rect(rect,Color("56a7f353"))
	c.draw_rect(rect,BLUE,false,3)
	for i in 15:
		var at := rect.position+Vector2(33+i*74,58)
		c.draw_arc(at,23,0,PI,16,BLUE,2)
	c.draw_rect(Rect2(412,104,447,33),INK)
	c.label(436,127,("上侧" if upper else "下侧")+"涨水    %.2f 秒   ·   离开浪纹区"%(remaining/20.0),18,BLUE)
