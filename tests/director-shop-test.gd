extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const Catalog = Run.Catalog
var checks: int
var failures: int

func _initialize() -> void:
	for fighter: int in range(3):
		_test_prices(fighter)
	_test_variety()
	_test_effects()
	_test_dodge()
	_test_knox_damage_cap()
	_test_opening_affordability()
	print("Director shop: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_prices(fighter: int) -> void:
	var run := Run.new()
	run.prepare(fighter, 2590)
	run.begin_scene(0)
	run.finish_scene(0)
	var heal: Catalog.Card = Catalog.shop()[0]
	var vest: Catalog.Card = Catalog.shop()[1]
	run.offers = [heal, vest]
	_check(run.item_price(heal) == 6 and run.item_price(vest) == 9 and run.reroll_price() == 4, "Base prices")
	var cash: int = run.credits
	_check(run.buy(0, false) == null and run.credits == cash, "Full health refuses First Aid")
	_check(run.buy(1, true) == null and run.buy(-1, true) == null and run.credits == cash, "Unaffordable or invalid purchase refuses debit")
	run.register_kills(69)
	cash = run.credits
	_check(run.buy(0, true) == heal and run.credits == cash - 6, "First Aid debits displayed price")
	_check(run.item_price(vest) == 10 and run.reroll_price() == 5, "Buy raises other item and reroll prices")
	_check(run.buy(0, true) == null and run.buy(100, true) == null and run.credits == cash - 6, "Duplicate or invalid choice leaves state intact")
	cash = run.credits
	_check(run.reroll(true) and run.credits == cash - 5, "Reroll debits displayed price")
	_check(run.item_price(vest) == 11 and run.reroll_price() == 7, "Reroll raises item and reroll prices")
	run.open_films()
	run.begin_scene(0)
	run.finish_scene(0)
	_check(run.item_price(vest) == 14 and run.reroll_price() == 9, "Scene number increases both prices")
	run.offers = [heal]
	_check(run.buy(0, true) == heal, "Consumable restocks at next CUT")
	run.credits = 0
	var old_offers: Array[Catalog.Card] = run.offers.duplicate()
	_check(not run.reroll(true) and run.offers == old_offers and run.reroll_price() == 10,
		"Unaffordable reroll preserves offers and counters")
	run.credits = 100
	run.offers.clear()
	for card: Catalog.Card in Catalog.shop():
		if card.fighter in [-1, fighter] and card.id != &"heal_now":
			run.offers.append(card)
	_check(not run.reroll(true) and run.credits == 100 and run.reroll_price() == 10,
		"Reroll with no new card cannot charge")
	_check(not run.reroll(false) and run.credits == 100, "Unusable healing does not create an alternate offer")
	run.wave = Run.WAVE_COUNT - 1
	run.phase = Run.Phase.PLAY
	run.finish_scene(120)
	while run.phase == Run.Phase.LEVEL:
		for card: Catalog.Card in run.offers:
			_check(card.id not in [&"cash", &"magnet", &"heal"], "Final level draws only immediately effective cards")
		run.choose_upgrade(0)
	_check(run.credits == 114 and run.purchases == 2, "Levels do not change paid prices")
	run.prepare(fighter, 2590)
	_check(run.reroll_price() == 4 and run.item_price(vest) == 9 and run.credits == 0, "Fresh run clears all price increases")

func _test_variety() -> void:
	var run := Run.new()
	var price_tiers: Array[int] = [0, 0, 0, 0]
	var late_tier_four: int
	var special_free: int
	var accessible_specials: Dictionary[StringName, bool] = {}
	var opening_with_gravity: int
	for seed_value: int in range(160):
		run.prepare(State.Fighter.Kind.KNOX, seed_value)
		if run.offers.any(func(card: Catalog.Card) -> bool: return card.id == &"gravity"):
			opening_with_gravity += 1
		run.begin_scene(0)
		run.finish_scene(0, false)
		_check(run.offers.size() == 3 and not run.offers.any(func(card: Catalog.Card) -> bool:
			return card.id == &"heal_now"), "Full-health opening shop contains three usable card choices")
		var signature: PackedStringArray = _signature(run)
		var hits: int
		for card: Catalog.Card in run.offers:
			if card.id in [&"critical_mass", &"bowling_alley", &"human_cannonball"]:
				hits += 1
				accessible_specials[card.id] = true
			if card.tier > 0:
				price_tiers[card.tier - 1] += 1
		if hits == 0:
			special_free += 1
		run.prepare(State.Fighter.Kind.KNOX, seed_value)
		run.begin_scene(0)
		run.finish_scene(0, false)
		_check(_signature(run) == signature, "Same seed reproduces card identities, tiers and prices")
		run.wave = 9
		run.open_shop()
		if run.offers.any(func(card: Catalog.Card) -> bool: return card.tier == 4):
			late_tier_four += 1
	_check(opening_with_gravity > 5 and opening_with_gravity < 100, "Beyond Gravity appears without being forced")
	_check(special_free > 10 and special_free < 125 and accessible_specials.size() == 3,
		"Specials appear in reachable shops, with some shops containing none")
	_check(price_tiers[0] > price_tiers[1] and price_tiers[1] > price_tiers[2] and price_tiers[2] > price_tiers[3],
		"Opening tier sample has a declining distribution")
	_check(late_tier_four > 0 and late_tier_four < 60, "Tier IV can appear late and remains uncommon")
	print("160 seeds: first-cut tier counts I–IV %s, no special %d, gravity openers %d, tier IV in CUT 9 %d" %
		[price_tiers, special_free, opening_with_gravity, late_tier_four])

func _test_opening_affordability() -> void:
	var run := Run.new()
	for kind: int in range(3):
		for can_heal: bool in [true, false]:
			for seed_value: int in range(160):
				run.prepare(kind, seed_value)
				run.begin_scene(0)
				run.finish_scene(0, can_heal)
				_check(run.offers.size() == 3 and run.offers.any(func(card: Catalog.Card) -> bool:
					return run.can_buy(card, can_heal)), "First shop offers a usable purchase even with no kills")
		run.prepare(kind, 2590)
		run.register_kills(4)
		_check(run.credits == (0 if kind == State.Fighter.Kind.ECHO else 1), "At four kills only Knox and Roxy earn a credit")
		run.register_kills(2)
		_check(run.credits == 1, "Kill carry pays the next credit")

func _signature(run: Run) -> PackedStringArray:
	var result: PackedStringArray = []
	for card: Catalog.Card in run.offers:
		result.append("%s/%d/%d" % [card.id, card.tier, run.item_price(card)])
	return result

func _test_effects() -> void:
	for kind: int in range(3):
		var state := State.new()
		state.prepare(kind as State.Fighter.Kind, 2590)
		state.begin_scene(0)
		state.run.finish_scene(0)
		state.run.credits = 100
		var stock: Array[Catalog.Card] = Catalog.shop()
		var shoes: Catalog.Card = Catalog.shop_variant(stock[2], 4, Run.MAX_DODGE_PERCENT)
		var vest: Catalog.Card = Catalog.shop_variant(stock[1], 3, Run.MAX_DODGE_PERCENT)
		var first_aid: Catalog.Card = Catalog.shop_variant(stock[0], 2, Run.MAX_DODGE_PERCENT)
		state.run.offers = [shoes, vest, first_aid]
		var hp: int = state.health
		var maximum: int = state.max_health
		var speed: float = state.settings.player_speed
		var credits: int = state.run.credits
		var price: int = state.run.item_price(shoes)
		state.apply_card(state.run.buy(0, true))
		_check(state.settings.player_speed == speed + 15 and state.run.credits == credits - price
			and shoes.display_name() == "Running Shoes IV", "Tier IV grants the displayed movement and price")
		state.apply_card(state.run.buy(1, true))
		_check(state.max_health == maximum + 3 and state.health == hp + 3, "Tier III vest grants three real LP")
		state.health -= 5
		state.apply_card(state.run.buy(2, true))
		_check(state.health == hp + 2 and state.run.equipment.size() == 2, "Tier II consumable heals four LP without equipping")
		state.run.offers = [stock[4], stock[5]]
		state.apply_card(state.run.buy(0, true))
		state.apply_card(state.run.buy(1, true))
		_check(state.settings.player_speed == speed + 9 and state.cut_recovery() == 5,
			"Second Wind trades movement for recurring recovery")
		_check(state.max_health == maximum + 3 - Run.reckless_health_cost(kind) and state.run.rank(&"damage") == 1,
			"Reckless Cut trades maximum HP for weapon power")
		state.run.upgrades[&"dodge"] = Run.MAX_DODGE_PERCENT - 2
		var capped: Catalog.Card = Catalog.shop_variant(stock[3], 4, 2)
		state.run.offers = [capped]
		state.apply_card(state.run.buy(0, true))
		_check(capped.amount == 2 and state.dodge_percent() == 32, "Near-cap dodge item displays and grants only the useful points")
		state.run.open_shop()
		_check(not state.run.offers.any(func(card: Catalog.Card) -> bool: return card.id == &"dodge"), "Capped dodge disappears from stock")
		state.prepare(kind as State.Fighter.Kind, 2590)
		_check(state.run.equipment.is_empty() and state.dodge_percent() == 0, "Restart resets gear and dodge")

func _test_knox_damage_cap() -> void:
	var state := State.new()
	state.prepare(State.Fighter.Kind.KNOX, 2590)
	state.begin_scene(0)
	state.run.finish_scene(0)
	state.run.credits = 100
	state.run.upgrades[&"damage"] = 2
	var reckless: Catalog.Card = Catalog.shop()[5]
	state.run.offers = [reckless]
	var hp: int = state.max_health
	state.apply_card(state.run.buy(0, true))
	_check(state.run.knox_impact_bonus() == 3 and state.max_health == hp - 1,
		"Reckless Cut at rank two grants the third point of real Knox impact damage")
	state.run.open_shop()
	state.run.offers = [reckless]
	var credits: int = state.run.credits
	_check(state.run.buy(0, true) == null and state.run.credits == credits and state.max_health == hp - 1,
		"At the damage cap a stale Reckless Cut offer cannot take credits or HP")
	for attempt: int in range(12):
		state.run.open_shop()
		_check(not state.run.offers.any(func(card: Catalog.Card) -> bool: return card.id == &"reckless"),
			"Capped Reckless Cut never enters the shop")
	state.run.phase = Run.Phase.PLAY
	state.run.finish_scene(240)
	while state.run.phase == Run.Phase.LEVEL:
		_check(not state.run.offers.any(func(card: Catalog.Card) -> bool: return card.id == &"damage"),
			"Capped Hard Cut never occupies a level offer")
		state.run.choose_upgrade(0)
	for rank: int in range(4):
		var target := State.Enemy.new()
		target.health = 12
		target.position = Vector2(510, 160)
		var pile := State.Risk.Pile.new()
		pile.position = target.position
		pile.momentum = 1.0
		pile.captives.append(target)
		state.run.upgrades[&"damage"] = rank
		state.risk._explode(state, pile, 22.0, 0, state.run.knox_impact_bonus())
		_check(target.health == 9 - rank, "Every earned rank of Knox damage raises actual impact damage by one")

func _test_dodge() -> void:
	var state := State.new()
	state.prepare(State.Fighter.Kind.ECHO, 2590)
	state.begin_scene(0)
	state.run.upgrades[&"dodge"] = 32
	var dodged: int
	for encounter: int in range(160):
		state.hit_ticks = 0
		state.shield_ticks = 0
		state.health = state.max_health
		state._hurt_player(1)
		var entropy: int = state.dodge_rng.state
		var invulnerable_health: int = state.health
		for repeated: int in range(5):
			state._hurt_player(1)
		_check(state.dodge_rng.state == entropy and state.health == invulnerable_health,
			"Repeated contact during hit or dodge recovery rolls no extra chance")
		if state.health == state.max_health:
			dodged += 1
	_check(dodged in range(30, 75) and state.dodge_count == dodged, "Seeded ordinary attacks sometimes dodge at the real cap")
	state.health = state.max_health
	var entropy: int = state.dodge_rng.state
	state.risk._risk_damage(state, 2)
	_check(state.health == state.max_health - 2 and state.dodge_rng.state == entropy, "Own hazards bypass passive dodge")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
