extends RefCounted

const Run = preload("res://src/director-run.gd")
const Knox = preload("res://src/knox.gd")
const DAMAGE_UNITS_PER_HP: int = 10000
const FRACTURE_BASE_DAMAGE: int = 4

var health: int
var max_health: int
var speed: float
var shot_rate: float
var copies: int
var anchor_limit: float
var ranks: Dictionary[StringName, int]

func apply_physical_effect(card: Run.Catalog.Card, fighter: int) -> void:
	match card.id:
		&"health":
			max_health += card.amount
			health += card.amount
		&"heal_now": health = mini(max_health, health + (card.amount if card.tier > 0 else 3))
		&"speed": speed += card.amount if card.tier > 0 else 8.0
		&"second_wind": speed -= 6.0
		&"reckless":
			max_health -= Run.reckless_health_cost(fighter)
			health = mini(health, max_health)
		&"rate": shot_rate += 1.0
		&"copies": copies += 1
		&"reach": anchor_limit += 16.0

func rank(id: StringName) -> int:
	return ranks.get(id, 0)

func values(fighter: int, is_slingshot: bool = false) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {
		&"health": health, &"max_health": max_health,
		&"speed": speed * (Knox.SPEED_FACTOR if fighter == Run.Fighter.Kind.KNOX else 1.0),
		&"dodge": dodge_percent(rank(&"dodge")),
		&"heal": cut_recovery(rank(&"heal"), rank(&"second_wind")),
		&"magnet": collection_radius(rank(&"magnet"), rank(&"pickup_kit")),
		&"guard": hit_protection_bonus(rank(&"guard"), rank(&"footwork")),
		&"cash": Run.credits_per_group(rank(&"cash")),
	}
	match fighter:
		Run.Fighter.Kind.ECHO:
			result.merge({&"shot": echo_damage(rank(&"damage"), -1), &"rate": shot_rate, &"copies": copies})
			for slot: int in range(copies):
				result[StringName("copy_%d" % slot)] = echo_damage(rank(&"damage"), slot)
			if rank(&"deja_vu") > 0:
				result[&"afterimage"] = echo_damage(rank(&"damage"), copies + 2)
			result[&"fracture"] = FRACTURE_BASE_DAMAGE + fracture_bonus(rank(&"paradox"), rank(&"broken_timeline") > 0)
		Run.Fighter.Kind.KNOX:
			result.merge({&"impact_damage": Run.limit_knox_damage(rank(&"damage")),
				&"impact": blast_radius_bonus(rank(&"impact")), &"metal": rank(&"metal"), &"helmet": rank(&"helmet")})
		Run.Fighter.Kind.ROXY:
			result[&"ball_damage"] = rank(&"damage")
			if not is_slingshot:
				result.merge({&"reach": anchor_limit,
					&"snap": snap_damage(rank(&"edge"), rank(&"damage")),
					&"surge_threshold": surge_threshold(rank(&"edge")) * 100.0})
	return result

static func echo_damage(damage_rank: int, slot: int) -> int:
	return roundi((7200.0 + 2400.0 * damage_rank) * pow(0.62, slot + 1))

static func fracture_bonus(paradox_rank: int, has_chase: bool) -> int:
	return paradox_rank * 3 + (3 if has_chase else 0)

static func dodge_percent(dodge_rank: int) -> int:
	return mini(Run.MAX_DODGE_PERCENT, dodge_rank)

static func cut_recovery(heal_rank: int, second_wind_rank: int) -> int:
	return 3 + heal_rank + 2 * second_wind_rank

static func collection_radius(magnet_rank: int, pickup_rank: int = 0) -> float:
	return 46.0 + magnet_rank * 12.0 + pickup_rank * 20.0

static func hit_protection_bonus(guard_rank: int, footwork_rank: int = 0) -> int:
	return guard_rank * 7 + footwork_rank * 10

static func blast_radius_bonus(impact_rank: int) -> int:
	return impact_rank * 9

static func snap_damage(edge_rank: int, damage_rank: int) -> int:
	return 5 + edge_rank * 2 + damage_rank

static func surge_threshold(edge_rank: int) -> float:
	return 0.48 - 0.16 * edge_rank
