extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const Catalog = Run.Catalog
const Comparison = preload("res://src/director-comparison.gd")

var checks: int
var failures: int

func _initialize() -> void:
	for fighter: int in range(3):
		for card: Catalog.Card in Catalog.shop():
			if card.fighter in [-1, fighter]:
				_test_shop(fighter, Catalog.shop_variant(card, 2, Run.MAX_DODGE_PERCENT))
		for card: Catalog.Card in Catalog.upgrades():
			if card.fighter in [-1, fighter]:
				_test_level(fighter, card)
	_test_echo_opening()
	_test_caps_and_healing()
	_test_synergies()
	print("Director preview: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_shop(fighter: int, card: Catalog.Card) -> void:
	var state: State = _prepare(fighter)
	state.health -= 1
	var run: Run = state.run
	run.finish_scene(0)
	run.offers = [card]
	var before: Dictionary[StringName, float] = state.current_loadout().values(fighter)
	var ranks: Dictionary[StringName, int] = run.upgrades.duplicate()
	var credits: int = run.credits
	var entropy: Array[int] = [run.rng.state, run.shop_rng.state, state.dodge_rng.state, state.rng.state]
	var preview: State.OfferPreview = state.preview_offer(0)
	_check(preview.can_confirm and preview.before == before and preview.next_reroll_price == run.reroll_price() + 1,
		"Shop previews live values and post-purchase reroll price: " + card.title)
	_check(run.credits == credits and run.upgrades == ranks and state.current_loadout().values(fighter) == before
		and run.equipment.is_empty() and run.purchased.is_empty() and run.offers == [card]
		and entropy == [run.rng.state, run.shop_rng.state, state.dodge_rng.state, state.rng.state],
		"Preview preserves balance, state, offers and RNG: " + card.title)
	state.apply_card(run.buy(0, state.health < state.max_health))
	_check(preview.after == state.current_loadout().values(fighter) and preview.projected_ranks == run.upgrades
		and preview.balance == run.credits and preview.next_reroll_price == run.reroll_price(),
		"Purchase matches projection: " + card.title)
	var sold: State.OfferPreview = state.preview_offer(0)
	_check(sold.was_bought and not sold.can_confirm and sold.before == sold.after and sold.price == 0,
		"Purchased offer can be inspected without buying twice: " + card.title)

func _test_level(fighter: int, card: Catalog.Card) -> void:
	var state: State = _prepare(fighter)
	var run: Run = state.run
	run.finish_scene(Run.LEVEL_XP)
	run.offers = [card]
	var location: Run.LevelSet.Set = run.set_offers[0]
	var credits: int = run.credits
	var entropy: Array[int] = [run.rng.state, run.shop_rng.state, state.dodge_rng.state]
	var preview: State.OfferPreview = state.preview_offer(0)
	_check(preview.location == location and preview.price == 0 and preview.can_confirm and run.upcoming_sets.is_empty()
		and run.level == 1 and run.levels_due == 1 and entropy == [run.rng.state, run.shop_rng.state, state.dodge_rng.state],
		"Level preview leaves pending choice and RNG intact: " + card.title)
	state.apply_card(run.choose_upgrade(0))
	_check(preview.after == state.current_loadout().values(fighter) and preview.projected_ranks == run.upgrades
		and credits == run.credits and run.upcoming_sets == [location] and run.active_sets.is_empty()
		and run.level == 2 and run.phase == Run.Phase.SHOP,
		"Confirmed level applies values and queues only its location: " + card.title)

func _test_echo_opening() -> void:
	var state := State.new()
	state.prepare(State.Fighter.Kind.ECHO, 2590)
	state.begin_scene(0)
	state.run.finish_scene(0, false)
	state.run.credits = 11
	var index: int = state.run.offers.find_custom(func(card: Catalog.Card) -> bool: return card.id == &"reckless")
	_check(index >= 0, "Echo 2590 opens with Reckless Cut")
	if index < 0:
		return
	var before: State.OfferPreview = state.preview_offer(index)
	_check(before.before[&"shot"] == 7200 and before.after[&"shot"] == 9600
		and Comparison.value(&"copy_0", before.before) == "0,45 LP" and Comparison.value(&"copy_0", before.after) == "0,60 LP"
		and Comparison.value(&"copy_1", before.before) == "0,28 LP" and Comparison.value(&"copy_1", before.after) == "0,37 LP",
		"Echo opening has the exact expected shot and copy values")
	_check(before.before[&"health"] == 10 and before.before[&"max_health"] == 10
		and before.after[&"health"] == 8 and before.after[&"max_health"] == 8 and before.balance == 3 and before.price == 8,
		"Reckless Cut forecasts 8/8 HP and 3 Cr")
	state.run.credits = 7
	var blocked: State.OfferPreview = state.preview_offer(index)
	_check(not blocked.can_confirm and blocked.unavailable_reason == "Es fehlen 1 Cr" and blocked.price == 8
		and blocked.after == before.after and state.run.buy(index, false) == null, "Short balance preserves hypothetical effect but denies purchase")
	state.run.credits = 11
	var cost: int = state.run.reroll_price()
	_check(state.run.reroll(false), "A paid reroll is available")
	_check(state.run.credits == 11 - cost and state.run.reroll_price() == cost + 2
		and state.preview_offer(0).price == state.run.item_price(state.run.offers[0]), "Reroll updates balance, price and preview identity")

func _test_caps_and_healing() -> void:
	var state: State = _prepare(State.Fighter.Kind.KNOX)
	var run: Run = state.run
	run.finish_scene(0)
	run.upgrades[&"dodge"] = 30
	run.upgrades[&"damage"] = 2
	var stock: Array[Catalog.Card] = Catalog.shop()
	var dodge: Catalog.Card = Catalog.shop_variant(stock[3], 2, 2)
	run.offers = [dodge, stock[5], stock[0]]
	var preview: State.OfferPreview = state.preview_offer(0)
	_check(preview.before[&"dodge"] == 30 and preview.after[&"dodge"] == 32 and dodge.amount == 2,
		"Dodge projection uses the effective two-point increase")
	state.apply_card(run.buy(0, false))
	_check(state.dodge_percent() == 32, "Effective cap applies to combat")
	preview = state.preview_offer(1)
	_check(preview.before[&"impact_damage"] == 2 and preview.after[&"impact_damage"] == 3
		and preview.after[&"max_health"] == preview.before[&"max_health"] - 1, "Knox previews the third point and one LP cost")
	state.apply_card(run.buy(1, false))
	run.purchased.clear()
	preview = state.preview_offer(1)
	_check(not preview.can_confirm and preview.after == preview.before, "A stale Reckless Cut at cap cannot take HP or credits")
	preview = state.preview_offer(2)
	_check(not preview.can_confirm and preview.unavailable_reason == "LP bereits voll", "Full health explicitly blocks First Aid")
	state.health -= 1
	preview = state.preview_offer(2)
	_check(preview.can_confirm and preview.after[&"health"] == state.max_health, "First Aid previews only one effective LP")
	state.apply_card(run.buy(2, true))
	_check(state.health == state.max_health, "First Aid does not heal past maximum")

func _test_synergies() -> void:
	var echo: State = _prepare(State.Fighter.Kind.ECHO)
	var butterfly: Catalog.Card = Catalog.specials()[0]
	echo.run.finish_scene(0)
	echo.run.offers = [butterfly]
	var preview: State.OfferPreview = echo.preview_offer(0)
	_check(Comparison.synergies(butterfly.id, preview.projected_ranks, echo.run).is_empty(), "Missing synergy partner is not advertised")
	echo.run.upgrades[&"deja_vu"] = 1
	preview = echo.preview_offer(0)
	_check("Nachbilder" in Comparison.synergies(butterfly.id, preview.projected_ranks, echo.run)[0], "Echo shop identifies the afterimage explosion")
	var knox: State = _prepare(State.Fighter.Kind.KNOX)
	knox.run.finish_scene(Run.LEVEL_XP)
	knox.run.offers = [Catalog.upgrades()[8]]
	knox.run.upgrades[&"bowling_alley"] = 1
	preview = knox.preview_offer(0)
	_check("Teilgruppen" in Comparison.synergies(&"impact", preview.projected_ranks, knox.run)[0], "Knox level explains the split blast radius")
	var roxy: State = _prepare(State.Fighter.Kind.ROXY)
	roxy.run.finish_scene(Run.LEVEL_XP)
	roxy.run.offers = [Catalog.upgrades()[9]]
	roxy.run.upgrades[&"spiderweb"] = 1
	preview = roxy.preview_offer(0)
	_check("längeres Netz" in Comparison.synergies(&"reach", preview.projected_ranks, roxy.run)[0], "Roxy level explains actual tether geometry")

func _prepare(fighter: int) -> State:
	var state := State.new()
	state.prepare(fighter as State.Fighter.Kind, 2590)
	state.begin_scene(0)
	state.run.credits = 100
	return state

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
