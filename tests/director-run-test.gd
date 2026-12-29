extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run

var failures: int
var checks: int

func _initialize() -> void:
	for kind: int in range(3):
		_test_run(kind as State.Fighter.Kind)
	print("Director run: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_run(kind: State.Fighter.Kind) -> void:
	var state := State.new()
	state.prepare(kind, 2590)
	var first: StringName = state.run.offers[0].id
	state.prepare(kind, 2590)
	_check(state.run.offers[0].id == first, "Seed repeats the starting offers")
	var films: Dictionary[StringName, bool] = {}
	for wave: int in range(1, Run.WAVE_COUNT + 1):
		_check(state.run.offers.size() == 3, "Three new film offers")
		for card: Run.Catalog.Card in state.run.offers:
			_check(not films.has(card.id), "Previously selected films stay out of offers")
		_check(state.begin_scene(0) and state.wave == wave, "Starts the selected scene")
		films[state.run.film.id] = true
		_check(not state.begin_scene(0), "Cannot insert a film while playing")
		state.experience += 10
		state.run.register_kills(10)
		state.run.wave_tick = Run.WAVE_TICKS - 1
		state.step(Vector2.ZERO, Vector2.ZERO)
		var tick: int = state.tick
		state.step(Vector2.RIGHT, Vector2.ZERO)
		_check(state.tick == tick, "The world stays frozen between scenes and at the ending")
		if wave == Run.WAVE_COUNT:
			_check(state.run.phase == Run.Phase.WON and state.run.stunts.size() == Run.WAVE_COUNT,
				"Final wave ends with ten permanent stunts and victory")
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

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
