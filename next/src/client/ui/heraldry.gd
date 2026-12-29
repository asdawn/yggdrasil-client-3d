extends RefCounted
## Class-specific metalwork, drawn in local design units. Each vector is
## rasterized once; numbers, cooldowns and resource levels stay live.
const STYLES := {
	# Metal highlight, shadow, enamel, inset gem, experience, panel tint.
	1:  ["f3c582","895438","372019","ff962b","f59d30","ffe3be"],
	2:  ["edceff","9477bc","23153f","d595ff","bb83ff","c3a0ff"],
	3:  ["e2d998","858443","0b3228","67f2ac","5ec493","b6efac"],
	4:  ["eef2ff","9097c3","191b44","c6dbff","b7a4ff","eef8ff"],
	5:  ["ffadad","975868","361125","ff6685","ec4564","ff8aa0"],
	6:  ["bab6ef","635a9a","151033","a8f9bc","79dab3","967cd9"],
	90: ["f1f4ff","889bbc","0c2b3e","55f5ec","83e0fb","cedfff"]
}
const LIFE := 1
const MANA := 2
const HEART := "M32 35C27 31 18 26 18 18C18 10 27 9 32 15C37 9 46 10 46 18C46 26 37 31 32 35Z"
const STAR := "M32 4L36 16L49 20L36 24L32 37L28 24L15 20L28 16Z"
const SHARD := "M32 4L42 17L32 36L22 17Z"
# Half of each crest. The two resources share a metal, not a silhouette.
const ARMS := {
	1:[
		"M32 12L24 12L18 7L1 4L7 13L15 16L5 14L10 21L19 24L9 22L15 29L26 33L32 39Z",
		"M32 36L29 26L11 10L9 2L3 8L10 14L23 28L17 34L20 37L27 31Z M32 13L18 12L21 21L32 32Z"],
	2:[
		"M31 37Q11 34 10 16L4 20Q6 8 19 4L15 12Q12 25 32 25Z M8 2L10 7L15 9L10 11L8 16L6 11L1 9L6 7Z",
		"M32 37C8 38 4 12 24 3C11 21 25 29 32 27Z M6 5L8 11L12 13L8 15L6 21L4 15L0 13L4 11Z"],
	3:[
		"M32 37Q7 37 2 15Q12 15 20 22Q10 9 17 2Q25 4 32 19Z",
		"M32 38Q5 29 3 9Q10 11 15 19L13 7Q20 9 22 22L26 11Q30 14 32 27Z"],
	4:[
		"M32 37Q9 32 5 18L16 21L8 8L22 14L21 3L32 10Z",
		"M32 37Q22 36 21 29L8 19Q5 3 21 7L23 15L13 12Q14 22 32 24Z"],
	5:[
		"M32 36Q19 18 7 32L9 19L1 6L17 12L22 5L32 21Z",
		"M32 35L8 32L18 27L2 12L16 14L11 2L32 19Z"],
	6:[
		"M32 37Q0 27 8 2L17 15L22 6L32 13Z",
		"M32 38L17 28L1 20L16 12L24 2L32 13L22 20Z"],
	90:[
		"M32 36C13 34 3 21 2 2L20 15L14 3Q29 6 32 23Z",
		"M32 32L18 36L20 29Q8 30 4 23L15 21Q6 17 3 8L21 13L17 4L32 17Z"]
}
const INLAYS := {
	1:["M32 6Q39 11 45 10Q46 28 32 36Q18 28 19 10Q26 11 32 6Z", "M32 3L39 13L35 27L41 27L41 30L34 30L34 36L30 36L30 30L23 30L23 27L29 27L25 13Z"],
	2:["M32 36C14 33 17 20 25 14L26 22Q33 16 30 2Q41 9 39 20L43 15Q52 31 32 36Z", STAR],
	3:["M32 36Q14 21 32 2Q50 21 32 36Z", "M32 1L44 18L35 15L35 25L40 21L40 28L32 37L24 28L24 21L29 25L29 15L20 18Z"],
	4:["M42 6A15 15 0 1 0 47 26A13 13 0 0 1 42 6Z","M32 3Q55 30 32 34Q9 30 32 3ZM32 14L28 24L32 27L36 24Z"],
	5:["M32 3C32 7 21 18 21 24C21 39 43 39 43 24C43 18 32 7 32 3Z","M22 34Q38 27 27 4L45 12L35 13Q42 24 22 34Z"],
	6:["M20 8L32 16L44 8L40 27L32 35L24 27Z","M15 20Q32 0 49 20Q32 40 15 20Z"],
	90:[HEART,SHARD]
}
const FLUTES := {
	1:["M5 8L19 15L24 15M9 18L19 22M14 26L21 29","M7 7L26 26M20 15L26 16"],
	2:["M12 13Q7 27 27 33","M17 10Q9 25 26 33"],
	3:["M6 18Q17 29 28 32M17 6Q18 16 25 21","M8 16Q16 28 28 33M16 13L22 25"],
	4:["M11 22L20 26M16 16L21 19","M11 9Q10 20 23 23"],
	5:["M7 10L18 19L12 21L18 24","M8 15L26 29M15 8L25 17"],
	6:["M11 11L16 24L22 26","M8 20L17 17L14 22L25 30"],
	90:["M5 9Q11 24 28 30M6 18Q13 30 27 32M18 9L23 17","M8 12L21 19M10 24L21 24M23 30L30 28"]
}
const FILIGREE := {
	# Outside edge, engraved line and mineral setting of the left half.
	1:[
		"M210 27H35L5 21H69L48 15H102L83 10H139L169 16H193L210 3Z",
		"M26 23H173L156 20H102L87 17H139L110 12H136L166 18H184L210 8M169 20L180 26L183 23L178 21L186 18L196 26",
		"M172 19L185 16L195 20L183 23Z"],
	2:[
		"M210 5Q195 22 159 14Q124 5 92 16Q64 27 4 23Q47 31 101 23Q163 12 190 29L210 27Z",
		"M40 25Q98 24 108 8Q137 27 193 21M97 24Q150 1 192 23M167 12L173 18L167 24L161 18Z",
		"M109 3L113 12L109 19L105 12Z M152 10L157 16L152 23L147 16Z M181 6L184 14L181 21L178 14Z"],
	3:[
		"M210 15Q181 20 166 5Q142 5 128 16Q106 11 87 18L35 23L6 26Q46 30 93 24Q133 18 151 26L210 28Z",
		"M12 26Q70 26 110 16Q134 11 159 22T200 20M86 22Q116 7 118 9Q115 21 95 23M134 18Q154 1 170 8Q167 20 142 18M160 20Q176 7 191 20",
		"M94 22Q104 12 114 12Q111 19 94 22M144 16Q153 8 166 8Q160 16 144 16M176 19Q180 7 193 10Q188 21 176 19"],
	4:[
		"M210 26H8L90 21L63 16L139 20L123 10L161 17L140 1L185 15L190 6L210 17Z",
		"M40 25L158 23L138 16L186 24L161 11L194 21M204 15H197V22H190",
		"M150 12L170 16L179 22L159 18Z"],
	5:[
		"M210 27H5L113 19L87 10L167 20L128 1L188 16L184 5L210 18Z",
		"M68 23H158L117 17L187 23L155 11L193 19L188 11",
		"M130 17L177 21L157 22ZM159 10L191 17L179 17Z"],
	6:[
		"M210 27H8L100 19Q131 21 123 6Q147 6 153 19Q174 19 166 1Q190 3 194 17L210 8Z",
		"M70 24L141 22L132 11L163 23Q180 21 176 10L195 24",
		"M157 13L163 19L157 25L150 19Z M176 5L189 15L181 19Z"],
	90:[
		"M210 18L198 22Q171 4 145 4L153 12Q126 5 102 9L115 16Q87 12 64 18L78 21L10 25Q67 29 143 24L166 28H210Z",
		"M58 25L133 21L88 18M98 25L158 21L117 11Q159 12 174 24M182 24L158 8Q186 13 194 25",
		"M179 21L192 18L199 25L188 23Z M153 10L164 13L173 21Z"]
}
static var textures := {}

static func style(job: int) -> Array:
	return STYLES.get(job, STYLES[1])

static func metal(job: int) -> Color:
	return Color(style(job)[0])

static func gem(job: int) -> Color:
	return Color(style(job)[3])

static func field(job: int) -> Color:
	return Color(style(job)[2])

static func _path(d: String,fill: String,stroke: String="none",width: float=1.0) -> String:
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"/>' % [d,fill,stroke,width]

static func _paired(half: String,width: int) -> String:
	return half+'<g transform="translate(%d 0) scale(-1 1)">'%width+half+'</g>'

static func _crest(job: int,kind: int) -> String:
	var arm: String = ARMS[job][kind-1]
	var cut: String = INLAYS[job][kind-1]
	var flutes: String = FLUTES[job][kind-1]
	var body := _paired(_path(arm,"url(#gold)","#110f18",2.0)+_path(flutes,"none","#462d29",1.5),64)
	body += _path(cut,"none","#150e1c",5.2)+_path(cut,"url(#jewel)","#fff6d0",2.1)
	if job==1 and kind==LIFE:
		body += _path("M32 10V30M24 17L32 14L40 17","none","#fff1c3",2.1)
	elif job==3 and kind==LIFE:
		body += _path("M32 31V12M32 25L26 19M32 21L37 15","none","#fffbdc",1.6)
	elif job==90 and kind==MANA:
		body += _path("M32 8L35 17L32 31L29 17Z","#ffffff")
	elif job==6:
		body += _path("M32 12L36 20L32 28L28 20Z","#090d18" if kind==MANA else "#ffeab3")
	elif job==5 and kind==MANA:
		body += _path("M31 9L37 14","none","#fff6d0",2)
	else:
		body += _path("M26 18L29 15" if cut==HEART else "M32 13V19","none","#ffffff",2.35)
	return body

static func _crown(job: int) -> String:
	var paths: Array = FILIGREE[job]
	var half := _path(paths[0],"url(#gold)","#090a12",2)
	half += _path(paths[1],"none","#field",1.5)
	half += _path(paths[2],"url(#jewel)","#gold",1)
	var mount := "M210 1L230 18L219 28L210 34L201 28L190 18Z"
	return _paired(half,420)+_path(mount,"url(#gold)","#090a12",1.8)+_path("M210 5L225 18L210 30L195 18Z","#field","#gold")+_path("M210 7L219 18L210 28L201 18Z","url(#jewel)","#gold")+_path("M210 8L209 17L202 18Z","#ffffff")


static func _socket(job: int) -> String:
	var outline: String = {
		1:"M10 2H44L52 10V44L44 52H10L2 44V10Z",
		2:"M27 1L36 4H45L50 9V18L53 27L50 36V45L45 50H36L27 53L18 50H9L4 45V36L1 27L4 18V9L9 4H18Z",
		3:"M2 11Q2 2 11 2H34Q52 2 52 20V43Q52 52 43 52H20Q2 52 2 34Z",
		4:"M27 1Q49 1 51 19V45L44 52H10L3 45V19Q5 1 27 1Z",
		5:"M4 1L17 4H37L50 1L52 42L42 52L27 49L12 52L2 42Z",
		6:"M27 2L41 6L51 2L49 21L53 28L48 44L27 53L6 44L1 28L5 21L3 2L13 6Z",
		90:"M12 4L27 1L42 4L50 12L53 27L50 42L42 50L27 53L12 50L4 42L1 27L4 12Z"
	}[job]
	var detail: String = {
		1:"M4 19V11H11V6H16V10H14M4 35V43H11V48H16V44H14",
		2:"M5 13Q7 7 15 5L8 14ZM6 39L16 49L6 47ZM3 27L6 24L9 27L6 30Z",
		3:"M4 20Q3 5 17 5Q7 10 4 20M5 36Q8 46 19 49Q9 49 5 36",
		4:"M4 25Q8 8 20 6L9 17ZM4 39H8V44H13V49H10Z",
		5:"M5 4L17 8L10 10L6 22ZM6 35L16 48L7 43Z",
		6:"M6 6Q16 12 18 9Q8 16 7 22ZM4 29Q12 46 21 49L8 43Z",
		90:"M4 25L8 11L23 4L13 12ZM4 29L8 43L23 50L13 42Z"
	}[job]
	return _path(outline,"#field","#090d14",4.0)+_path(outline,"url(#well)","url(#gold)",1.5)+_paired(_path(detail,"url(#gold)","#field",.5),54)

# 24-unit silhouettes, keyed by the same skill IDs as the combat HUD.
# Even-odd filling leaves the fine cuts transparent on both lit and locked slots.
const GLYPHS := {
	# 战士 · 裂斩 / 旋风扫 / 跃斩 / 战吼 / 裂地斩 / 圣裁
	101:"M22 2L20 9L11 16L8 13L16 4ZM4 10L14 20L12 22L8 18L4 22L2 20L6 16L2 12Z",
	102:"M1 10Q6 -1 20 5L16 9Q12 4 1 10ZM19 7Q28 18 13 23L12 18Q19 18 19 7ZM9 22Q0 20 2 11L7 12Q4 16 9 22ZM12 8L16 12L12 16L8 12Z",
	103:"M2 14Q0 2 13 1Q5 5 2 14ZM13 3H18L22 15L18 17L10 7ZM8 4L13 1L14 3L9 7ZM16 19L23 16L21 20L12 23ZM1 20L12 18L7 21Z",
	104:"M2 10H6L15 4V20L6 15H2ZM6 16L10 18V22H7ZM17 10L22 5L23 8ZM17 12L24 11V14ZM17 15L23 17L22 20Z",
	105:"M2 15L5 8L10 12L11 2H14L15 12L20 8L22 15L17 14L14 17L17 19L10 24L12 20L8 18L11 16L8 14Z",
	106:"M10 2H14V6H19V9H14V18L12 23L10 18V9H5V6H10ZM8 13L1 8L3 14L8 17ZM16 13L23 8L21 14L16 17Z",
	# 法师 · 火球 / 雷爆 / 流星 / 冰陨 / 烈焰风暴 / 霜之新星
	201:"M20 1L16 9L22 6Q18 27 6 21Q-4 13 11 5L10 10ZM8 13Q2 17 9 19Q14 19 13 13L10 16Z",
	202:"M14 1H21L14 10H22L5 24L10 14H2Z",
	203:"M22 1L14 14Q11 24 4 20Q-3 14 10 9ZM8 13L5 16L8 19L11 16ZM2 11L9 3L12 4ZM13 22L21 12L20 17Z",
	204:"M10 2L15 4L17 12L11 22L6 11ZM11 5L9 11L11 17L13 11ZM18 2L22 7L20 14ZM3 7L7 3L4 16Z",
	205:"M2 10L7 13Q3 7 12 1L11 9Q17 9 17 4Q26 14 14 22L16 17Q21 12 11 11L7 16L12 18L10 23Q1 21 2 10ZM12 13L15 14L12 16Z",
	206:"M11 1H13V8L19 4L20 6L15 10L23 11V13L15 14L20 18L19 20L13 16V23H11V16L5 20L4 18L9 14L1 13V11L9 10L4 6L5 4L11 8ZM12 9L9 12L12 15L15 12Z",
	# 精灵弓手 · 穿云箭 / 箭雨 / 凝神射击 / 风之步 / 贯心箭 / 疾风连射
	301:"M22 2L19 12L17 9L8 18L8 21L2 23L3 18L5 15L6 16L15 7L12 5Z",
	302:"M3 5L7 4L10 13L12 11L10 20L3 14L7 14ZM10 1H13L16 10L18 8L16 17L10 11L13 11ZM16 2H19L21 7L23 5L22 13L17 8L19 8Z",
	303:"M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12ZM5 12A7 7 0 1 0 19 12A7 7 0 1 0 5 12ZM12 6L14 10L18 12L14 14L12 18L10 14L6 12L10 10Z",
	304:"M1 7H13Q19 7 22 2Q22 10 12 11L6 18L4 16L8 11H4ZM13 13L23 10L17 16H12L8 21L6 20Z",
	305:"M12 21Q-3 10 5 6Q9 4 12 8L14 6L17 9L9 17L11 18L19 11L21 10Q23 14 12 21ZM15 2H23V10ZM2 19L6 17L7 20L2 23Z",
	306:"M2 6L13 7L11 3L22 8L12 12L14 9ZM1 13L11 14L9 10L20 15L10 20L12 16ZM2 18H8L6 21H3Z",
	# 神官 · 圣击 / 守护契约 / 净水 / 庇护 / 晨祷 / 群体祝福
	401:"M15 1A11 11 0 1 0 23 16A10 10 0 0 1 15 1ZM18 3L20 7L18 11L16 7Z",
	402:"M12 1L21 5Q23 18 12 23Q1 18 3 5ZM12 5Q2 16 12 18Q22 16 12 5Z",
	403:"M12 1Q24 16 17 21Q12 25 6 20Q0 15 12 1ZM8 11Q4 17 11 19L12 17Q8 17 8 11ZM19 1L20 4L23 5L20 6L19 9L18 6L15 5L18 4Z",
	404:"M1 16Q2 6 10 5L12 1L14 5Q22 6 23 16ZM5 13H19Q12 3 5 13ZM2 18H22V20H2Z",
	405:"M1 15H6Q6 5 12 8Q19 7 18 15H23V18H1ZM6 20H18V22H6ZM10 1H14L12 6ZM3 5L8 7L6 9ZM21 5L18 9L16 7Z",
	406:"M12 1L14 6L20 8L14 10L12 15L10 10L4 8L10 6ZM2 11Q10 13 10 22L5 19ZM22 11Q14 13 14 22L19 19ZM12 17L14 19L12 23L10 19Z",
	# 刺客 · 划影 / 烟幕 / 错步 / 追记 / 断章 / 归鞘
	501:"M1 18Q15 14 18 2L21 5Q15 18 1 18ZM4 21Q14 20 21 9Q19 19 4 21Z",
	502:"M2 19Q-2 12 6 10Q4 2 12 2Q18 2 18 9Q26 10 22 18L18 20H10Q19 17 15 11Q12 7 9 12Q15 10 11 15ZM3 21H9L7 23Z",
	503:"M1 15L11 2L9 11L15 10L5 23L7 14ZM13 7L19 3L17 8L23 7L14 19L16 11Z",
	504:"M1 12Q12 -2 23 12Q12 26 1 12ZM5 12Q12 3 19 12Q12 21 5 12ZM12 7L15 12L12 17L9 12ZM10 1H14L12 4ZM10 23H14L12 20Z",
	505:"M5 3H16L8 11L13 12L4 20ZM19 4V21H8L17 12L12 10ZM1 12L6 11L3 14ZM21 11L24 13L21 15Z",
	506:"M3 20L12 10L15 13L5 22ZM9 6L11 4L20 13L18 15ZM14 5L19 1L22 4L17 8ZM2 12Q0 6 9 2L6 5Z",
	# 术士 · 唤契 / 集火 / 归巢 / 换位 / 分灵 / 合契
	601:"M3 2Q9 9 12 4Q15 9 21 2L20 11L17 19L12 23L7 19L4 11ZM6 10L8 15L11 14ZM18 10L16 15L13 14ZM12 15L10 19H14Z",
	602:"M12 1Q14 8 17 10L17 7Q27 23 12 22Q0 22 6 10L8 14ZM12 10L9 18L12 20L15 18ZM1 3L9 6L3 9ZM23 3L15 6L21 9Z",
	603:"M1 12L12 2L23 12L20 14L12 7L4 14ZM4 15L12 20L20 15L18 21L12 23L6 21ZM12 10L16 14L12 18L8 14Z",
	604:"M2 12Q4 3 15 4V1L22 7L14 11L15 7Q8 6 2 12ZM22 12Q20 21 9 20V23L2 17L10 13L9 17Q16 18 22 12Z",
	605:"M12 1L16 6L12 11L8 6ZM5 10L10 15L5 21L1 15ZM19 10L23 15L19 21L14 15ZM12 15L14 20L12 24L10 20Z",
	606:"M12 2L20 12L12 22L4 12ZM12 6L8 12L12 18L16 12ZM1 6L5 12L1 18ZM23 6L19 12L23 18ZM12 9L14 12L12 15L10 12Z",
	# 拉丝媞雅拉 · 连斩 / 穿步 / 回锋 / 月弧 / 返身 / 星辉觉醒
	9001:"M2 2L7 4L18 15L20 13L22 15L20 17L23 20L20 23L17 20L15 22L13 20L15 18L4 7ZM22 2L20 7L16 11L13 8L17 4ZM2 14L4 13L6 15L8 13L11 16L9 18L11 20L9 22L7 20L4 23L1 20L4 17Z",
	9002:"M1 11L12 10L10 4L23 12L10 20L12 14ZM3 5L9 7L7 9ZM3 19L9 17L7 15Z",
	9003:"M2 14Q2 3 14 4L12 1L21 5L13 11L14 7Q8 6 2 14ZM22 9Q22 22 4 22L12 18L9 16L17 15Z",
	9004:"M18 2Q8 6 11 14Q14 21 22 15Q14 29 4 18Q-3 5 18 2ZM18 5L19 9L23 10L19 11L18 15L17 11L13 10L17 9Z",
	9005:"M11 1L14 4L11 7L8 4ZM2 9L13 8L20 13L13 11L11 15L17 22L10 18L3 22L8 14L9 11ZM16 5Q26 9 19 20L21 14Z",
	9006:"M12 0L15 9L24 12L15 15L12 24L9 15L0 12L9 9ZM12 7L10 12L12 17L14 12ZM3 3L8 5L6 7ZM21 3L18 7L16 5ZM3 21L8 19L6 17ZM21 21L18 17L16 19Z"
}

static func _make(job: int,key: String,skill_id: int=0) -> Texture2D:
	if not STYLES.has(job):
		job = 1
	var cache_key := str(job)+key+str(skill_id)
	if textures.has(cache_key):
		return textures[cache_key]
	var colors := style(job)
	var cut := Vector2i(64,40)
	var body: String
	var light: String = colors[3]
	var dark: String = colors[2]
	match key:
		"skill":
			cut = Vector2i(24,24)
			body = '<path d="%s" fill="#fff" fill-rule="evenodd"/>' % GLYPHS[skill_id]
		"crown":
			cut = Vector2i(420,36)
			body = _crown(job)
		"socket":
			cut = Vector2i(54,54)
			body = _socket(job)
		"life","mana":
			var life := key=="life"
			light = "ff785b" if life else "67f3ff"
			dark = "ad0024" if life else "1244c2"
			body = _crest(job,LIFE if life else MANA)
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">
<defs>
 <linearGradient id="gold" x2="0" y2="1">
 <stop stop-color="#%s"/><stop offset=".28" stop-color="#fff7dd"/><stop offset=".54" stop-color="#%s"/><stop offset=".8" stop-color="#%s"/><stop offset="1" stop-color="#%s"/>
 </linearGradient>
 <linearGradient id="jewel" x2=".25" y2="1">
 <stop stop-color="#ffffff"/><stop offset=".32" stop-color="#%s"/><stop offset=".8" stop-color="#%s"/><stop offset="1" stop-color="#%s"/>
 </linearGradient>
 <linearGradient id="well" x2="0" y2="1">
 <stop stop-color="#080c13"/><stop offset="1" stop-color="#%s"/>
 </linearGradient>
</defs>""" % [cut.x,cut.y,cut.x,cut.y,colors[0],colors[1],colors[0],colors[1],light,dark,light,colors[2]]
	svg += body.replace('"#field"','"#'+colors[2]+'"').replace('"#gold"','"#'+colors[0]+'"')+"</svg>"
	var image := Image.new()
	if image.load_svg_from_string(svg,3.0)!=OK:
		push_error("HUD vector failed: "+cache_key)
		return null
	image.generate_mipmaps()
	textures[cache_key] = ImageTexture.create_from_image(image)
	return textures[cache_key]

static func glyph(c: Control,job: int,id: int,p: Vector2,tint: Color) -> void:
	var tex := _make(job,"skill",id)
	if tex:
		c.draw_texture_rect(tex,Rect2(p-Vector2(13,13),Vector2(26,26)),false,tint)

static func crest(c: Control, job: int, kind: int, center: Vector2, width: float) -> void:
	var size := Vector2(width,width*.625)
	var tex := _make(job,"life" if kind==LIFE else "mana")
	if tex:
		c.draw_texture_rect(tex,Rect2(center-size*.5,size),false)

static func socket(c: Control,job: int,box: Rect2) -> void:
	var tex := _make(job,"socket")
	if tex:
		c.draw_texture_rect(tex,box,false)

static func crown(c: Control,job: int,center: Vector2,width: float) -> void:
	var tex := _make(job,"crown")
	var size := Vector2(width,width*36./420.)
	if tex:
		c.draw_texture_rect(tex,Rect2(center-size*.5,size),false)

static func rail(c: Control,job: int,box: Rect2,offset: float=0.0) -> void:
	var edge := metal(job)
	var inset := field(job)
	var light := gem(job)
	var a := box.position+Vector2(0,3)
	var b := Vector2(box.end.x,a.y)
	c.draw_rect(box.grow(-4),Color(inset,.65))
	c.draw_line(a,b,edge,2)
	c.draw_line(a+Vector2(0,2),b+Vector2(0,2),Color("080c14"),2)
	c.draw_line(a+Vector2(0,5),b+Vector2(0,5),Color(light,.56),1)
	for side in [-1,1]:
		var start: float = box.get_center().x+offset+side*193
		var end: float = box.get_center().x+side*424
		c.draw_line(Vector2(start,a.y),Vector2(end,a.y),light,2)
		for x in [start,end]:
			c.draw_circle(Vector2(x,a.y),4,Color("081017"),true,-1,true)
			c.draw_circle(Vector2(x,a.y),3,edge,true,-1,true)
			c.draw_circle(Vector2(x,a.y),1.8,light,true,-1,true)
	crown(c,job,Vector2(box.get_center().x+offset,a.y-5),340)
