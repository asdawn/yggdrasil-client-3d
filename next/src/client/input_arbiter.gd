class_name NextInput
extends RefCounted

## U01 的意图顺序。标签优先于交互，交互优先于敌人，敌人优先于地面。

const LOCK_MS := 400


static func intent(tag: bool, interact: bool, enemy: bool, ground: bool, shift: bool, pickup: bool) -> String:
	if pickup:
		return "pickup"
	if shift:
		return "stay"
	if tag:
		return "tag"
	if interact:
		return "interact"
	if enemy:
		return "attack"
	if ground:
		return "move"
	return ""


static func lock_on_second(first_ms: int, second_ms: int) -> bool:
	var gap := second_ms - first_ms
	return gap >= 0 and gap <= LOCK_MS


static func note(log: PackedStringArray, ms: int, name: String) -> void:
	log.append("%d %s" % [ms, name])


static func blur(held: Dictionary) -> void:
	held.clear()


static func hero_card(keys: PackedStringArray) -> bool:
	var want := PackedStringArray(["up", "up", "down", "down", "left", "right", "left", "right", "a", "b", "a", "b"])
	if keys.size() < want.size():
		return false
	var start := keys.size() - want.size()
	for i in want.size():
		if keys[start + i] != want[i]:
			return false
	return true
