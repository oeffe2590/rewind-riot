extends SceneTree

const Director = preload("res://src/director-cut.gd")
const State = Director.State
const Run = Director.Run
const Progress = State.Progress
const Tier = Run.Difficulty.Tier
const Content = State.Content
const DIRECTOR = preload("res://director-cut.tscn")

var checks: int
var failures: int
var test_path: String

func _initialize() -> void:
	test_path = "user://progression-test-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	call_deferred("_test_all")

func _test_all() -> void:
	_test_unlocks()
	_test_persistence()
	_test_collection_persistence()
	_test_scaling()
	_test_finale_and_endless()
	await _test_controller()
	_test_reward_content()
	for suffix: String in ["", ".bak", ".new", ".controller", ".controller.bak", ".controller.new"]:
		if FileAccess.file_exists(test_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path + suffix))
	print("Director progression: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_unlocks() -> void:
	var progress := Progress.new()
	_check(progress.is_difficulty_unlocked(Tier.ORIGINAL) and not progress.is_difficulty_unlocked(Tier.SEQUEL),
		"Fresh profile can start the original only")
	_check(progress.character_name(Content.GUEST_ID) == "Mystery" and not progress.is_character_unlocked(Content.GUEST_ID),
		"Locked guest stays mysterious")
	var loss: Progress.Report = _report("loss", &"echo", Tier.ORIGINAL, Progress.Outcome.LOST)
	loss.kills = 25
	loss.metrics[&"afterimages"] = 10
	loss.metrics[&"clean_waves"] = 1
	_check(progress.record(loss) == OK and progress.has_achievement(&"first_blood") and progress.has_achievement(&"deja_vu"),
		"Earned global and personal achievements survive defeat")
	_check(progress.is_character_unlocked(Content.GUEST_ID) and progress.character_name(Content.GUEST_ID) == "Vera"
		and &"footwork" in progress.unlocked_rewards(), "Early defeat can unlock the guest and a real item")
	_check(progress.record(loss) == OK and progress.snapshot()["stats"]["kills"] == 25,
		"Repeated loss report does not count twice")
	for difficulty: int in range(Tier.FINAL_CUT):
		var required: int = Run.Difficulty.REQUIRED_WINNERS[difficulty + 1]
		for index: int in range(required):
			var id: StringName = Content.STARTING_IDS[index]
			var cast_win: Progress.Report = _report("win-%s-%s" % [difficulty, id], id, difficulty as Tier, Progress.Outcome.WON)
			progress.record(cast_win)
			cast_win.token += "-replay"
			progress.record(cast_win)
			_check(progress.winners(difficulty).size() == index + 1
				and progress.is_difficulty_unlocked(difficulty + 1) == (index + 1 == required),
				"Global gate counts unique winners of its immediate predecessor")
		_check(not progress.has_personal_clear(Content.GUEST_ID, difficulty), "Global unlock never invents a personal clear")
	_check(progress.is_difficulty_unlocked(Tier.FINAL_CUT) and not progress.is_endless_unlocked(),
		"Newly unlocked character can enter a globally unlocked tier")
	for id: StringName in Content.STARTING_IDS:
		progress.record(_report("final-%s" % id, id, Tier.FINAL_CUT, Progress.Outcome.WON))
		_check(progress.is_endless_unlocked(), "First Final Cut win unlocks Endless")
	_check(progress.has_achievement(&"final_curtain") and progress.has_achievement(&"all_star_cast")
		and &"second_unit" in progress.unlocked_rewards(), "Three personal Final Cut wins earn Final Curtain")
	_check(not progress.has_personal_clear(Content.GUEST_ID, Tier.FINAL_CUT), "Guest shelf remains personally empty")

func _test_persistence() -> void:
	var original := Progress.new()
	_check(original.load_from(test_path) == OK, "Missing save starts a fresh profile")
	var victory: Progress.Report = _report("first", &"echo", Tier.ORIGINAL, Progress.Outcome.WON)
	victory.kills = 41
	victory.credits = 101
	victory.no_shop = true
	victory.films = PackedStringArray(["action", "blackout"])
	victory.items = PackedStringArray(["health"])
	_check(original.record(victory) == OK and original.has_achievement(&"low_budget"), "First save is committed")
	var restarted := Progress.new()
	_check(restarted.load_from(test_path) == OK and restarted.has_personal_clear(&"echo", Tier.ORIGINAL)
		and restarted.snapshot()["films"].has("blackout") and restarted.snapshot()["items"].has("health")
		and restarted.has_achievement(&"box_office_hit"), "Restart restores shelf, discoveries and achievements")
	_check(restarted.record(victory) == OK and restarted.snapshot()["stats"]["wins"] == 1, "Reloaded journal deduplicates the same result")
	var abort: Progress.Report = _report("next", &"knox", Tier.ORIGINAL, Progress.Outcome.ABORTED)
	abort.kills = 9
	restarted.record(abort)
	var further: Progress.Report = _report("third", &"knox", Tier.ORIGINAL, Progress.Outcome.LOST)
	_check(restarted.record(further) == OK, "Repeated saves replace a previous backup")
	_check(_write(test_path, "truncated{"), "Corrupt save fixture")
	var recovered := Progress.new()
	_check(recovered.load_from(test_path) == OK and recovered.using_backup
		and recovered.snapshot()["stats"]["abandoned"] == 1 and recovered.has_personal_clear(&"echo", Tier.ORIGINAL),
		"Corrupt primary recovers the last valid backup")
	_check(recovered.save() == OK and not recovered.using_backup, "Backup recovery can rebuild the primary")
	var next_version: String = JSON.stringify({"version": Progress.VERSION + 1, "future": true})
	_check(_write(test_path, next_version), "Write future save fixture")
	var future := Progress.new()
	_check(future.load_from(test_path) == ERR_UNAVAILABLE and future.record(victory) == ERR_UNAVAILABLE
		and FileAccess.get_file_as_string(test_path) == next_version, "Unknown version is preserved")
	_check(_write(test_path, "not_json") and _write(test_path + ".bak", "not_json"), "Write unrecoverable save fixture")
	var malformed := Progress.new()
	_check(malformed.load_from(test_path) == ERR_FILE_CORRUPT and malformed.record(victory) == ERR_FILE_CORRUPT
		and FileAccess.get_file_as_string(test_path) == "not_json", "Unrecoverable data cannot be silently overwritten")

func _test_collection_persistence() -> void:
	var profile := Progress.new()
	var clear: Progress.Report = _report("collection-win", &"echo", Tier.ORIGINAL, Progress.Outcome.WON)
	clear.films = PackedStringArray(["action"])
	clear.enemies = PackedStringArray(["extra", "trapper"])
	profile.record(clear)
	var previous: Dictionary = profile.snapshot()
	previous["version"] = 1
	for key: String in ["enemies", "castStats", "favorites"]:
		previous.erase(key)
	if FileAccess.file_exists(test_path + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path + ".bak"))
	_check(_write(test_path, JSON.stringify(previous)), "Write a version-one campaign profile")
	_check(profile.load_from(test_path) == OK and profile.has_personal_clear(&"echo", Tier.ORIGINAL)
		and profile.character_stats(&"echo")["wins"] == 1, "Version one migrates and retains personal clears")
	_check(profile.toggle_favorite("cast", Content.GUEST_ID) == ERR_UNAUTHORIZED
		and profile.toggle_favorite("films", &"action") == OK, "Only discovered or unlocked entries can be favorited")
	var enemy_report: Progress.Report = _report("collection-loss", &"echo", Tier.ORIGINAL, Progress.Outcome.LOST)
	enemy_report.enemies = PackedStringArray(["extra"])
	_check(profile.record(enemy_report) == OK, "A new discovery is saved beside the existing collection")
	var loaded := Progress.new()
	_check(loaded.load_from(test_path) == OK and loaded.is_discovered("enemies", &"extra")
		and loaded.is_favorite("films", &"action") and loaded.has_personal_clear(&"echo", Tier.ORIGINAL),
		"Reload keeps discoveries and favorites alongside the migrated profile")

func _test_scaling() -> void:
	var stage := State.new()
	var counts: Array[int] = [0, 5, 10, 15, 20, 25]
	var health: Array[int] = [0, 10, 15, 25, 35, 50]
	var speeds: Array[int] = [0, 5, 10, 12, 15, 20]
	var damage: Array[int] = [0, 0, 5, 10, 15, 20]
	for tier: int in range(counts.size()):
		stage.prepare(State.Fighter.Kind.ECHO, 2590, State.Profile.Kind.GRAND, tier as Tier)
		_check(stage.begin_scene(0) and stage.wave == 1, "Difficulty starts a real Grand scene")
		var sum_health: int
		for hit: int in range(100):
			stage.add_enemy(Vector2(70, 90), false)
			sum_health += stage.enemies.back().health
		_check(sum_health == 100 + health[tier] and is_equal_approx(stage.enemy_speed_factor, 1 + speeds[tier] / 100.0)
			and is_equal_approx(stage.enemy_count_factor, 1 + counts[tier] / 100.0), "Cumulative HP, speed and spawn factors match design")
		stage.health = 200
		for hit: int in range(100):
			stage.hit_ticks = 0
			stage._hurt_player(1)
		_check(stage.health == 100 - damage[tier], "Fractional incoming damage adds whole LP over successive accepted hits")
		stage.run.wave_tick = 0
		stage.tick = 0
		stage.next_spawn_tick = 0
		stage.enemies.clear()
		stage._update_wave()
		_check(stage.next_spawn_tick == roundi(State.Profile.spawn_interval(State.Profile.Kind.GRAND, 1)
			/ stage.enemy_count_factor), "Higher count affects the actual reinforcement interval")
		_check(stage.run.film_danger_rank() == (2 if tier >= Tier.RELOADED else 1)
			and stage.run.film.tier == 1, "Global danger increases independently of permanent film rank")
		_check(stage.elite.sweep_lanes().size() == (7 if tier >= Tier.TRILOGY else 5),
			"Veteran lanes are shared by attack and telegraph")
	stage.prepare(State.Fighter.Kind.ECHO, 2590, State.Profile.Kind.GRAND, Tier.FINAL_CUT)
	stage.begin_scene(0)
	for hit: int in range(4):
		stage.hit_ticks = 0
		stage._hurt_player(1)
	stage.run.finish_scene(0)
	stage.run.open_films()
	stage.begin_scene(0)
	stage.hit_ticks = 0
	var before: int = stage.health
	stage._hurt_player(1)
	_check(stage.health == before - 2, "Damage fractions carry across a CUT")
	stage.prepare(State.Fighter.Kind.KNOX, 17, State.Profile.Kind.GRAND, Tier.DIRECTOR_CUT)
	stage.run.wave = 5
	stage.begin_scene(0)
	stage._warn_pack()
	stage._spawn_pack()
	for enemy_type: State.EnemyPattern in [State.EnemyPattern.MAGNET, State.EnemyPattern.SHIELD_BEARER, State.EnemyPattern.TRAPPER]:
		_check(stage.enemies.any(func(enemy: State.Enemy) -> bool: return enemy.pattern == enemy_type),
			"Director’s Cut sends the mixed cast in the same advertised pack")

func _test_finale_and_endless() -> void:
	var failed_finale: State = _finale_fixture()
	failed_finale.run.wave_tick = Run.WAVE_TICKS - 1
	failed_finale.step(Vector2.ZERO, Vector2.ZERO)
	_check(failed_finale.run.phase == Run.Phase.LOST and not failed_finale.run.can_continue_endless(),
		"A surviving Final Cut elite prevents victory and Endless")
	var stage: State = _finale_fixture()
	stage.run.wave_tick = 300 - State.Elite.ANNOUNCEMENT_TICKS
	stage.elite.update(stage, stage.run.wave_tick)
	_check(stage.elite.current.is_finale and stage.elite.enemy == null, "Finale is announced before its own arrival")
	stage.run.wave_tick = 300
	stage.elite.update(stage, stage.run.wave_tick)
	_check(stage.elite.title() == "FINAL CUT" and stage.elite.enemy != null and stage.elite.maximum_health > 20,
		"Final Cut spawns a stronger dedicated elite")
	var original_style: State.Elite.Style = stage.elite.current.style
	stage.elite.winding_up = true
	stage.elite.strike_tick = stage.tick - State.Elite.BULL_TRAVEL_TICKS
	stage.elite.move(stage, Vector2.RIGHT, 10000.0, 55.0)
	_check(stage.elite.current.style != original_style, "Finale alternates distinctly telegraphed attacks")
	stage._knock_enemy(stage.elite.enemy, Vector2.ZERO, stage.elite.enemy.health)
	stage.run.wave_tick = Run.WAVE_TICKS - 1
	stage.step(Vector2.ZERO, Vector2.ZERO)
	_check(stage.run.phase == Run.Phase.WON and stage.run.can_continue_endless(), "Defeated elite enables the normal W10 victory")
	var stunts: Array[Run.Catalog.Card] = stage.run.stunts.duplicate()
	_check(stage.continue_endless() and not stage.continue_endless(), "Victory enters the W10 CUT exactly once")
	_finish_level_choices(stage)
	_check(stage.run.phase == Run.Phase.SHOP and stage.run.credits > 0, "Continuation retains its earned CUT and shop")
	stage.run.open_films()
	_check(not stage.run.offers.is_empty() and stage.run.offers.all(func(card: Run.Catalog.Card) -> bool: return card.is_encore),
		"Endless offers Encore without permanently increasing stunts")
	_check(stage.begin_scene(0) and stage.wave == 11 and stage.run.stunts == stunts, "W11 has no campaign indexing or permanent stacking")
	_check(stage.enemy_count_factor > 1.25, "Endless scales past Final Cut")
	stage.spawns_enabled = false
	for frame: int in range(Run.WAVE_TICKS):
		stage.step(Vector2.RIGHT if frame % 240 < 120 else Vector2.LEFT, Vector2.ZERO)
	_check(stage.completed_waves == 11 and stage.run.phase in [Run.Phase.SHOP, Run.Phase.LEVEL], "W11 plays its full duration and opens another CUT")
	_finish_level_choices(stage)
	stage.run.open_films()
	_check(stage.begin_scene(0) and stage.wave == 12 and not stage.elite.schedule.is_empty(),
		"W12 has an actual scheduled Elite and preserves the lineup")

func _test_controller() -> void:
	var game: Director = DIRECTOR.instantiate()
	game.progression_path = test_path + ".controller"
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var initial_profile: Dictionary = game.progress.snapshot()
	game._open_lab()
	game._close_lab()
	_check(game.progress.snapshot() == initial_profile, "Laboratory entry and exit do not create campaign progress")
	_check(not game.start_character_run(Content.GUEST_ID, 17, Tier.ORIGINAL)
		and not game.start_character_run(&"echo", 17, Tier.RELOADED), "Entry point enforces cast and difficulty locks")
	_check(game.start_character_run(&"echo", 17, Tier.ORIGINAL) and game.state.begin_scene(0),
		"Entry point starts an authorized run")
	var state: State = game.state
	state.kills = 27
	state.health = 1
	state.hit_ticks = 0
	state.shield_ticks = 0
	state.add_projectile(state.player_position, Vector2.ZERO, State.Faction.HOSTILE, 1)
	game._physics_process(State.STEP_SECONDS)
	_check(state.run.phase == Run.Phase.LOST and game.progress.has_achievement(&"first_blood")
		and game.progress.snapshot()["stats"]["losses"] == 1, "Real controller death saves the unlock")
	_check(game.start_character_run(Content.GUEST_ID, 17, Tier.ORIGINAL) and state.begin_scene(0)
		and state.variant == State.Roxy.Mode.SLINGSHOT and state.is_slingshot(), "Guest uses its own playable core")
	state.spawns_enabled = false
	for frame: int in range(34):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	state.step(Vector2.RIGHT, Vector2.RIGHT, true)
	_check(state.ability_count == 1 and state.roxy.throw_phase != State.Roxy.ThrowPhase.SWING, "Movement charges a real thrown weapon")
	game._set_paused(true)
	game._select(1)
	_check(game.progress.snapshot()["stats"]["abandoned"] == 1 and game.progress.snapshot()["stats"]["runs"] == 2,
		"Abort is registered once and keeps the previous loss")
	state.prepare(State.Fighter.Kind.ECHO, 17, State.Profile.Kind.GRAND, Tier.FINAL_CUT)
	state.run.wave = 9
	state.begin_scene(0)
	state.spawns_enabled = false
	state.run.wave_tick = 300
	state.elite.update(state, state.run.wave_tick)
	state._knock_enemy(state.elite.enemy, Vector2.ZERO, state.elite.enemy.health)
	state.run.wave_tick = Run.WAVE_TICKS - 1
	game._physics_process(State.STEP_SECONDS)
	var reloaded := Progress.new()
	_check(reloaded.load_from(game.progression_path) == OK and reloaded.is_endless_unlocked()
		and reloaded.has_personal_clear(&"echo", Tier.FINAL_CUT), "Final Cut win is on disk before pressing Continue")
	_check(game.continue_endless() and game.progress.snapshot()["stats"]["wins"] == 1, "Continuing cannot count victory twice")
	_finish_level_choices(state)
	state.run.open_films()
	state.begin_scene(0)
	state.spawns_enabled = false
	var campaign_kills: int = state.kills
	state.add_enemy(state.player_position + Vector2(30, 0), false)
	state._knock_enemy(state.enemies.back(), Vector2.ZERO, 99)
	game._physics_process(State.STEP_SECONDS)
	state.health = 1
	state.hit_ticks = 0
	state.shield_ticks = 0
	state.add_projectile(state.player_position, Vector2.ZERO, State.Faction.HOSTILE, 1)
	game._physics_process(State.STEP_SECONDS)
	_check(state.kills == campaign_kills + 1 and state.run.phase == Run.Phase.LOST, "Endless plays another kill and a real death")
	_check(reloaded.load_from(game.progression_path) == OK and reloaded.snapshot()["stats"]["runs"] == 3
		and reloaded.snapshot()["stats"]["kills"] == 27 + campaign_kills + 1
		and reloaded.snapshot()["records"]["echo"]["endless"]["reachedWave"] == 11,
		"Endless death persists the additional score and reached wave without a second run")
	game.free()

func _test_reward_content() -> void:
	var stage := State.new()
	stage.prepare(State.Fighter.Kind.ROXY, 310, State.Profile.Kind.GRAND, Tier.ORIGINAL, Content.GUEST_ID,
		[&"aftershock", &"second_unit", &"footwork", &"pickup_kit"])
	var films: Array[Run.Catalog.Card] = Run.Catalog.films(stage.run.content_rewards)
	for id: StringName in [&"aftershock", &"second_unit"]:
		var index: int = films.find_custom(func(card: Run.Catalog.Card) -> bool: return card.id == id)
		_check(index >= 0 and not Run.Catalog.films().any(func(card: Run.Catalog.Card) -> bool: return card.id == id),
			"Earned film enters the run pool while fresh profiles retain the original catalogue")
	var aftershock: Run.Catalog.Card = films[films.size() - 2]
	stage.run.offers = [Run.Catalog.film_variant(aftershock, 1)]
	stage.begin_scene(0)
	stage.run.wave_tick = 90
	stage.films.step(stage, stage.run)
	_check(stage.films.cues.size() == 2 and stage.films.cues[0].due < stage.films.cues[1].due,
		"Aftershock fires a separately warned delayed pair")
	var target := State.Enemy.new()
	target.position = stage.player_position + Vector2(30, 0)
	stage.films.on_kill(stage, stage.run, target, 6)
	_check(stage.shield_ticks == 18, "Unlocked film has an actual persistent stunt")
	stage.run.finish_scene(0)
	var stock: Array[Run.Catalog.Card] = Run.Catalog.shop(stage.run.content_rewards)
	stage.run.offers = [stock[stock.size() - 2], stock.back()]
	stage.run.credits = 100
	var original: Dictionary[StringName, float] = stage.current_loadout().values(stage.fighter, true)
	for index: int in range(2):
		var forecast: State.OfferPreview = stage.preview_offer(index)
		stage.apply_card(stage.run.buy(index, true))
		_check(forecast.after == stage.current_loadout().values(stage.fighter, true), "Unlocked shop item uses real preview and combat rules")
	var equipped: Dictionary[StringName, float] = stage.current_loadout().values(stage.fighter, true)
	_check(equipped[&"guard"] == original[&"guard"] + 10 and equipped[&"magnet"] == original[&"magnet"] + 20,
		"Rewards only change combat values after a purchase")

func _finale_fixture() -> State:
	var state := State.new()
	state.prepare(State.Fighter.Kind.ECHO, 17, State.Profile.Kind.GRAND, Tier.FINAL_CUT)
	state.run.wave = 9
	state.begin_scene(0)
	state.spawns_enabled = false
	return state

func _finish_level_choices(stage: State) -> void:
	while stage.run.phase == Run.Phase.LEVEL:
		stage.apply_card(stage.run.choose_upgrade(0))

func _report(token: String, id: StringName, difficulty: Run.Difficulty.Tier, outcome: Progress.Outcome) -> Progress.Report:
	var report := Progress.Report.new()
	report.token = token
	report.character_id = id
	report.difficulty = difficulty
	report.outcome = outcome
	report.wave = 10 if outcome == Progress.Outcome.WON else 2
	report.completed = 10 if outcome == Progress.Outcome.WON else 1
	return report

func _write(path: String, contents: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(contents)
	file.close()
	return true

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
