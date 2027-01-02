extends RefCounted
## Entries use the catalogue's outfit ID. A chest and a leg item pick
## independently, including broken pieces. Never infer coverage from defence.
const PATTERNS := {
	1001:["Vest Band","Pennon Hose","a8b3bd"], # 白垩
	1020:["Scale Gorget","Cuisses","516484"], # 铁誓
	1040:["Scale Gorget Sleeve","Pennon Hose","343f64"], # 城垒
	1060:["Point Gorget","Blade Cuisses","234990"], # 蓝狮
	1080:["Vest Yoke Sleeve","Veil Hose","73b2bf"], # 晨钟
	1100:["Scale Yoke Band","Blade Hose","477bb2"], # 远征
	1120:["Scale Gorget Sleeve","Pennon Cuisses","304779"], # 王权
	1140:["Vest Gorget","Veil Cuisses","bbc6d4"], # 天秤
	1160:["Point Gorget Band","Pennon Cuisses","71b1e2"], # 破晓
	1180:["Scale Gorget","Blade Cuisses","3d4c93"], # 圣裁
	1200:["Scale Gorget Sleeve","Veil Cuisses","587eb9"], # 不落王冠
	2001:["Band","Blade","e47990"], # 蔷薇
	2020:["Sash","Braid","e12c4c"], # 绯刃
	2040:["Point Gorget","Tail","d2cdd7"], # 银隼
	2060:["Vine Band","Blade Braid","da5528"], # 朱鸢
	2080:["Vest","Pennon","a579c6"], # 流霞
	2100:["","Blade Braid","951630"], # 血月
	2120:["Point Band","Petal","f2465e"], # 赤莲
	2140:["Sash Gorget","Pennon Cuisses","eb9c55"], # 逐日
	2160:["Scale Gorget Sleeve","Pennon Cuisses","83253c"], # 龙心
	2180:["Point","Tail Braid","ed623c"], # 凤羽
	2200:["Scale Gorget","Pennon Cuisses","b52c55"], # 暮焰女皇
	3001:["Vest Yoke","Robe","7769b2"], # 抄录
	3020:["Vest Bell","Veil Hose","9984c7"], # 雾灯
	3040:["Vest Yoke Sleeve","Pennon Hose","434975"], # 夜读
	3060:["Point Yoke Bell","Robe","7962c1"], # 星盘
	3080:["Sash Yoke","Veil Hose","254cae"], # 幽蓝
	3100:["Vest Yoke Bell","Robe Hose","704798"], # 奥秘
	3120:["Point Gorget Sleeve","Tail Hose","4b3a83"], # 蚀月
	3140:["Vest Gorget Bell","Robe","6967c4"], # 天象
	3160:["Vine Yoke Sleeve","Veil Hose","7894d5"], # 以太
	3180:["Vest Yoke","Tail Hose","422975"], # 星渊
	3200:["Vest Yoke Bell","Robe","b19adb"], # 永昼贤者
	4001:["Band","","81aa43"], # 幼芽
	4020:["Sash","Tail","43aaa0"], # 溪羽
	4040:["Vest Band","Petal Hose","2d7353"], # 林歌
	4060:["Vine","Tail Braid","809850"], # 鹿鸣
	4080:["Point Sleeve","Petal","52898c"], # 青岚
	4100:["Vine Band","Petal","19b8a0"], # 春汐
	4120:["Vest Yoke","Petal Hose","178256"], # 翡翠
	4140:["","Tail Braid","75aa8a"], # 风语
	4160:["Vest Sleeve","Pennon Hose","448543"], # 苍翠
	4180:["Point Band","Blade Braid","a9b959"], # 月桂
	4200:["Vest Yoke Band","Petal Cuisses","16875f"], # 世界树冠
	5001:["Vest Yoke","Veil","efd5ad"], # 祈愿
	5020:["Vest Sleeve","Robe","ffeac7"], # 白烛
	5040:["Sash Yoke Bell","Veil","a2bfc9"], # 圣水
	5060:["Vest Yoke Sleeve","Robe Hose","e6ab68"], # 晨祷
	5080:["Point Yoke","Pennon Hose","e0a129"], # 金穗
	5100:["Vine Yoke","Veil","e7c5df"], # 浮光
	5120:["Vest Bell","Robe Hose","e8c582"], # 礼赞
	5140:["Vest Yoke Bell","Veil Hose","d29d61"], # 天启
	5160:["Point Gorget Bell","Robe","dec6a3"], # 颂歌
	5180:["Vest Yoke Sleeve","Veil","dfac92"], # 恩典
	5200:["Vest Yoke Bell","Robe Hose","f5d69c"], # 长明圣堂
	6001:["Sash","Hose","363c50"], # 行夜
	6020:["Vest Band","Braid","522f4c"], # 暗巷
	6040:["Point","Tail Hose","2c2b46"], # 鸦影
	6060:["Vest Yoke Sleeve","Hose","516574"], # 寂声
	6080:["Band","Tail Braid","3a5e56"], # 毒牙
	6100:["Sash Yoke Band","Blade Hose","273859"], # 黑潮
	6120:["Vest Yoke","Braid","3b3247"], # 无痕
	6140:["Point Sleeve","Blade Braid","612f40"], # 断魂
	6160:["Vest Gorget","Pennon Hose","626474"], # 灰烬
	6180:["Point Yoke Band","Tail Hose","46384e"], # 终幕
	6200:["Vest Gorget Sleeve","Blade Hose","241f48"], # 深渊行刑
	7100:["Vest Band","Tail Hose",""], # 罗宾汉·绿林猎装
	8100:["Vest Yoke Sleeve","Robe",""], # 南丁格尔·白灯礼服
	9120:["Vest Gorget Bell","Veil Hose",""], # 柏拉图·星图长衣
	10120:["Sash Band","Blade Braid",""], # 卡蒙斯·雷羽战装
	11140:["Point Yoke Bell","Veil",""], # 史黛拉·霍华德·冰光羽衣
	12140:["Vine Bell","Petal Hose",""], # 赵灵儿·莲池仙衣
	13160:["Vest Yoke Sleeve","Robe Hose",""], # 甘道夫·灰旅法袍
	14160:["Point Gorget","Blade Braid",""], # 拉丝媞雅拉·月白剑装
	15180:["Vine Yoke Bell","Tail",""], # 阿库娅·潮歌法衣
	16200:["Vest Gorget Bell","Robe Hose",""], # 厄里斯·金秤祭服
}
const SHADER=preload("res://assets/outfit_cuts.gdshader")
const METAL:=["Scale","Gorget","Point","Cuisses","Blade"]
static var materials:Dictionary={}

# These meshes use the same skin and skeleton as the fitted chest and hips.
var parts:Dictionary={}
var crest:MeshInstance3D
var hem:MeshInstance3D
var selected:Dictionary={4:[],6:[]}

func register(part:MeshInstance3D) -> void:
	parts[String(part.name).trim_prefix("Cut")]=part
	part.visible=false

func remove(slot:int) -> void:
	if slot==6 and hem:
		hem.material_override=null
	if slot==4 and crest:
		crest.visible=false
		crest=null
	for part in selected[slot]:
		part.visible=false
	selected[slot].clear()

static func palette(outfit:int,base:Color) -> Color:
	if not PATTERNS.has(outfit) or PATTERNS[outfit][2]=="":
		return base
	return base.lerp(Color(PATTERNS[outfit][2]),.69)

static func pattern(outfit:int,slot:int,tpl:int) -> String:
	if tpl==1090002 and slot==4:
		return "Vest Yoke Bell"
	if not PATTERNS.has(outfit):
		return ""
	return PATTERNS[outfit][0 if slot==4 else 1]

static func material(key:String,tint:Color,good:bool,outfit:=0) -> ShaderMaterial:
	var metallic:=key in METAL
	var piping:=key in ["Hem","Robe","Tail","Pennon","Veil","Petal","Blade"]
	var id:=tint.to_html(false)+str(metallic)+str(good)+str(piping)+str(outfit)
	if not materials.has(id):
		var mat:=ShaderMaterial.new()
		mat.shader=SHADER
		mat.set_shader_parameter("dye",tint)
		mat.set_shader_parameter("metal_piece",metallic)
		mat.set_shader_parameter("intact",good)
		mat.set_shader_parameter("piping",piping)
		mat.set_shader_parameter("series",int(outfit/1000))
		mat.set_shader_parameter("facets",float(5+(outfit%1000/20+outfit/1000)%5))
		var grain:="metal" if metallic else ("leather" if outfit/1000 in [4,6,7,10] else "damask")
		mat.set_shader_parameter("grain",preload("res://assets/finish.gd").swatch(grain))
		materials[id]=mat
	return materials[id]

func fit(slot:int,outfit:int,tpl:int,tint:Color,good:bool,profile:int) -> void:
	if slot==4:
		crest=parts.get("Mark%d"%profile)
		if crest:
			crest.material_override=material("Gorget",tint.lightened(.42),good)
			crest.visible=true
	var names:=pattern(outfit,slot,tpl).split(" ",false)
	if slot==6 and hem:
		hem.visible=not ("Robe" in names and parts.has("Robe"))
		hem.material_override=material("Hem",tint,good,outfit)
	for key in names:
		if parts.has(key):
			var part:MeshInstance3D=parts[key]
			part.material_override=material(key,tint,good,outfit)
			part.visible=true
			selected[slot].append(part)
