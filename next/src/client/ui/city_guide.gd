extends RefCounted
## A smith changes the default variant for this play session only. The gate
## still validates profession and can always swap the variant with Shift.
const Bar = preload("res://ui/road_bar.gd")
const Route = preload("res://ui/road_result.gd")
const View = preload("res://view_math.gd")
const TRADE := ["","满弓 38 · 硬直 0.45 秒","满弓 28 · 硬直 0.15 秒","重击 22 · 格挡 0.4 秒","轻击 16 · 格挡 0.8 秒","底伤 14 · 雷爆冷却 4.8 秒","底伤 10 · 雷爆冷却 3 秒"]
const SMITH := Vector2i(27,35)
const GATE := Vector2i(48,55)
const BOARD := Vector2i(46,34)
var alternate := false
var lesson := false
var job := 1
var enabled := false

func clear() -> void:
	alternate = false
	lesson = false
	enabled = false

func kit(shift := false) -> int:
	return [0,3,5,1][clampi(job,1,3)] + int(alternate!=shift)

func handle(shell, code: int) -> bool:
	var here: Vector2i = shell.map_view.here
	match code:
		KEY_F:
			shell._server_move(shell.map_view.approach(SMITH))
		KEY_B:
			if shell._cheb(here,BOARD)>2:
				shell._server_move(shell.map_view.approach(BOARD))
		KEY_G:
			shell._server_move(GATE)
		KEY_E:
			if not shell._near_smith(here):
				return false
			alternate = not alternate
		KEY_F3:
			lesson = not lesson
		_:
			return false
	if code!=KEY_F3:
		lesson = false
	shell._sync_map()
	return true

func panel(c, title: String, line: String, tip: String) -> void:
	var font := ThemeDB.fallback_font
	# Keep the smith's chimney, gate banners and NPC nameplates visible.
	var smith_ahead: bool = c.here.y<=SMITH.y+1 and c._cheb(c.here.x,c.here.y,SMITH.x,SMITH.y)<=3
	var y := 421 if c.here.y>=53 or smith_ahead else 69
	c.draw_rect(Rect2(297,y,686,119),Color("101d29ed"))
	c.draw_rect(Rect2(297,y,4,119),Color("ffce70"))
	c.draw_string(font,Vector2(321,y+33),title,HORIZONTAL_ALIGNMENT_LEFT,645,21,Color("ffce70"))
	c.draw_string(font,Vector2(321,y+68),line,HORIZONTAL_ALIGNMENT_LEFT,645,18,Color("fff3da"))
	c.draw_string(font,Vector2(321,y+100),tip,HORIZONTAL_ALIGNMENT_LEFT,645,17,Color("75ebbd"))

func draw(c) -> void:
	var flags: int = c.road_flags
	var here: Vector2i = c.here
	var loc: Vector2 = c.camera()
	var k := View.K
	var guard := View.design_of(Vector2(46.5,55),loc)
	if guard.distance_to(Vector2(640,360))<940:
		if flags & Route.ROUTE:
			for i in 6:
				var pos := guard+Vector2(-k*(1+i*0.6),8)
				c.draw_line(pos+Vector2(-12,-12),pos+Vector2(12,12),Color("be9566"),9)
	if lesson:
		panel(c,"守卫的演示    /    F3 收起","沿木栅与牛连线站好，等黄线变红再横移。撞栅后趁失衡反击。",Bar.TIP[job]+"    西井也能引导攻击，记得看背后的虚扇。")
	elif c._cheb(here.x,here.y,SMITH.x,SMITH.y)<=3:
		var forge := "G 前往狮门    ·    狮门和井口按住 Shift 可临时换另一件"
		if c.journal.sites&1:
			forge = "“我把穗结打成了饰物。点手记试戴吧，赶路更轻快。”"
		elif c.journal.owned:
			forge = "“每件饰物都有代价。点手记比比看，再去试剑。”"
		panel(c,"铁匠    /    已选 "+Bar.NAMES[kit()]+"    ·    点铁匠切换武器",Bar.NAMES[kit()]+"  "+TRADE[kit()]+"      "+Bar.NAMES[kit(true)]+"  "+TRADE[kit(true)],forge)
	elif c._cheb(here.x,here.y,GATE.x,GATE.y)<=2:
		var news := "粮车快到了。守住它，平原营地就有火可生。"
		if flags & Route.FIRE:
			news = "粮车到了。有人在井下听见车夫喊救命。"
		if flags & Route.WELL:
			news = "西井已清，车夫也回来了。" if flags & Route.DRIVER else "蛛后倒了。再下井时，靠近白茧按住救援 救出车夫。"
		if flags & Route.ROUTE:
			news += "  便道已通。"
		panel(c,"狮门守卫    /    F3 学习引牛",news,"走进门洞或按 PgUp 出城    ·    点交互用"+Bar.NAMES[kit()]+"守车")
	elif c._cheb(here.x,here.y,BOARD.x,BOARD.y)<=2:
		if not c.journal.names.is_empty():
			var trail := "磨坊主    /    粮袋散在农田北边。进平原后点线索 找麦穗。"
			if c.journal.sites&1:
				trail = "车队长    /    狼谷的铜铃没响。沿驿路向东，替我去看看。"
			if c.journal.sites&2:
				trail = "车队长    /    铃里有蛛丝？去采石场找找车轴。"
			if c.journal.sites&4:
				trail = "铁匠    /    车轴上刻了井号。井下甬道还有一把割茧刀。"
			if c.journal.sites&14==14:
				trail = "车队长    /    驿路重开了。铁匠为你留了件饰物，点手记查看。"
			if flags & Route.DRIVER:
				trail = "车夫    /    “从井里出来，我才又听到那串铃声。谢谢你。”" if c.journal.sites&2 else "车夫    /    “有空替我看看狼谷的铜铃，那是女儿给我挂的。”"
			panel(c,"迈锡尼    /    委托看板",trail,"E 交付西井战果 · 需第三本书      I 手记与驿站      G 狮门")
			return
		panel(c,"迈锡尼    /    委托看板","E 交付西井战果，持第三本技能书的冒险者可领取第四本。" if flags & Route.WELL else "E 查看看板。城外平原有狼群、偷粮的田鼠和失踪的车夫。","F 铁匠      G 狮门      F3 守卫的演示")
	elif here==Vector2i(48,28):
		if c.bell.ready and not c.bell.steps&1:
			panel(c,"迈锡尼    /    广场的来信","点击东边的伊娥，走近后接信。也可点「更多」选择拜访的人。","点地面走位    ·    点击狮门出发    ·    点教学学习引牛")
			return
		panel(c,"迈锡尼    /    狮门告急","守住粮车，追查西井的蛛丝。到铁匠处比较武器，或直接出发。","下方可直接前往铁匠、看板和狮门，点手记查看驿站。")
