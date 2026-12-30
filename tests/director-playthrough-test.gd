extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const ROUTE: Array[Vector2] = [Vector2(535, 185), Vector2(535, 245), Vector2(105, 245),
	Vector2(105, 115), Vector2(535, 115)]
const SEED: int = 2590
var failures: int
var verbose: bool
var comparison: bool
var profile: State.Profile.Kind


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if not arguments.is_empty():
		verbose = true
		comparison = arguments.size() > 3
		if comparison:
			profile = arguments[3].to_int() as State.Profile.Kind
		var seed_value: int = arguments[2].to_int() if arguments.size() > 2 else SEED
		_play(arguments[0].to_int() as State.Fighter.Kind, arguments.size() == 1 or arguments[1] == "shop", seed_value)
	else:
		for kind: int in range(3):
			var no_shop_seed: int = 7205 if kind == State.Fighter.Kind.ROXY else SEED
			_play(kind as State.Fighter.Kind, false, no_shop_seed)
			var reference_seed: int = [SEED, 17, 310][kind]
			_play(kind as State.Fighter.Kind, true, reference_seed, true)
	print("Director playthrough: %d failures." % failures)
	quit(1 if failures else 0)

func _play(kind: State.Fighter.Kind, shop: bool, seed_value: int, verify_combo: bool = false) -> void:
	var state := State.new()
	state.prepare(kind, seed_value, profile)
	var waypoint: int
	var cuts: int
	var levels: int
	var samples: int
	var step_times := PackedInt64Array()
	var peak := Vector2i.ZERO
	var combo_hits: int
	var side_effects: int
	var pack_target: Vector2
	var hit_pack_at: int = -300
	var bought: PackedStringArray = []
	var picked_films: PackedStringArray = []
	var route: Array[Vector2] = []
	for point: Vector2 in ROUTE:
		var relative: Vector2 = (point - State.FIELD.position) / State.FIELD.size
		route.append(state.field.position + relative * state.field.size if profile != State.Profile.Kind.CLASSIC else point)
	while samples < Run.WAVE_TICKS * Run.WAVE_COUNT + 1:
		match state.run.phase:
			Run.Phase.FILM:
				state.begin_scene(_film(state.run))
				picked_films.append(state.run.film.display_name())
				waypoint = 0
				pack_target = Vector2.ZERO
				hit_pack_at = -300
			Run.Phase.PLAY:
				var offset: Vector2 = route[waypoint] - state.player_position
				if offset.length() < 23:
					waypoint = (waypoint + 1) % route.size()
					offset = route[waypoint] - state.player_position
				var movement := Vector2(signf(offset.x) if absf(offset.x) > 15.0 else 0.0,
					signf(offset.y) if absf(offset.y) > 15.0 else 0.0).limit_length()
				var press: bool = kind == State.Fighter.Kind.ECHO and state.run.wave_tick % 390 == 80
				var hold: bool = false
				if kind == State.Fighter.Kind.ECHO and shop:
					hold = state.wave >= 3 and state.run.wave_tick in range(220, 320)
				elif kind == State.Fighter.Kind.KNOX:
					if not state.enemy_roles.pack_positions.is_empty():
						pack_target = state.enemy_roles.pack_positions[7]
						hit_pack_at = state.enemy_roles.next_pack
					if pack_target != Vector2.ZERO and state.run.wave_tick < hit_pack_at + 125 and state.risk.pushing == null:
						var approach: Vector2 = (pack_target - state.player_position).normalized()
						if state.run.wave_tick >= hit_pack_at - 24 or state.player_position.distance_to(pack_target) > 85.0:
							movement = approach
						else:
							movement = -approach
					elif state.risk.pushing != null and state.risk.pushing.captives.size() < 15:
						movement = state.risk.pushing.direction
					press = state.run.wave_tick % 10 == 0
				elif kind == State.Fighter.Kind.ROXY:
					hold = state.run.wave_tick % 120 in range(35, 62)
				var start: int = Time.get_ticks_usec()
				state.step(movement, Vector2.ZERO, press, hold)
				if state.wave == Run.WAVE_COUNT:
					step_times.append(Time.get_ticks_usec() - start)
					peak = peak.max(Vector2i(state.enemies.size(), state.projectiles.size()))
				if state.run.phase != Run.Phase.PLAY:
					match kind:
						State.Fighter.Kind.ECHO:
							combo_hits += state.props.shade_shatter_count
							side_effects += state.props.shatter_count
						State.Fighter.Kind.KNOX:
							combo_hits += state.risk.critical_splits
							side_effects += state.risk.critical_count
						State.Fighter.Kind.ROXY:
							combo_hits += state.props.web_recruit_count
							side_effects += state.props.puppet_hits
					if verbose:
						print("W%d %s · %d LP · %d kills · %d Cr · combo %d · precursors %d" % [state.wave, state.run.film.title, state.health, state.kills, state.run.credits, combo_hits, side_effects])
				samples += 1
			Run.Phase.LEVEL:
				var upgrade: int = 0
				for key: StringName in [&"heal", &"health", &"speed", &"damage"]:
					var index: int = state.run.offers.find_custom(func(card: Run.Catalog.Card) -> bool: return card.id == key)
					if index >= 0:
						upgrade = index
						break
				state.apply_card(state.run.choose_upgrade(upgrade))
				levels += 1
			Run.Phase.SHOP:
				cuts += 1
				if shop:
					var item: String = _shop(state)
					if not item.is_empty():
						bought.append("%d %s" % [state.wave, item])
				state.run.open_films()
			_:
				break
	if not comparison:
		_check(state.run.phase == Run.Phase.WON and state.wave == Run.WAVE_COUNT
			and samples == 18000 and cuts == 9 and levels > 0 and state.run.stunts.size() == Run.FILM_SLOTS,
			"%s reaches victory through every regular transition" % State.Fighter.NAMES[kind])
		_check(state.run.purchases >= 2 if shop else state.run.purchases == 0, "Expected number of purchases")
	else:
		_check(state.run.phase in [Run.Phase.WON, Run.Phase.LOST], "The comparison run reaches a regular result")
		print("%s · %s · %d final-wave samples" % [
			State.Profile.NAMES[profile], "WON" if state.run.phase == Run.Phase.WON else "LOST", step_times.size()])
	if shop:
		print("Seed %d · films %s · buys %s · combo %d · other effects %d · dodged %d" %
			[seed_value, " / ".join(picked_films), " / ".join(bought), combo_hits, side_effects, state.dodge_count])
	if verify_combo:
		var required: Array[StringName]
		match kind:
			State.Fighter.Kind.ECHO: required = [&"butterfly", &"deja_vu", &"broken_timeline"]
			State.Fighter.Kind.KNOX:
				required = [&"critical_mass", &"bowling_alley"]
				_check(state.run.has_stunt(&"gravity"), "Knox reference run selects Beyond Gravity")
			State.Fighter.Kind.ROXY: required = [&"spiderweb", &"puppeteer", &"double_trouble"]
		for id: StringName in required:
			_check(state.run.bought_unique.has(id), "Reference run buys " + String(id) + " at the normal price")
		_check(combo_hits > 0 and side_effects > 0, "The purchased reference combination triggers during normal play")
	step_times.sort()
	var p95: float = step_times[floori(step_times.size() * 0.95)] / 1000.0 if not step_times.is_empty() else 0.0
	print("%s · seed %d · %d steps · %d/10 · %d LP · %d kills · %d EP · %d Cr · %d levels · %d buys · %d rerolls · p95 W10 %.3f ms · peak %s" %
		[State.Fighter.NAMES[kind], seed_value, samples, state.wave, state.health, state.kills, state.experience,
		state.run.credits, levels, state.run.purchases, state.run.paid_rerolls, p95, peak])

func _film(run: Run) -> int:
	for key: StringName in ([&"gravity", &"blackout", &"backlot", &"frozen", &"strobe", &"canyon"] if run.fighter == State.Fighter.Kind.KNOX else
			[&"blackout", &"backlot", &"frozen", &"strobe", &"canyon"]):
		var index: int = run.offers.find_custom(func(card: Run.Catalog.Card) -> bool: return card.id == key)
		if index >= 0:
			return index
	return 0

func _shop(state: State) -> String:
	var balance: int = state.run.credits
	if state.run.wave == 5 and state.fighter == State.Fighter.Kind.ECHO:
		var price: int = state.run.reroll_price()
		if state.run.reroll(state.health < state.max_health):
			_check(state.run.credits == balance - price, "Shop charges displayed reroll price in a full run")
	var special_ids: Array[StringName] = []
	for card: Run.Catalog.Card in State.Catalog.specials():
		special_ids.append(card.id)
	var chosen: int = -1
	var best: int = 0
	for index: int in range(state.run.offers.size()):
		var item: Run.Catalog.Card = state.run.offers[index]
		if not state.run.can_buy(item, state.health < state.max_health):
			continue
		var score: int = 16 + item.tier * 5
		match item.id:
			&"health", &"speed", &"dodge": score += 12
			&"heal_now": score = 80 if state.health * 3 <= state.max_health * 2 else 4
			&"copies", &"reach", &"impact": score += 5
			&"reckless": score -= 3
		if item.id in special_ids:
			score = 40
		if score > best:
			chosen = index
			best = score
	if chosen == -1:
		return ""
	var item: Run.Catalog.Card = state.run.offers[chosen]
	var price: int = state.run.item_price(item)
	balance = state.run.credits
	state.apply_card(state.run.buy(chosen, state.health < state.max_health))
	_check(state.run.credits == balance - price, "Shop charges displayed item price in a full run")
	return item.display_name()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
