extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const ROUTE: Array[Vector2] = [Vector2(535, 185), Vector2(535, 245), Vector2(105, 245),
	Vector2(105, 115), Vector2(535, 115)]
const SEED: int = 2590
var failures: int

func _initialize() -> void:
	for kind: int in range(3):
		_play(kind as State.Fighter.Kind, false)
	_play(State.Fighter.Kind.ECHO, true)
	print("Director playthrough: %d failures." % failures)
	quit(1 if failures else 0)

func _play(kind: State.Fighter.Kind, shop: bool) -> void:
	var state := State.new()
	state.prepare(kind, SEED)
	var waypoint: int
	var cuts: int
	var levels: int
	var samples: int
	var step_times := PackedInt64Array()
	while samples < Run.WAVE_TICKS * Run.WAVE_COUNT + 1:
		match state.run.phase:
			Run.Phase.FILM:
				state.begin_scene(_film(state.run))
				waypoint = 0
			Run.Phase.PLAY:
				var offset: Vector2 = ROUTE[waypoint] - state.player_position
				if offset.length() < 23:
					waypoint = (waypoint + 1) % ROUTE.size()
					offset = ROUTE[waypoint] - state.player_position
				var movement := Vector2(signf(offset.x) if absf(offset.x) > 15.0 else 0.0,
					signf(offset.y) if absf(offset.y) > 15.0 else 0.0).limit_length()
				var press: bool = kind == State.Fighter.Kind.ECHO and state.run.wave_tick % 390 == 80
				var hold: bool = kind == State.Fighter.Kind.ROXY and state.run.wave_tick % 120 in range(35, 62)
				var start: int = Time.get_ticks_usec()
				state.step(movement, Vector2.ZERO, press, hold)
				if state.wave == Run.WAVE_COUNT:
					step_times.append(Time.get_ticks_usec() - start)
				samples += 1
			Run.Phase.LEVEL:
				state.apply_card(state.run.choose_upgrade(0))
				levels += 1
			Run.Phase.SHOP:
				cuts += 1
				if shop:
					_shop(state)
				state.run.open_films()
			_:
				break
	_check(state.run.phase == Run.Phase.WON and state.wave == Run.WAVE_COUNT
		and samples == 9000 and cuts == 4 and levels > 0 and state.run.stunts.size() == 5,
		"%s reaches victory through every regular transition" % State.Fighter.NAMES[kind])
	_check(state.run.purchases >= 2 if shop else state.run.purchases == 0, "Expected number of purchases")
	step_times.sort()
	var p95: float = step_times[floori(step_times.size() * 0.95)] / 1000.0 if not step_times.is_empty() else 0.0
	print("%s · %d steps · %d/5 · %d LP · %d kills · %d EP · %d Cr · %d levels · %d buys · %d rerolls · p95 W5 %.3f ms" %
		[State.Fighter.NAMES[kind], samples, state.wave, state.health, state.kills, state.experience,
		state.run.credits, levels, state.run.purchases, state.run.paid_rerolls, p95])

func _film(run: Run) -> int:
	for index: int in range(run.offers.size()):
		if run.offers[index].id in [&"blackout", &"frozen", &"canyon"]:
			return index
	return 0

func _shop(state: State) -> void:
	var balance: int = state.run.credits
	if state.run.wave == 2:
		var price: int = state.run.reroll_price()
		if state.run.reroll(state.health < state.max_health):
			_check(state.run.credits == balance - price, "Shop charges displayed reroll price in a full run")
	for index: int in range(state.run.offers.size()):
		var item: Run.Catalog.Card = state.run.offers[index]
		if not state.run.can_buy(item, state.health < state.max_health):
			continue
		var price: int = state.run.item_price(item)
		balance = state.run.credits
		state.apply_card(state.run.buy(index, state.health < state.max_health))
		_check(state.run.credits == balance - price, "Shop charges displayed item price in a full run")
		break

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
