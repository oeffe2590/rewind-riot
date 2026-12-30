extends RefCounted

const Arena = preload("res://src/arena-state.gd")

enum Kind { CLASSIC, WIDE, GRAND }

const NAMES: Array[String] = ["Classic", "Wide", "Grand"]
const SIZES: Array[Vector2] = [Arena.FIELD.size, Vector2(704, 352), Vector2(864, 432)]
const SPAWN_LIMITS: Array[int] = [38, 50, 64]
const PACK_LIMITS: Array[int] = [24, 32, 40]
const PACK_INTERVALS: Array[int] = [580, 530, 475]
const PACK_HALF_WIDTHS: Array[int] = [2, 3, 4]
const SPAWN_INTERVALS: Array[int] = [86, 74, 63, 53, 43, 38, 34, 30, 27, 24]

static func field(kind: Kind) -> Rect2:
	return Rect2(Arena.FIELD.position, SIZES[kind])

static func spawn_interval(kind: Kind, wave: int) -> int:
	var factor: float = lerpf(1.0 - 0.06 * kind, 1.0 - 0.15 * kind, (mini(wave, SPAWN_INTERVALS.size()) - 1) / 9.0)
	return roundi(SPAWN_INTERVALS[mini(wave, SPAWN_INTERVALS.size()) - 1] * factor)

static func summary(kind: Kind) -> String:
	return "%s   ·   %d × %d" % [NAMES[kind], SIZES[kind].x, SIZES[kind].y]
