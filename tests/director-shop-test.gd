extends SceneTree

const Run = preload("res://src/director-run.gd")
const Catalog = Run.Catalog
var checks: int
var failures: int

func _initialize() -> void:
	for fighter: int in range(3):
		_test_prices(fighter)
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

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
