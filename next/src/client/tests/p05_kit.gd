extends SceneTree
const Bar = preload("res://ui/road_bar.gd")
const Summary = preload("res://lab/run_summary.gd")
var checks := 0
var fails := 0

func check(ok: bool) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("Kit FAIL ",checks)

func _initialize() -> void:
	var names := {}
	var summary := Summary.new()
	for id in range(1,7):
		var name := Bar.bind_kit(id)
		check(name != "未选" and not names.has(name))
		names[name] = true
		summary.finish_run(90,3,2,1,3,id==2,name)
		summary.restart()
		check(summary.compare_previous().contains(name))
	var p := {"Kit":{"Job":1, "GuardWindow":16},"Work":0,"Guard":8,"Recovery":0,"Cooldown":40,"Power":0,"Charge":0}
	check(Bar.show_recovery(p).contains("格挡") and Bar.progress(p)==0.5)
	check(Bar.show_cooldowns(p).contains("2.00"))
	p.Kit.Job = 2
	p.Guard = 0
	p.Cooldown = 0
	check(Bar.show_cooldowns(p).contains("缺火层"))
	p.Power = 3
	check(Bar.progress(p)==1.0 and Bar.show_cooldowns(p).contains("就绪"))
	p.Kit.Job = 3
	check(Bar.show_cooldowns(p).contains("半蓄"))
	p.Charge = 12
	check(Bar.progress(p)==0.5 and Bar.show_cooldowns(p).contains("就绪"))
	check(Bar.show_cooldowns(p,"aim").contains("等待红线"))
	p.Kit.Cooldown = 55
	check(Bar.cost(p).contains("2.75") and Bar.cost(p).contains("半蓄"))
	p.Kit.Job = 2
	check(Bar.cost(p).contains("全部火层"))
	p.Kit.Job = 1
	check(Bar.cost(p).contains("0.80"))
	print("Kit checks=%d fails=%d" % [checks,fails])
	quit(1 if fails else 0)
