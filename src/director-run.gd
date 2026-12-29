extends RefCounted

const Catalog = preload("res://src/run-catalog.gd")
const WAVE_TICKS: int = 30 * 60
const WAVE_COUNT: int = 5
const REROLL_PRICE: int = 4
const LEVEL_XP: int = 5

enum Phase { START, FILM, PLAY, LEVEL, SHOP, WON, LOST }

var phase: Phase = Phase.START
var rng := RandomNumberGenerator.new()
var seed_value: int
var fighter: int
var wave: int
var wave_tick: int
var credits: int
var level: int = 1
var next_level_xp: int = LEVEL_XP
var film: Catalog.Card
var stunts: Array[Catalog.Card] = []
var offers: Array[Catalog.Card] = []
var upgrades: Dictionary[StringName, int] = {}
var purchased: Dictionary[StringName, bool] = {}
var levels_due: int

func prepare(kind: int, run_seed: int) -> void:
	fighter = kind
	seed_value = run_seed
	rng.seed = run_seed
	wave = 0
	wave_tick = 0
	credits = 0
	level = 1
	next_level_xp = LEVEL_XP
	film = null
	stunts.clear()
	upgrades.clear()
	purchased.clear()
	levels_due = 0
	open_films()

func open_films() -> void:
	phase = Phase.FILM
	var pool: Array[Catalog.Card] = []
	for card: Catalog.Card in Catalog.films():
		if not has_stunt(card.id):
			pool.append(card)
	offers = _draw(pool)

func begin_scene(index: int) -> bool:
	if phase != Phase.FILM or not _has_offer(index) or wave >= WAVE_COUNT:
		return false
	film = offers[index]
	stunts.append(film)
	offers.clear()
	wave += 1
	wave_tick = 0
	phase = Phase.PLAY
	return true

func register_kills(count: int) -> void:
	credits += count * (1 + rank(&"cash"))

func finish_scene(experience: int) -> void:
	if phase != Phase.PLAY:
		return
	if wave == WAVE_COUNT:
		phase = Phase.WON
		return
	credits += wave + 3
	while experience >= next_level_xp:
		levels_due += 1
		next_level_xp += LEVEL_XP + level + levels_due
	if levels_due > 0:
		_offer_level()
	else:
		open_shop()

func choose_upgrade(index: int) -> Catalog.Card:
	if phase != Phase.LEVEL or not _has_offer(index):
		return null
	var card: Catalog.Card = offers[index]
	_grant(card)
	level += 1
	levels_due -= 1
	if levels_due > 0:
		_offer_level()
	else:
		open_shop()
	return card

func open_shop() -> void:
	phase = Phase.SHOP
	_offer_shop()

func buy(index: int, can_heal: bool) -> Catalog.Card:
	if phase != Phase.SHOP or not _has_offer(index):
		return null
	var card: Catalog.Card = offers[index]
	if credits < card.price or purchased.has(card.id) or (card.id == &"heal_now" and not can_heal):
		return null
	credits -= card.price
	purchased[card.id] = true
	_grant(card)
	return card

func reroll() -> bool:
	if phase != Phase.SHOP or credits < REROLL_PRICE:
		return false
	credits -= REROLL_PRICE
	_offer_shop()
	return true

func rank(id: StringName) -> int:
	return upgrades.get(id, 0)

func has_stunt(id: StringName) -> bool:
	for card: Catalog.Card in stunts:
		if card.id == id:
			return true
	return false

func _offer_level() -> void:
	phase = Phase.LEVEL
	offers = _draw(_for_fighter(Catalog.upgrades()))

func _offer_shop() -> void:
	offers = _draw(_for_fighter(Catalog.shop()), offers if phase == Phase.SHOP else [])

func _grant(card: Catalog.Card) -> void:
	upgrades[card.id] = rank(card.id) + 1

func _for_fighter(cards: Array[Catalog.Card]) -> Array[Catalog.Card]:
	var pool: Array[Catalog.Card] = []
	for card: Catalog.Card in cards:
		if (card.fighter == -1 or card.fighter == fighter) and (card.price == 0 or not purchased.has(card.id)):
			pool.append(card)
	return pool

func _draw(pool: Array[Catalog.Card], previous: Array[Catalog.Card] = []) -> Array[Catalog.Card]:
	var result: Array[Catalog.Card] = []
	while result.size() < 3 and not pool.is_empty():
		var fresh: Array[int] = []
		for index: int in range(pool.size()):
			var seen: bool = false
			for card: Catalog.Card in previous:
				seen = seen or card.id == pool[index].id
			if not seen:
				fresh.append(index)
		var choice: int = rng.randi_range(0, pool.size() - 1) if fresh.is_empty() else fresh[rng.randi_range(0, fresh.size() - 1)]
		result.append(pool.pop_at(choice))
	return result

func _has_offer(index: int) -> bool:
	return index >= 0 and index < offers.size()
