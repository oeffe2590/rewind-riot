extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run

var failures: int
var checks: int

func _initialize() -> void:
	for kind: int in range(3):
		_test_run(kind as State.Fighter.Kind)
	_test_film_exhaustion()
	print("Director run: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_run(kind: State.Fighter.Kind) -> void:
	var state := State.new()
	state.prepare(kind, 2590)
	var first: StringName = state.run.offers[0].id
	state.prepare(kind, 2590)
	_check(state.run.offers[0].id == first, "Seed repeats the starting offers")
	for wave: int in range(1, Run.WAVE_COUNT + 1):
		var run: Run = state.run
		var used: Dictionary[StringName, bool] = {}
		_check(not run.offers.is_empty() and run.offers.size() <= 3, "Every campaign wave has a playable film choice")
		for card: Run.Catalog.Card in run.offers:
			_check(not used.has(card.id) and not card.is_encore and card.tier == run.stunt_rank(card.id) + 1,
				"Film offers are distinct and advance exactly one stage")
			if run.stunts.size() == Run.FILM_SLOTS:
				_check(card.tier > 1, "Full lineup offers only sequels of active series")
			used[card.id] = true
		if run.stunts.size() in [1, 2, 3]:
			_check(run.offers.any(func(card: Run.Catalog.Card) -> bool: return card.tier == 1)
				and run.offers.any(func(card: Run.Catalog.Card) -> bool: return card.tier > 1),
				"While filling the lineup, the player can choose a premiere or a sequel")
		_check(state.begin_scene(0) and state.wave == wave, "Starts the selected scene")
		_check(run.stunts.size() <= Run.FILM_SLOTS and run.stunt_rank(run.film.id) == run.film.tier,
			"The selected rank is active within the four slots")
		_check(not state.begin_scene(0), "Cannot insert a film while playing")
		state.experience += 10
		state.run.register_kills(10)
		state.run.wave_tick = Run.WAVE_TICKS - 1
		state.step(Vector2.ZERO, Vector2.ZERO)
		var tick: int = state.tick
		state.step(Vector2.RIGHT, Vector2.ZERO)
		_check(state.tick == tick, "The world stays frozen between scenes and at the ending")
		if wave == Run.WAVE_COUNT:
			_check(state.run.phase == Run.Phase.WON and state.run.stunts.size() == Run.FILM_SLOTS,
				"Final wave ends with four active series and victory")
			break
		while state.run.phase == Run.Phase.LEVEL:
			var previous_level: int = state.run.level
			var upgrade: Run.Catalog.Card = state.run.choose_upgrade(0)
			state.apply_card(upgrade)
			_check(upgrade != null and state.run.level == previous_level + 1
				and state.run.rank(upgrade.id) > 0, "Level choice grants a persistent upgrade")
		_check(state.run.phase == Run.Phase.SHOP, "The shop follows the level choice")
		for card: Run.Catalog.Card in state.run.offers:
			_check(card.fighter < 0 or card.fighter == kind, "Shop offers fit the fighter")
		state.health -= 1
		if not state.run.offers.is_empty():
			var balance: int = state.run.credits
			var price: int = state.run.item_price(state.run.offers[0])
			var card: Run.Catalog.Card = state.run.buy(0, true)
			state.apply_card(card)
			if balance >= price:
				_check(card != null and state.run.credits == balance - price, "Buying charges the listed price")
			_check(state.run.buy(0, true) == null, "Sold or unaffordable card cannot charge twice")
		var balance: int = state.run.credits
		var price: int = state.run.reroll_price()
		var did_reroll: bool = state.run.reroll(true)
		_check(state.run.credits == balance - (price if did_reroll else 0), "Reroll respects balance")
		state.run.open_films()
	state.prepare(kind, 17)
	state.begin_scene(0)
	state.run.wave_tick = Run.WAVE_TICKS - 1
	state.health = 1
	state.hit_ticks = 0
	state.add_projectile(state.player_position, Vector2.ZERO, State.Faction.HOSTILE, 1)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.run.phase == Run.Phase.LOST, "Lethal last tick wins precedence over CUT")
	_check(state.run.stunts.size() == 1 and state.run.level == 1 and state.run.credits == 0,
		"Fresh run resets progression and item ranks")

func _test_film_exhaustion() -> void:
	var run := Run.new()
	run.prepare(State.Fighter.Kind.ROXY, 310)
	var films: Array[Run.Catalog.Card] = Run.Catalog.films()
	run.stunts = [
		Run.Catalog.film_variant(films[0], 3),
		Run.Catalog.film_variant(films[1], 3),
		Run.Catalog.film_variant(films[2], 3),
		Run.Catalog.film_variant(films[3], 2),
	]
	var unchanged: Array[Run.Catalog.Card] = run.stunts.slice(0, 3)
	run.open_films()
	_check(run.offers.size() == 1 and run.offers[0].id == films[3].id and run.offers[0].tier == 3,
		"The last available sequel is offered without duplicates or filler")
	_check(run.begin_scene(0) and run.stunts.slice(0, 3) == unchanged and run.stunts[3] == run.film,
		"A sequel replaces its own rank in place")
	var full_lineup: Array[Run.Catalog.Card] = run.stunts.duplicate()
	run.finish_scene(0)
	run.open_films()
	var drafted: Run.Catalog.Card = run.offers[0]
	run.offers[0] = Run.Catalog.film_variant(films[4], 1)
	_check(not run.begin_scene(0) and run.stunts == full_lineup, "A stale premiere cannot exceed the slot cap")
	run.offers[0] = drafted
	_check(run.offers.size() == 3 and run.offers.all(func(card: Run.Catalog.Card) -> bool:
		return card.is_encore and card.tier == Run.MAX_FILM_RANK and run.has_stunt(card.id)),
		"An exhausted lineup offers Encore of owned series")
	_check(run.begin_scene(1) and run.film.is_encore and run.stunts == full_lineup,
		"Encore sets the scene hazard without granting a permanent bonus")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
