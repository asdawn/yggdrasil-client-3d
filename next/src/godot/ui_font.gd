# P6 C1-5：客户端唯一的字体入口。
#
# UI 控件（Label/Button/RichTextLabel）不需要引用它——`project.godot` 的
# `gui/theme/custom` 指向 `assets/fonts/ui_theme.tres`，全局 default_font 已经生效。
# 需要它的是 **CanvasItem 的 draw_string**：那条路径不查 Theme，只用传进去的字体，
# 原来传的是 `ThemeDB.fallback_font`（=系统字体），于是"背包有字、地上飘字是豆腐"，
# 而且换台机器时两者行为不一致。所以世界层画字一律走这里这一个字体。
extends RefCounted

const FONT: Font = preload("res://assets/fonts/reliquia_ui.otf")


# --fontcheck=帧 的取证口径。关键是 has_char：它只查**这个字体自己**的字库（本字体没配
# fallbacks），不走引擎的系统回落，所以"子集真带/真不带某个字形"是硬结论，
# 而不是"在这台开发机屏幕上看着有字"。in 是阳性对照，out 是阴性对照——
# 没有阴性对照，一个"永远返回 true"的实现也能骗过这条打印。
static func describe() -> String:
	var f: Font = FONT
	if f == null:
		return "FONT missing=res://assets/fonts/reliquia_ui.otf"
	# in：三个冷门字只在本仓库文案里出现；out：U+9FBF/U+28000 故意不在子集里。
	# 注意 out 的字**不能写成字面量**——mkfont.py 扫的就是本仓库的 .gd，
	# 写出来下一轮重切子集就把它收进去了，阴性对照当场失效。所以用码位构造。
	var in_probe := "遗霜塔"   # 遗迹传说 / 霜鸣谷 / 登衡塔——都是表里真有的词
	var out_probe: String = String.chr(0x9FBF) + String.chr(0x28000)
	var miss_in := ""
	for i in in_probe.length():
		if not f.has_char(in_probe.unicode_at(i)):
			miss_in += in_probe[i]
	var hit_out := ""
	for i in out_probe.length():
		if f.has_char(out_probe.unicode_at(i)):
			hit_out += out_probe[i]
	return "FONT path=%s type=%s h12=%d in=%s missing_in=%s out=%s leaked_out=%s" % [
		f.resource_path, f.get_class(), f.get_height(12), in_probe,
		(miss_in if miss_in != "" else "none"),
		out_probe, (hit_out if hit_out != "" else "none")
	]
