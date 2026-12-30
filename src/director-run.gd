extends RefCounted

const Catalog = preload("res://src/run-catalog.gd")
const LevelSet = preload("res://src/level-set.gd")
const Difficulty = preload("res://src/run-difficulty.gd")
const Content = preload("res://src/run-content.gd")
const Fighter = preload("res://src/fighter.gd")
const WAVE_TICKS: int = 30 * 60
const WAVE_COUNT: int = Difficulty.CAMPAIGN_WAVES
const FILM_SLOTS: int = 4
const MAX_FILM_RANK: int = 3
const REROLL_PRICE: int = 4
const LEVEL_XP: int = 5
const KILLS_PER_PAY: int = 4
const OPENING_CREDITS: int = 8
const MAX_DODGE_PERCENT: int = 32
const MAX_KNOX_IMPACT_BONUS: int = 3

enum Phase { START, FILM, PLAY, LEVEL, SHOP, WON, LOST, ABORTED }

var phase: Phase = Phase.START
var rng := RandomNumberGenerator.new()
var shop_rng := RandomNumberGenerator.new()
var seed_value: int
var fighter: int
var difficulty: Difficulty.Tier
var character_id: StringName
var content_rewards: Array[StringName] = []
var earned_credits: int
var is_endless: bool
var has_started_endless: bool
var standalone_tape: bool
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
var equipment: Array[Catalog.Card] = []
var paid_rerolls: int
var kills_towards_pay: int
var levels_due: int
var shop_can_heal: bool = true
var set_offers: Array[LevelSet.Set] = []
var upcoming_sets: Array[LevelSet.Set] = []
var active_sets: Array[LevelSet.Set] = []

func prepare(kind: int, run_seed: int, tier: Difficulty.Tier = Difficulty.Tier.ORIGINAL,
		selected_id: StringName = &"", rewards: Array[StringName] = []) -> void:
	fighter = kind
	difficulty = tier
	character_id = Content.STARTING_IDS[kind] if selected_id == &"" else selected_id
	content_rewards.assign(rewards)
	earned_credits = 0
	is_endless = false
	has_started_endless = false
	standalone_tape = false
	seed_value = run_seed
	rng.seed = run_seed
	shop_rng.seed = run_seed + 2749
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
	equipment.clear()
	paid_rerolls = 0
	kills_towards_pay = 0
	levels_due = 0
	shop_can_heal = true
	open_films()

func open_films() -> void:
	phase = Phase.FILM
	if is_endless and wave >= WAVE_COUNT:
		var repeat_cards: Array[Catalog.Card] = []
		for card: Catalog.Card in Catalog.films(content_rewards):
			if has_stunt(card.id):
				repeat_cards.append(Catalog.film_variant(card, MAX_FILM_RANK, true))
		offers = _draw(repeat_cards)
		return
	var premieres: Array[Catalog.Card] = []
	var sequels: Array[Catalog.Card] = []
	var encore: Array[Catalog.Card] = []
	for card: Catalog.Card in Catalog.films(content_rewards):
		var rank: int = stunt_rank(card.id)
		if rank == 0:
			if stunts.size() < FILM_SLOTS:
				premieres.append(Catalog.film_variant(card, 1))
		elif rank < MAX_FILM_RANK:
			sequels.append(Catalog.film_variant(card, rank + 1))
		else:
			encore.append(Catalog.film_variant(card, MAX_FILM_RANK, true))
	if premieres.is_empty():
		offers = _draw(encore if sequels.is_empty() else sequels)
	else:
		offers = _draw(premieres)
		if not sequels.is_empty():
			offers[1] = _draw(sequels, [], rng, 1)[0]
			if sequels.size() > 0 and stunts.size() >= FILM_SLOTS - 1:
				offers[2] = _draw(sequels, [], rng, 1)[0]

func begin_scene(index: int) -> bool:
	if phase != Phase.FILM or not _has_offer(index) or (wave >= WAVE_COUNT and not is_endless):
		return false
	var selected: Catalog.Card = offers[index]
	if not selected.is_encore and stunts.size() >= FILM_SLOTS and not has_stunt(selected.id):
		return false
	film = selected
	if not film.is_encore:
		var upgraded: bool = false
		for slot: int in range(stunts.size()):
			if stunts[slot].id == film.id:
				stunts[slot] = film
				upgraded = true
				break
		if not upgraded:
			stunts.append(film)
	offers.clear()
	active_sets.assign(upcoming_sets)
	upcoming_sets.clear()
	wave += 1
	wave_tick = 0
	phase = Phase.PLAY
	return true

func grant_credits(amount: int) -> void:
	credits += amount
	earned_credits += amount

func register_kills(count: int) -> void:
	kills_towards_pay += count
	var group_size: int = kills_per_pay(fighter)
	while kills_towards_pay >= group_size:
		kills_towards_pay -= group_size
		grant_credits(credits_per_group(rank(&"cash")))

func finish_scene(experience: int, can_heal: bool = true) -> void:
	if phase != Phase.PLAY:
		return
	if wave == WAVE_COUNT and not is_endless:
		phase = Phase.WON
		return
	shop_can_heal = can_heal
	grant_credits(OPENING_CREDITS - (1 if fighter == Fighter.Kind.ECHO else 0) if wave == 1 else wave + 5)
	while experience >= next_level_xp:
		levels_due += 1
		next_level_xp += LEVEL_XP + level + levels_due
	if levels_due > 0:
		_offer_level()
	else:
		open_shop()

func enable_standalone_tape() -> void:
	is_endless = true
	has_started_endless = true
	standalone_tape = true

func can_continue_endless() -> bool:
	return difficulty == Difficulty.Tier.FINAL_CUT and phase == Phase.WON and not has_started_endless

func continue_endless(experience: int, can_heal: bool) -> bool:
	if not can_continue_endless():
		return false
	is_endless = true
	has_started_endless = true
	phase = Phase.PLAY
	finish_scene(experience, can_heal)
	return true

func film_danger_rank() -> int:
	return maxi(1, film.tier) + (1 if difficulty >= Difficulty.Tier.RELOADED else 0)

func endless_pressure() -> int:
	var extra_waves: int = maxi(wave - WAVE_COUNT, 0) if is_endless else 0
	# Keep growing after the initial ramp without turning every late wave into a step change.
	return mini(extra_waves, 30) + floori(log(float(maxi(1, extra_waves - 29))) / log(2.0))

func wave_label(number: int = -1) -> String:
	if number < 0:
		number = wave
	return "%d · Endless" % number if is_endless else "%d / %d" % [number, WAVE_COUNT]

func choose_upgrade(index: int) -> Catalog.Card:
	var card: Catalog.Card = level_offer(index)
	if card == null:
		return null
	upcoming_sets.append(set_offers[index])
	_grant(card)
	level += 1
	levels_due -= 1
	if levels_due > 0:
		_offer_level()
	else:
		open_shop()
	return card

func level_offer(index: int) -> Catalog.Card:
	if phase != Phase.LEVEL or not _has_offer(index) or index >= set_offers.size():
		return null
	var card: Catalog.Card = offers[index]
	if card.id == &"damage" and not _weapon_upgrade_available():
		return null
	return card

func open_shop() -> void:
	phase = Phase.SHOP
	purchased.clear()
	offers = _draw_shop(_shop_pool(shop_can_heal))

func buy(index: int, can_heal: bool) -> Catalog.Card:
	if phase != Phase.SHOP or not _has_offer(index):
		return null
	var card: Catalog.Card = offers[index]
	if not can_buy(card, can_heal):
		return null
	credits -= item_price(card)
	purchases += 1
	purchased[card.id] = true
	if card.id not in [&"heal_now", &"health", &"speed", &"dodge", &"impact", &"reach"]:
		bought_unique[card.id] = true
	if card.id != &"heal_now":
		equipment.append(card)
		_grant(card)
	return card

func item_price(card: Catalog.Card) -> int:
	return ceili(card.price * (1.0 + 0.25 * maxi(wave - 1, 0))) + purchases + paid_rerolls

func reroll_price(additional_purchases: int = 0) -> int:
	return REROLL_PRICE + 2 * maxi(wave - 1, 0) + purchases + additional_purchases + 2 * paid_rerolls

func can_buy(card: Catalog.Card, can_heal: bool) -> bool:
	return phase == Phase.SHOP and credits >= item_price(card) and not purchased.has(card.id) \
		and is_shop_offer_usable(card, can_heal)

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
	offers = _draw_shop(_shop_pool(can_heal), offers)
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
	return stunt_rank(id) > 0

func stunt_rank(id: StringName) -> int:
	for card: Catalog.Card in stunts:
		if card.id == id:
			return maxi(1, card.tier)
	return 0

func knox_impact_bonus() -> int:
	return limit_knox_damage(rank(&"damage"))

static func limit_knox_damage(damage_rank: int) -> int:
	return mini(MAX_KNOX_IMPACT_BONUS, damage_rank)

static func kills_per_pay(kind: int) -> int:
	return KILLS_PER_PAY + (2 if kind == Fighter.Kind.ECHO else 0)

static func reckless_health_cost(kind: int) -> int:
	return 1 if kind == Fighter.Kind.KNOX else 2

static func credits_per_group(cash_rank: int) -> int:
	return 1 + cash_rank

func _weapon_upgrade_available() -> bool:
	return fighter != Fighter.Kind.KNOX or knox_impact_bonus() < MAX_KNOX_IMPACT_BONUS

func _weapon_upgrade_description() -> String:
	match fighter:
		Fighter.Kind.ECHO: return "+0,24 LP pro Originalschuss, weniger pro Kopie"
		Fighter.Kind.KNOX: return "+1 LP Lawinenschaden · Schutz bei Schwung"
		Fighter.Kind.ROXY: return "+1 LP Kugelschaden"
	return ""

func _offer_level() -> void:
	phase = Phase.LEVEL
	var pool: Array[Catalog.Card] = _for_fighter(Catalog.upgrades())
	for card: Catalog.Card in pool:
		if card.id == &"damage":
			card.description = _weapon_upgrade_description()
		elif card.id == &"cash":
			card.description = "+1 Credit je %d Kills" % kills_per_pay(fighter)
	if not _weapon_upgrade_available():
		pool = pool.filter(func(card: Catalog.Card) -> bool: return card.id != &"damage")
	if wave == WAVE_COUNT - 1 and not is_endless:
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
	return _for_fighter(Catalog.shop(content_rewards)).filter(func(card: Catalog.Card) -> bool:
		return not purchased.has(card.id) and not bought_unique.has(card.id) and is_shop_offer_usable(card, can_heal))

func is_shop_offer_usable(card: Catalog.Card, can_heal: bool) -> bool:
	match card.id:
		&"heal_now": return can_heal
		&"dodge": return rank(&"dodge") < MAX_DODGE_PERCENT
		&"second_wind": return is_endless or wave < WAVE_COUNT - 1
		&"reckless": return _weapon_upgrade_available()
	return true

func _draw_shop(pool: Array[Catalog.Card], previous: Array[Catalog.Card] = []) -> Array[Catalog.Card]:
	var draw: Array[Catalog.Card] = _draw(pool.duplicate(), previous, shop_rng)
	for index: int in range(draw.size()):
		var roll: int = shop_rng.randi_range(0, 99)
		var stage: int = mini(wave - 1, WAVE_COUNT - 1)
		var tier: int = 1
		if roll < 1 + floori(stage * 0.65):
			tier = 4
		elif roll < 7 + stage * 3:
			tier = 3
		elif roll < 30 + stage * 4:
			tier = 2
		draw[index] = Catalog.shop_variant(draw[index], tier, MAX_DODGE_PERCENT - rank(&"dodge"))
		if draw[index].id == &"reckless":
			draw[index].description = _weapon_upgrade_description() + " · −%d max. LP" % reckless_health_cost(fighter)
	if wave == 1 and previous.is_empty() and not draw.is_empty() \
			and not draw.any(func(card: Catalog.Card) -> bool: return can_buy(card, shop_can_heal)):
		# Preserve the seeded draw whenever it already offers something affordable.
		for index: int in range(draw.size() - 1, -1, -1):
			for base: Catalog.Card in pool:
				if base.id == draw[index].id:
					var entry: Catalog.Card = Catalog.shop_variant(base, 1, MAX_DODGE_PERCENT - rank(&"dodge"))
					if can_buy(entry, shop_can_heal):
						draw[index] = entry
						return draw
		var affordable: Array[Catalog.Card] = pool.filter(func(card: Catalog.Card) -> bool:
			return can_buy(card, shop_can_heal))
		if not affordable.is_empty():
			var base: Catalog.Card = affordable[shop_rng.randi_range(0, affordable.size() - 1)]
			draw[draw.size() - 1] = Catalog.shop_variant(base, 1, MAX_DODGE_PERCENT - rank(&"dodge"))
	return draw

func _grant(card: Catalog.Card) -> void:
	grant_rank(upgrades, card)

static func grant_rank(ranks: Dictionary[StringName, int], card: Catalog.Card) -> void:
	if card.id == &"heal_now":
		return
	ranks[card.id] = ranks.get(card.id, 0) + card.amount
	if card.id == &"reckless":
		ranks[&"damage"] = ranks.get(&"damage", 0) + 1

func _for_fighter(cards: Array[Catalog.Card]) -> Array[Catalog.Card]:
	var pool: Array[Catalog.Card] = []
	for card: Catalog.Card in cards:
		if card.fighter == -1 or card.fighter == fighter:
			if character_id != Content.GUEST_ID or card.id not in [&"reach", &"edge", &"stability", &"spiderweb", &"puppeteer"]:
				pool.append(card)
	return pool

func _draw(pool: Array[Catalog.Card], previous: Array[Catalog.Card] = [], draw_rng: RandomNumberGenerator = null, limit: int = 3) -> Array[Catalog.Card]:
	var random_source: RandomNumberGenerator = rng if draw_rng == null else draw_rng
	var result: Array[Catalog.Card] = []
	while result.size() < limit and not pool.is_empty():
		var fresh: Array[int] = []
		for index: int in range(pool.size()):
			var seen: bool = false
			for card: Catalog.Card in previous:
				seen = seen or card.id == pool[index].id
			if not seen:
				fresh.append(index)
		var choice: int = random_source.randi_range(0, pool.size() - 1) if fresh.is_empty() else fresh[random_source.randi_range(0, fresh.size() - 1)]
		result.append(pool.pop_at(choice))
	return result

func _has_offer(index: int) -> bool:
	return index >= 0 and index < offers.size()
