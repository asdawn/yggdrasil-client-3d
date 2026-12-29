extends RefCounted
## The Bell Road. Numbers select a person or landmark, Enter walks or acts.
const BIT := 1 << 24
const VIEW := 0x518e
const Art = preload("res://view/journey_art.gd")
const Grid = preload("res://view_math.gd")
const Route = preload("res://ui/road_result.gd")
const LETTER := 1
const INN := 2
const BREAD := 4
const BELL := 8
const REPORT := 16
const AXLE := 32
const SCOUT := 64
const CACHE := 128
const HOME := 256
const WATCH := 512
const TOWN := [Vector2i(51,28),Vector2i(46,55),Vector2i(44,28),Vector2i(53,34),Vector2i(57,29),Vector2i(27,35),Vector2i(46,34),Vector2i(32,34),Vector2i(50,55)]
const NAMES := ["伊娥","提蒙","克莱娅","狄翁","达芙妮","墨隆","菲洛","妮刻","阿戈","伤员","农田营地","旧水道","弥隆"]
const JOBS := ["车夫之女","狮门守卫","磨坊主","酒馆主人","药商","铁匠","委托看板","石匠","车夫","倾覆的哨车","担架交接","废墟石龛","导师"]
const MENTOR := 12
const MENTOR_CELL := Vector2i(38,30)
const MARKS := [Vector2i(32,32),Vector2i(8,32),Vector2i(416,32)]
const ERRORS := ["","还没到跟前。按回车寻路。","进度有变化，请再试一次。","条件未满足或已经办妥。","没赶上，回到哨车旁可以再试。","背包已满，没有扣除铜片。"]
const RECEIPTS := ["接下家书。信封里有一枚旧铜片。","记下暗号。东边采石场的石龛藏着东西。","炉火重燃。酒馆备下免费热汤。","铜铃又响了。伊娥送来两枚铜片。","看板挂起了新的寻路图。铜片 +2","修好车轴。铁匠可用它改造武器。","小生命药已入包。","小法力药已入包。","扶起斥候！45 秒内送到西营。","斥候安然抵达，铜片 +2。","石龛开启，铜片 +3。","阿戈把家书折好，收进腰带。","提蒙把狮门的旧铆钉递给你。","热汤下肚。生命与法力已恢复。"]
var workshop := false
var recipe := 0
var ready := false
var opened := false
var choice := 0
var steps := 0
var bronze := 0
var rev := 0
var forged := 0
var tempered := 0
var socket := 0
var vaults := 0
var best := 0
var escort_until := 0
var message := ""
var expires := 0
var last_map := ""

func apply(s, body: PackedByteArray) -> bool:
	if not s.live_scene or body.size()!=72 or s._u32_of(body,1)!=s.live_scene:
		return false
	var fields: Dictionary = s._fields(body)
	for i in range(1,13):
		if not fields.has(i) or fields[i].size()!=4:
			return false
	var v := [0]
	for i in range(1,13):
		v.append(s._u32_of(body,i))
	if v[2]<rev or v[3]>1023 or (v[3]&steps)!=steps or v[4]>9999 or v[5]>7 or (v[6]&v[5])!=v[6] or v[7]>3:
		return false
	if (v[7] and not (v[5]&(1<<(v[7]-1)))) or v[10]>900 or (v[11]!=0 and (v[11]<16 or v[11]>39)) or v[12]>=ERRORS.size():
		return false
	if (v[5]&forged)!=forged or (v[6]&tempered)!=tempered or v[8]<vaults or (v[8]==0)!=(v[9]==0) or (best>0 and v[9]>best):
		return false
	# Duplicate answers may update the escort clock, never a purchase or reward.
	if ready and v[2]==rev and v.slice(3,10)!=[steps,bronze,forged,tempered,socket,vaults,best]:
		return false
	ready = true
	rev = v[2]
	steps = v[3]
	bronze = v[4]
	forged = v[5]
	tempered = v[6]
	socket = v[7]
	vaults = v[8]
	best = v[9]
	escort_until = Time.get_ticks_msec()+v[10]*50
	if v[11]:
		if v[12]:
			note(ERRORS[v[12]])
		else:
			note(RECEIPTS[v[11]-16] if v[11]<30 else "工坊已更新，下一场战斗生效。")
			s.map_view.sound.cue("loot")
			if v[11]==24:
				choice = 10
	return true

func note(value: String) -> void:
	message = value
	expires = Time.get_ticks_msec()+4800

func carrying() -> bool:
	return Time.get_ticks_msec()<escort_until

func unlocked(c) -> bool:
	return ready and (c.road_flags&Route.WELL!=0 or steps&CACHE!=0)

func record() -> String:
	return "尚未挑战" if not vaults else "通过 %d 次    最快 %.1f 秒" % [vaults,best/20.0]

func objective(c) -> String:
	if carrying():
		return "护送斥候   %d 秒    点「更多」选农田营地交接" % ceili((escort_until-Time.get_ticks_msec())/1000.0)
	if not steps&LETTER:
		return "车夫阿戈失踪了。点「更多」找伊娥，接下她的家书。"
	if c.road_flags&Route.DRIVER:
		if not steps&HOME:
			return "阿戈已获救。把家书交给狮门旁的他。"
		if not steps&REPORT:
			return "到看板找菲洛，留下你走过的路。"
		return "驿路已经重开。在营地点「更多」经旧水道挑战铜螯守闸者。"
	if c.road_flags&Route.WELL and not steps&REPORT and steps&BELL:
		return "找到铜铃后可向看板报信。重返西井仍有机会救人。"
	if not c.road_flags&Route.FIRE and c.map_key=="royalia":
		return "点狮门前往，再点交互护送粮车。铜铃在狼谷，西井有活口。"
	return "在营地点下井。蛛后拖茧时停手，靠近白茧按住救援 救阿戈。"

func choices(c) -> Array:
	if c.map_key=="royalia":
		return range(9 if c.road_flags&Route.DRIVER else 8)
	if c.map_key=="grassland":
		return [9,10,11]
	if c.map_key in ["sylvan","arcana"]:
		return [6]
	return []

const CITY_TRADERS := {
	"sylvan": {4:["苔歌","林冠还挂着晨露。带上这瓶药，再进荆棘林地吧。"],
		5:["橡心","听，橡木还在回响。让我看看你的弓弦和甲片。"]},
	"arcana": {4:["星砂","星盘又转过了一刻。去暮影荒原前，记得补足法力。"],
		5:["铸曜","把兵刃放在晶光下，最细的裂纹也会显出来。"]}
}

func contact_name(key: String,i: int) -> String:
	if key in ["royalia","grassland"]:
		return NAMES[i]
	return CITY_TRADERS.get(key,{}).get(i,[""])[0]

func at(i: int) -> Vector2i:
	if i==MENTOR:
		return MENTOR_CELL
	return TOWN[i] if i<9 else MARKS[i-9]

func nearest(c) -> int:
	var pick := -1
	var best_d := 3
	for i in choices(c):
		var d: Vector2i = c.here-at(i)
		var dist := maxi(absi(d.x),absi(d.y))
		if dist<best_d:
			best_d = dist
			pick = i
	return pick

func select(c, i: int) -> void:
	choice = i
	workshop = false
	last_map = c.map_key
	opened = true
	message = ""
	c.journal.opened = false
	c.chart.opened = false
	c.queue_redraw()

func near(c) -> bool:
	var d: Vector2i = c.here-at(choice)
	return maxi(absi(d.x),absi(d.y))<=2

func send(s, action: int) -> void:
	var body: PackedByteArray = s._u32(1,s.live_scene)+s._u8(2,action)+s._q(3,rev)
	s._send(0x510d,body)

func key(s, code: int) -> bool:
	if not ready:
		return false
	var c = s.map_view
	var options := choices(c)
	if not opened:
		if code!=KEY_J:
			return false
		var pick := nearest(c)
		if carrying():
			pick = 10
		elif pick<0 and options.size():
			pick = options.back() if c.map_key=="grassland" and c.here.x>=192 else options[0]
		select(c,pick)
		return true
	if code in [KEY_J,KEY_ESCAPE] or last_map!=c.map_key:
		workshop = false
		opened = false
		return true
	if code>=KEY_1 and code<KEY_1+options.size():
		select(c,options[code-KEY_1])
		return true
	if choice<0 or choice not in options:
		return true
	if not near(c):
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			opened = false
			s._server_move(c.approach(at(choice)))
		return true
	if choice==5 and workshop:
		preload("res://ui/workshop.gd").use(s,code)
		return true
	if choice==5 and code==KEY_X:
		workshop = true
		message = ""
		return true
	if choice==4 and code==KEY_X and bronze>0:
		send(s,23)
	if code in [KEY_ENTER,KEY_KP_ENTER]:
		var action: int = talk(c)[2]
		if action>0:
			send(s,action)
		elif choice==5:
			c.guide.alternate = not c.guide.alternate
			s._sync_map()
	return true

# Two lines of speech, server action, button text.
func talk(c, index := -1) -> Array:
	var f: int = c.road_flags
	var clues: int = c.journal.sites
	match choice if index<0 else index:
		MENTOR:
			return ["练剑的手，也可以重新学会拉弓。","先试试新的分配，定下后再给我一份逆衡露水。",0,"属性重配"]
		0:
			if not steps&LETTER:
				return ["父亲出城那天，马颈上系着我的铜铃。","他从来不会误了晚饭。能替我带封信吗？",16,"接下家书   +1 铜片"]
			if clues&2 and not steps&BELL:
				return ["是它！铃舌上有我刻的那只燕子。","你留着信。我还在等他回家念给我听。",19,"归还铜铃   +2 铜片"]
			return ["我听见他的脚步了。今晚要多摆一副碗筷。" if f&Route.DRIVER else "过了农田向东走，铜铃应该还在狼谷。","随身的信别弄湿了，里面夹着一片月桂叶。",0,"已接下家书"]
		1:
			return ["阿戈用车轮替我挡过箭。我也得替他守一次门。","引牛撞栅，锁线变红后横移。别让它撞上车。",28 if f&Route.FIRE and not steps&WATCH else 0,"领取护车酬谢" if f&Route.FIRE and not steps&WATCH else "门边按 E 守车"]
		2:
			return ["麦子被人从袋里撒出来，一路指向北边。","替我捎一穗回来，狄翁就肯重新开炉。" if not steps&BREAD else "炉火升起来了。到酒馆喝碗热汤吧。",18 if clues&1 and not steps&BREAD else 0,"把麦穗交给磨坊" if clues&1 and not steps&BREAD else "农田按 N 找麦穗"]
		3:
			if not steps&INN:
				return ["阿戈喝醉了就念那句话——水向高处流。","采石场车轴往东，石龛就认这句暗号。",17,"记下暗号"]
			return ["车轴上有门栓的印子。老水道还通着。","炉上有汤，第一碗我请。" if steps&BREAD else "磨坊还没送麦子来，炉是冷的。",29 if steps&BREAD else 0,"喝汤恢复" if steps&BREAD else "帮磨坊找回麦穗"]
		4:
			return ["一片旧铜，一瓶药。红瓶治伤，蓝瓶回魔。","把多余的铜片留给墨隆，他能做更好的东西。",22 if bronze else 0,"买生命药   1 铜片"]
		5:
			return ["阿戈的车轴是我打的，钢里有一道细细的蓝。","平原带回的旧铜可以做成武器上的嵌件。",0,"换用另一把武器"]
		6:
			if c.map_key!="royalia":
				return ["带上十次狩猎的记录和五枚兽牙。","在这里领取第二本技能书，十级后可绑定。",0,"本地猎证"]
			return ["这行字原来是‘阿戈，逃役’。我刮掉了。","有人听见他在井下呼救。带人或铜铃回来吧。" if not steps&REPORT else "我把安全的路画在看板上。后来人会记得。",20 if steps&LETTER and f&Route.WELL and (f&Route.DRIVER or steps&BELL) and not steps&REPORT else 0,"写下证词   +2 铜片" if not steps&REPORT else "证词已存档"]
		7:
			return ["采石场的石槽里有辆翻倒的车。","找回半截车轴，我就知道哪座闸门出事了。",21 if clues&4 and not steps&AXLE else 0,"修复车轴" if not steps&AXLE else "闸门已定位"]
		8:
			return ["我割开粮袋给你们留了条路。","伊娥的信？我这双手还在抖，你替我拆吧。" if not steps&HOME else "这片月桂叶，是她出生那年我栽的。",27 if steps&LETTER and not steps&HOME else 0,"递出家书" if not steps&HOME else "家书已送达"]
		9:
			return ["翻倒的车下伸出一只手，指向西边的火光。","45 秒内送到农田西营。倒下、换图或掉线要重来。",24 if not steps&SCOUT and not carrying() else 0,"扶起伤员" if not steps&SCOUT else "哨车已空"]
		10:
			return ["营地里有人正在把两支长矛绑成担架。","终于有人回来了。快，把他放在这里！" if carrying() else "沿路向东，在破车旁找找失踪的斥候。",25 if carrying() else 0,"交给医师   +2 铜片" if carrying() else "营地待命"]
		11:
			return ["石槽深处传来水声。门上凿着半枚轮印。","把车轴嵌进去，念出狄翁教的暗号。",26 if clues&4 and steps&INN and not steps&CACHE else 0,"打开石龛   +3 铜片" if not steps&CACHE else "石龛已经空了"]
	return ["井壁上有一行歪斜的刻字。","“燕子往北飞，水向高处流。”",0,"回营地按 Q 挑战蛛后"]
