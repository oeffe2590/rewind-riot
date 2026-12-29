extends RefCounted

enum Power { NONE, PULSE, FAN }

const POWER_LABELS: Array[String] = ["—", "Stoß", "Fächer"]
const GROUP_COOLDOWN: int = 42
const GROUP_RADIUS_BONUS: float = 33.0

var loot: Array[Power] = []
var steal_count: int
var morph: Power
var morph_until: int
var recharge_tick: int
var buff_until: int
var next_pulse_tick: int

func reset() -> void:
	loot.clear()
	morph = Power.NONE
	morph_until = 0
	recharge_tick = 0
	buff_until = 0
	next_pulse_tick = 0

func capacity(variant: int) -> int:
	return 2 if variant == 1 else 1

func active_morph(tick: int) -> Power:
	return morph if tick < morph_until else Power.NONE

func loot_label() -> String:
	if loot.is_empty():
		return POWER_LABELS[Power.NONE]
	if loot.size() == 1:
		return POWER_LABELS[loot[0]]
	return "%s + %s" % [POWER_LABELS[loot[0]], POWER_LABELS[loot[1]]]
