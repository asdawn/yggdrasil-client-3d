# 由 dataspec.ExportRuneSettings 从 settings/dataspec_next/runes/runes.toml 转写。勿手改。
class_name NextRuneSettings
extends RefCounted

const SOCKETS := 2
const QUALITY := 1
const BIND := 1
const POWDER := 2000008

const RUNES := {
  2000031: {key="r1", name="风痕", group="bow", stat="haste_bp", value=100},
  2000032: {key="r2", name="空鸣", group="bow", stat="hit_bp", value=100},
  2000033: {key="r3", name="岩脊", group="shield", stat="armor", value=3},
  2000034: {key="r4", name="回响", group="shield", stat="hp", value=20},
  2000035: {key="r5", name="潮息", group="focus", stat="mp", value=12},
  2000036: {key="r6", name="凝霜", group="focus", stat="resist_bp", value=100},
}

const GROUPS := {
  "bow": [2, 22, 23, 74],
  "focus": [13],
  "shield": [11],
}

const COMBOS := [
  {key="wind_echo", group="bow", order=[2000031, 2000032], bases=[23, 74], skill=301, radius=3, coeff_bp=4000, extra_skill=303, extra_ticks=4, extend_ticks=0, recheck=0, shield_bp=0, shield_ticks=0, icd_ticks=0, window_ticks=0, same_rate_bp=0, swap_bp=0},
  {key="rock_echo", group="shield", order=[2000033, 2000034], bases=[11], skill=111, radius=4, coeff_bp=0, extra_skill=0, extra_ticks=0, extend_ticks=3, recheck=2, shield_bp=300, shield_ticks=40, icd_ticks=120, window_ticks=0, same_rate_bp=0, swap_bp=0},
  {key="tide_frost", group="focus", order=[2000035, 2000036], bases=[13], skill=0, radius=0, coeff_bp=0, extra_skill=0, extra_ticks=0, extend_ticks=0, recheck=0, shield_bp=0, shield_ticks=0, icd_ticks=0, window_ticks=100, same_rate_bp=8500, swap_bp=8000},
]

const PRICES := {
  601: {hole=1, powder=1, coin_base=500, coin_per_lv=20, coin=0, return_rune=0},
  602: {hole=2, powder=1, coin_base=500, coin_per_lv=20, coin=0, return_rune=0},
  603: {hole=0, powder=1, coin_base=0, coin_per_lv=0, coin=500, return_rune=0},
}

const RECIPES := [
  {id=521, coupon=2000021, powder=2, coin=3000, out=[2000031, 2000032]},
  {id=522, coupon=2000022, powder=2, coin=3000, out=[2000033, 2000034]},
  {id=523, coupon=2000023, powder=2, coin=3000, out=[2000035, 2000036]},
]

static func socket_coin(option: int, req_lv: int) -> int:
	var row: Dictionary = PRICES.get(option, {})
	if row.is_empty():
		return -1
	if int(row.hole) == 0:
		return int(row.coin)
	return int(row.coin_base) + int(row.coin_per_lv) * req_lv
