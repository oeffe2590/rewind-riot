extends RefCounted

const Catalog = preload("res://src/run-catalog.gd")
const LevelSet = preload("res://src/level-set.gd")
const WAVE_TICKS: int = 30 * 60
const WAVE_COUNT: int = 10
const REROLL_PRICE: int = 4
const LEVEL_XP: int = 5
const KILLS_PER_PAY: int = 4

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
var bought_unique: Dictionary[StringName, bool] = {}
var purchases: int
var paid_rerolls: int
var kills_towards_pay: int
var levels_due: int
var set_offers: Array[LevelSet.Set] = []
var upcoming_sets: Array[LevelSet.Set] = []
var active_sets: Array[LevelSet.Set] = []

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
	set_offers.clear()
	upcoming_sets.clear()
	active_sets.clear()
	purchased.clear()
	bought_unique.clear()
	purchases = 0
	paid_rerolls = 0
	kills_towards_pay = 0
	levels_due = 0
	open_films()

func open_films() -> void:
	phase = Phase.FILM
	var pool: Array[Catalog.Card] = []
	for card: Catalog.Card in Catalog.films():
		if not has_stunt(card.id):
			pool.append(card)
	offers = _draw(pool)
	if fighter == 1 and wave == 0 and not offers.any(func(card: Catalog.Card) -> bool: return card.id == &"gravity"):
		for card: Catalog.Card in pool:
			if card.id == &"gravity":
				offers[2] = card
				break

func begin_scene(index: int) -> bool:
	if phase != Phase.FILM or not _has_offer(index) or wave >= WAVE_COUNT:
		return false
	film = offers[index]
	stunts.append(film)
	offers.clear()
	active_sets.assign(upcoming_sets)
	upcoming_sets.clear()
	wave += 1
	wave_tick = 0
	phase = Phase.PLAY
	return true

func register_kills(count: int) -> void:
	kills_towards_pay += count
	while kills_towards_pay >= KILLS_PER_PAY:
		kills_towards_pay -= KILLS_PER_PAY
		credits += 1 + rank(&"cash")

func finish_scene(experience: int) -> void:
	if phase != Phase.PLAY:
		return
	if wave == WAVE_COUNT:
		phase = Phase.WON
		return
	credits += wave + 5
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
	upcoming_sets.append(set_offers[index])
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
	purchased.clear()
	var pool: Array[Catalog.Card] = _shop_pool(true)
	var specials: Array[Catalog.Card] = _for_fighter(Catalog.specials())
	for offset: int in range(specials.size()):
		var featured: Catalog.Card = specials[(wave - 1 + offset) % specials.size()]
		if not bought_unique.has(featured.id):
			pool = pool.filter(func(card: Catalog.Card) -> bool: return card.id != featured.id)
			offers = _draw(pool)
			offers[2] = featured
			return
	offers = _draw(pool)

func buy(index: int, can_heal: bool) -> Catalog.Card:
	if phase != Phase.SHOP or not _has_offer(index):
		return null
	var card: Catalog.Card = offers[index]
	if not can_buy(card, can_heal):
		return null
	credits -= item_price(card)
	purchases += 1
	purchased[card.id] = true
	if card.id not in [&"heal_now", &"health", &"speed", &"impact", &"reach"]:
		bought_unique[card.id] = true
	if card.id != &"heal_now":
		_grant(card)
	return card

func item_price(card: Catalog.Card) -> int:
	return ceili(card.price * (1.0 + 0.25 * maxi(wave - 1, 0))) + purchases + paid_rerolls

func reroll_price() -> int:
	return REROLL_PRICE + 2 * maxi(wave - 1, 0) + purchases + 2 * paid_rerolls

func can_buy(card: Catalog.Card, can_heal: bool) -> bool:
	return phase == Phase.SHOP and credits >= item_price(card) and not purchased.has(card.id) \
		and (card.id != &"heal_now" or can_heal)

func can_reroll(can_heal: bool) -> bool:
	if phase != Phase.SHOP or credits < reroll_price():
		return false
	for card: Catalog.Card in _shop_pool(can_heal):
		var is_visible: bool = false
		for listed: Catalog.Card in offers:
			is_visible = is_visible or listed.id == card.id
		if not is_visible:
			return true
	return false

func reroll(can_heal: bool) -> bool:
	if not can_reroll(can_heal):
		return false
	credits -= reroll_price()
	paid_rerolls += 1
	offers = _draw(_shop_pool(can_heal), offers)
	return true

func rank(id: StringName) -> int:
	return upgrades.get(id, 0)

func active_specials() -> PackedStringArray:
	var names: PackedStringArray = []
	for card: Catalog.Card in Catalog.specials():
		if bought_unique.has(card.id):
			names.append(card.title)
	return names

func has_stunt(id: StringName) -> bool:
	for card: Catalog.Card in stunts:
		if card.id == id:
			return true
	return false

func _offer_level() -> void:
	phase = Phase.LEVEL
	var pool: Array[Catalog.Card] = _for_fighter(Catalog.upgrades())
	if wave == WAVE_COUNT - 1:
		pool = pool.filter(func(card: Catalog.Card) -> bool:
			return card.id not in [&"cash", &"magnet", &"heal"])
	offers = _draw(pool)
	set_offers.clear()
	var sets: Array[LevelSet.Set] = LevelSet.catalog()
	var used: Dictionary[LevelSet.Kind, bool] = {}
	for location: LevelSet.Set in upcoming_sets:
		used[location.kind] = true
	while set_offers.size() < offers.size():
		var new_locations: Array[LevelSet.Set] = sets.filter(func(location: LevelSet.Set) -> bool:
			return not used.has(location.kind))
		var choices: Array[LevelSet.Set] = sets if new_locations.is_empty() else new_locations
		var location: LevelSet.Set = choices[rng.randi_range(0, choices.size() - 1)]
		set_offers.append(location)
		sets.erase(location)

func _shop_pool(can_heal: bool) -> Array[Catalog.Card]:
	return _for_fighter(Catalog.shop()).filter(func(card: Catalog.Card) -> bool:
		return not purchased.has(card.id) and not bought_unique.has(card.id) \
			and (card.id != &"heal_now" or can_heal))

func _grant(card: Catalog.Card) -> void:
	upgrades[card.id] = rank(card.id) + 1

func _for_fighter(cards: Array[Catalog.Card]) -> Array[Catalog.Card]:
	var pool: Array[Catalog.Card] = []
	for card: Catalog.Card in cards:
		if card.fighter == -1 or card.fighter == fighter:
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
