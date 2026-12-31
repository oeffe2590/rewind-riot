extends SceneTree

const Director = preload("res://src/director-cut.gd")
const State = Director.State
const Run = Director.Run
const Profile = Director.Profile
const Camera = Director.Camera
const Warnings = Director.Hud.Warnings
const SCENE = preload("res://director-cut.tscn")
const ROUTE: Array[Vector2] = [Vector2(535, 185), Vector2(535, 245), Vector2(105, 245),
	Vector2(105, 115), Vector2(535, 115)]

var game: Director
var capture_directory: String
var camera_only: bool
var preview_only: bool
var front_only: bool
var failures: int
var held: Dictionary[Key, bool] = {}
var captured_elite: bool
var captured_tiers: bool
var captured_stats: bool
var final_wave_frame_ms: PackedFloat32Array
var final_wave_peak: Vector2i

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or arguments.size() not in [1, 2] or (arguments.size() == 2 and arguments[1] not in ["camera", "preview", "front"]):
		printerr("Usage: graphical Godot --script res://tests/director-visual-test.gd -- OUTPUT_DIR [camera|preview|front]")
		quit(2)
		return
	capture_directory = arguments[0]
	camera_only = arguments.size() == 2 and arguments[1] == "camera"
	preview_only = arguments.size() == 2 and arguments[1] == "preview"
	front_only = arguments.size() == 2 and arguments[1] == "front"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	call_deferred("_run")

func _run() -> void:
	game = SCENE.instantiate()
	game.progression_path = "user://visual-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode() if front_only else ""
	root.add_child(game)
	await _focus_game()
	if front_only:
		await _test_front_menu()
		print("Director graphical front menu: %d failures." % failures)
		quit(1 if failures else 0)
		return
	if camera_only:
		await _test_camera()
		print("Director graphical camera acceptance: %d failures." % failures)
		quit(1 if failures else 0)
		return
	if preview_only:
		await _test_preview()
		await _test_film_lineup()
		print("Director graphical preview acceptance: %d failures." % failures)
		quit(1 if failures else 0)
		return
	await _capture("01-besetzung.png")
	_press(KEY_F1)
	await process_frame
	_check(game.lab != null, "F1 opens the separate arena from the cast menu")
	_press(KEY_F5)
	await process_frame
	_check(game.lab == null and game.menu.visible, "F5 returns to the cast menu")
	await _open_echo_form()
	game.menu.seed_field.text = "xyz"
	await _click(_button_named("Run starten"))
	_check(game.state.run.phase == Run.Phase.START and game.menu.seed_error.visible, "Invalid nonempty seed stays visible")
	game.menu.seed_field.text = "2590"
	await _click(_button_named("Run starten"))
	_check(game.state.run.seed_value == 2590 and game.state.profile == Profile.Kind.GRAND, "Mouse confirms Echo and exact Grand seed")
	await _capture("02-filmwahl.png")
	await _click(game.menu.buttons[_film()])
	_check(game.state.run.phase == Run.Phase.PLAY, "Mouse confirms a film")
	await _focus_game()
	_press(KEY_F3)
	_press(KEY_F1)
	_check(game.state.fighter == State.Fighter.Kind.ECHO and game.lab == null, "Variants and lab cannot change the run")
	game.set_physics_process(false)
	var position: Vector2 = game.state.player_position
	_key(KEY_D, true)
	for frame: int in range(24):
		game._physics_process(State.STEP_SECONDS)
	_key(KEY_D, false)
	_check(game.state.player_position.x > position.x + 30.0, "WASD movement reaches the running scene")
	game.set_physics_process(true)
	_press(KEY_ESCAPE)
	var frozen_tick: int = game.state.tick
	for frame: int in range(6):
		await physics_frame
	_check(game.paused and game.state.tick == frozen_tick, "Pause freezes the running scene")
	_press(KEY_ESCAPE)
	_check(not game.paused, "Escape resumes the running scene")
	game.set_physics_process(false)
	var bought: bool
	var late_pause: bool
	while game.state.run.phase == Run.Phase.PLAY:
		var wave: int = game.state.wave
		var waypoint: int
		while game.state.run.phase == Run.Phase.PLAY:
			var offset: Vector2 = _route_point(waypoint) - game.state.player_position
			if offset.length() < 23.0:
				waypoint = (waypoint + 1) % ROUTE.size()
				offset = _route_point(waypoint) - game.state.player_position
			_key(KEY_A, offset.x < -15.0)
			_key(KEY_D, offset.x > 15.0)
			_key(KEY_W, offset.y < -15.0)
			_key(KEY_S, offset.y > 15.0)
			var frame: int = game.state.run.wave_tick
			_key(KEY_SPACE, (wave == 1 and frame in range(45, 154)) or (wave > 1 and frame % 390 == 80))
			var step_start: int = Time.get_ticks_usec()
			game._physics_process(State.STEP_SECONDS)
			if game.state.run.wave_tick == frame and game.state.run.phase == Run.Phase.PLAY:
				if not game.has_focus:
					await _focus_game()
					if game.has_focus:
						continue
				_check(false, "Graphical step stalled; focus %s · pause %s" % [game.has_focus, game.paused])
				quit(1)
				return
			if wave == Run.WAVE_COUNT and frame == 550:
				await _capture("10-welle-zehn.png")
				_press(KEY_ESCAPE)
				late_pause = game.paused and game.state.run.stunts.size() == Run.FILM_SLOTS
				await _capture("11-pause-vier-filmreihen.png")
				await _click(game.menu.buttons[1])
				_check(game.stats_open and game.paused, "Stats can be inspected without resuming the match")
				await _capture("15-werte-spaete-pause.png")
				await _click(game.menu.buttons[0])
				_press(KEY_ESCAPE)
			if wave == Run.WAVE_COUNT and frame >= Run.WAVE_TICKS - 360:
				final_wave_peak = final_wave_peak.max(Vector2i(game.state.enemies.size(), game.state.projectiles.size()))
				await RenderingServer.frame_post_draw
				final_wave_frame_ms.append((Time.get_ticks_usec() - step_start) / 1000.0)
			if wave == 1 and frame == 105:
				await _capture("03-arena.png")
			if wave == 1 and frame == 140:
				_check(game.state.risk.fracture_warning > 0, "Held Space visibly warns of a fracture")
				await _capture("04-echo-zeitbruch.png")
			if wave == 2 and frame == 90:
				_check(game.state.sets.active != null, "Level-set choice is visible in the following wave")
				await _capture("07-schauplatz-arena.png")
			if not captured_elite and game.state.elite.winding_up and game.state.elite.enemy != null:
				captured_elite = true
				await _capture("08-elite.png")
		_clear_keys()
		if game.state.run.phase in [Run.Phase.WON, Run.Phase.LOST]:
			break
		while game.state.run.phase == Run.Phase.LEVEL:
			if wave == 1:
				await _capture("05-level-schauplaetze.png")
			var level: int = game.state.run.level
			await _click(game.menu.offer_buttons[0])
			_check(game.state.run.level == level, "Inspecting a level offer does not choose it")
			await _click(game.menu.confirm_button)
		_check(game.state.run.phase == Run.Phase.SHOP, "CUT transitions into the shop after W%d" % wave)
		if game.state.run.phase != Run.Phase.SHOP:
			break
		if wave == 1:
			await _capture("06-videothek.png")
		if not captured_tiers and game.state.run.offers.any(func(card: Run.Catalog.Card) -> bool: return card.tier > 0):
			captured_tiers = true
			await _capture("16-videothek-stufen.png")
		if not bought:
			var order: Array[int] = []
			var dodge_index: int = game.state.run.offers.find_custom(func(card: Run.Catalog.Card) -> bool: return card.id == &"dodge")
			if dodge_index >= 0:
				order.append(dodge_index)
			for index: int in range(game.state.run.offers.size()):
				if index != dodge_index:
					order.append(index)
			for index: int in order:
				if not game.state.preview_offer(index).can_confirm or game.state.run.offers[index].id == &"heal_now":
					continue
				var price: int = game.state.run.item_price(game.state.run.offers[index])
				var balance: int = game.state.run.credits
				await _click(game.menu.offer_buttons[index])
				_check(game.state.run.credits == balance, "Inspecting a shop offer does not spend credits")
				await _click(game.menu.confirm_button)
				bought = game.state.run.credits == balance - price
				_check(bought, "Real mouse purchase deducts the price on the selected button")
				await _capture("06-videothek-nach-kauf.png")
				break
		if not captured_stats and bought:
			captured_stats = true
			await _click(game.menu.stats_button)
			_check(game.stats_open and not game.state.run.equipment.is_empty(), "Shop stats show the real purchased item")
			await _capture("17-werte-ausruestung.png")
			await _click(game.menu.buttons[0])
		var film_button: Button = game.menu.footer_buttons[2]
		await _click(film_button)
		_check(game.state.run.phase == Run.Phase.FILM, "Next film opens after W%d" % wave)
		if game.state.run.phase != Run.Phase.FILM:
			break
		await _click(game.menu.buttons[_film()])
		_check(game.state.run.phase == Run.Phase.PLAY, "New film starts W%d" % (wave + 1))
		_check(game.camera.visible_world().get_center() == game.state.field.get_center()
			and game.camera.look_ahead == Vector2.ZERO, "The next wave starts with a centered camera")
	_check(captured_tiers and captured_stats, "Shop tier and gear screens were captured")
	_check(late_pause and not game.paused, "Final wave pauses and resumes with four active series")
	print("Rendered %s · wave %d · %d LP · %d kills · %s" % [Profile.NAMES[game.state.profile], game.state.wave,
		game.state.health, game.state.kills, Run.Phase.keys()[game.state.run.phase]])
	_check(bought and captured_elite and game.state.run.phase == Run.Phase.WON, "Rendered campaign reaches victory with a real purchase and elite encounter")
	await _capture("09-abspann.png")
	await _capture_melee()
	await _capture_enemy_roles()
	final_wave_frame_ms.sort()
	if not final_wave_frame_ms.is_empty():
		var p95: float = final_wave_frame_ms[ceili(final_wave_frame_ms.size() * 0.95) - 1]
		print("Rendered W10: %d samples, peak enemies/projectiles %s, p95 %.3f ms" %
			[final_wave_frame_ms.size(), final_wave_peak, p95])
	print("Director graphical acceptance: %d failures." % failures)
	quit(1 if failures else 0)

func _test_preview() -> void:
	_check(DisplayServer.get_name() == "X11" and DisplayServer.window_get_size() == Vector2i(640, 360)
		and root.get_visible_rect().size == Vector2(640, 360), "The preview runs under X11 at physical and logical 640 × 360")
	var state: State = game.state
	var run: Run = state.run
	var menu: Director.Menu = game.menu
	game.set_physics_process(false)
	game._prepare_run(State.Fighter.Kind.ECHO, 2590)
	state.begin_scene(0)
	run.finish_scene(0, false)
	run.credits = 11
	game._show_menu()
	var reckless: int = run.offers.find_custom(func(card: Run.Catalog.Card) -> bool: return card.id == &"reckless")
	_check(reckless == 1, "Echo seed 2590 has Reckless Cut in slot two")
	if reckless != 1:
		return
	_press(KEY_DOWN)
	await process_frame
	_check(menu.offer_buttons[reckless].has_focus() and menu.focused_offer == reckless, "Keyboard focus changes the purchase preview")
	_press(KEY_ENTER)
	await process_frame
	_check(run.credits == 11 and state.health == 10 and run.purchases == 0, "Enter on an offer inspects it")
	_check(_has_label("↑ 0,96 LP", Director.Menu.GAIN) and _has_label("↓ 8/8 LP", Director.Menu.LOSS)
		and _has_label("↑ 0,60 LP", Director.Menu.GAIN) and _has_label("↑ 0,37 LP", Director.Menu.GAIN),
		"Visible labels show Echo's exact improvement and HP loss")
	_check_cards_and_gutter()
	_check(_fits_scroll("Schaden je Treffer. Dauerhaft −2 maximale LP."), "Short Echo explanation is visible without scrolling")
	await _capture("18-echo-kaufvorschau.png")
	_press(KEY_RIGHT)
	_check(menu.confirm_button.has_focus(), "Right reaches the separate confirmation")
	_press(KEY_ENTER)
	await process_frame
	_check(run.credits == 3 and state.health == 8 and run.purchases == 1
		and menu.confirm_button.disabled and menu.confirm_button.text == "Gekauft", "Confirmed purchase updates state and sold label")
	await _capture("19-echo-gekauft.png")
	await _click(menu.offer_buttons[0])
	_check(menu.confirm_button.disabled and _has_label("Es fehlen 8 Cr", Director.Menu.LOSS)
		and _has_label("Wert", Director.Menu.MUTED), "Unaffordable numeric offer remains inspectable")
	await _capture("20-credits-fehlen.png")
	await _click(menu.stats_button)
	_check(game.stats_open and _has_label("Kopie 2", Director.Menu.INK), "Shop opens current Echo copy values")
	_check_cards_and_gutter()
	await _capture("21-echo-werte.png")
	await _click(menu.buttons[0])
	_check(not game.stats_open and menu.focused_offer == 0 and menu.stats_button.has_focus(), "Returning from stats preserves the inspected offer")

	game._prepare_run(State.Fighter.Kind.KNOX, 177245612)
	state.begin_scene(0)
	run.finish_scene(Run.LEVEL_XP)
	run.upgrades[&"bowling_alley"] = 1
	run.offers[1] = Run.Catalog.upgrades()[8]
	game._show_menu()
	await _joy(JOY_BUTTON_DPAD_DOWN)
	await _joy(JOY_BUTTON_A)
	_check(menu.focused_offer == 1 and run.level == 1 and run.upcoming_sets.is_empty()
		and menu.synergy_hint.text == "Synergien ↓", "Pad inspects a level with a visible synergy indicator")
	_check_cards_and_gutter()
	_check(_fits_scroll("Bowling Alley: Auch beide Teilgruppen explodieren mit größerem Radius."),
		"Short Knox synergy is visible without scrolling")
	await _capture("22-knox-level-up.png")
	await _click(menu.stats_button)
	_check(game.stats_open and _has_label("Lawinen-Wuchtbonus", Director.Menu.INK), "Level Up opens current Knox values")
	_check_cards_and_gutter()
	await _capture("23-knox-werte.png")
	await _click(menu.buttons[0])
	await _click(menu.offer_buttons[1])
	await _joy(JOY_BUTTON_DPAD_RIGHT)
	_check(menu.confirm_button.has_focus(), "Pad reaches level confirmation")
	await _joy(JOY_BUTTON_A)
	_check(run.level == 2 and run.rank(&"impact") == 1 and run.upcoming_sets.size() == 1 and run.phase == Run.Phase.SHOP,
		"Pad confirms one upgrade and queues its location")
	var cash: int = run.credits
	run.credits = cash + 40
	game._show_menu()
	var price: int = run.reroll_price()
	var old_card: Run.Catalog.Card = run.offers[0]
	await _click(menu.footer_buttons[0])
	_check(run.credits == cash + 40 - price and run.reroll_price() == price + 2
		and run.offers[0] != old_card and menu.focused_offer == 0
		and run.offers[0].display_name() in menu.detail_title.text, "Mouse reroll immediately refreshes the comparison")
	run.credits = 0
	run.upgrades.erase(&"bowling_alley")
	run.offers = [Run.Catalog.specials()[3]]
	game._show_menu()
	_check(not _has_label("Wert", Director.Menu.MUTED) and not _has_label("Jetzt", Director.Menu.MUTED)
		and menu.synergy_hint.text.is_empty(), "Qualitative unavailable card has neither an empty table nor a synergy hint")
	await _capture("24-qualitativ-ohne-tabelle.png")

	game._prepare_run(State.Fighter.Kind.ROXY, 310)
	state.begin_scene(0)
	run.finish_scene(0)
	run.credits = 50
	run.offers = [Run.Catalog.shop()[13], Run.Catalog.shop()[5], Run.Catalog.specials()[6]]
	run.upgrades[&"double_trouble"] = 1
	run.upgrades[&"puppeteer"] = 1
	game._show_menu()
	_check(_has_label("↓ 32 %", Director.Menu.GAIN) and _has_label("↑ 7 LP", Director.Menu.GAIN),
		"On the Edge uses a green down arrow for the lower threshold")
	await _capture("25-roxy-zugschwelle.png")
	await _click(menu.offer_buttons[1])
	_check(menu.synergy_hint.text == "Synergien ↓" and menu.detail_scroll.scroll_vertical == 0,
		"Both Roxy synergies are announced before scrolling")
	await _capture("26-roxy-synergie-hinweis.png")
	await _joy(JOY_BUTTON_DPAD_RIGHT)
	await _joy(JOY_BUTTON_DPAD_RIGHT)
	_check(menu.detail_scroll.has_focus(), "Pad can focus the scrollable preview")
	for index: int in range(6):
		await _joy(JOY_BUTTON_DPAD_DOWN)
		if menu.detail_scroll.scroll_vertical > 0 and not menu.detail_scroll.has_focus():
			break
	_check(menu.detail_scroll.scroll_vertical > 0 and _has_label("Synergien", Director.Menu.ACCENT),
		"Long comparison scrolls by pad to both synergy descriptions")
	await _capture("27-roxy-synergien.png")
	await _click(menu.stats_button)
	_check(game.stats_open and _has_label("Kettenreichweite", Director.Menu.INK), "Roxy stats list the ball and chain")
	_check_cards_and_gutter()
	await _capture("28-roxy-werte.png")
	_press(KEY_UP)
	_press(KEY_DOWN)
	await process_frame
	_check(menu.detail_scroll.scroll_vertical > 0, "Keyboard scrolls long stats")
	await _click(menu.buttons[0])

func _test_film_lineup() -> void:
	var state: State = game.state
	var run: Run = state.run
	var menu: Director.Menu = game.menu
	game._prepare_run(State.Fighter.Kind.ROXY, 310)
	state.begin_scene(0)
	run.finish_scene(0)
	run.open_films()
	game._show_menu()
	_check(menu.buttons[0].text.ends_with("Neue Reihe") and menu.buttons[1].text.ends_with("Stunt aufwerten")
		and menu.buttons[1].text.contains(" II"), "Mixed film choice labels premiere and sequel")
	await _capture("29-filmreihen-auswahl.png")
	var sequence: Run.Catalog.Card = run.offers[1]
	await _click(menu.buttons[1])
	_check(run.phase == Run.Phase.PLAY and run.stunt_rank(sequence.id) == 2 and run.stunts.size() == 1,
		"Clicking a sequel replaces its own active rank")
	_press(KEY_ESCAPE)
	await process_frame
	_check(game.paused and _has_label(sequence.display_name() + "\n" + sequence.stunt, Director.Menu.MUTED),
		"Pause labels the current stunt rank")
	await _capture("30-filmreihen-pause.png")

func _check_cards_and_gutter() -> void:
	var menu: Director.Menu = game.menu
	for index: int in range(1, menu.offer_buttons.size()):
		var first: Rect2 = menu.offer_buttons[index - 1].get_global_rect()
		var second: Rect2 = menu.offer_buttons[index].get_global_rect()
		_check(second.position.y - first.end.y >= 5.0, "Offer focus frames have clear vertical spacing: %s to %s" % [first, second])
	var bar: VScrollBar = menu.detail_scroll.get_v_scroll_bar()
	if bar.is_visible_in_tree():
		_check(bar.get_global_rect().position.x - menu.detail_content.get_global_rect().end.x >= 8.0,
			"Readable right gutter before the scrollbar")

func _fits_scroll(value: String) -> bool:
	var label: Label = _find_label(game.menu.detail_content, value)
	return label != null and game.menu.detail_scroll.get_global_rect().encloses(label.get_global_rect())

func _has_label(value: String, tone: Color) -> bool:
	var label: Label = _find_label(game.menu.surface, value)
	return label != null and label.get_theme_color(&"font_color").is_equal_approx(tone)

func _find_label(node: Node, value: String) -> Label:
	if node is Label and node.text == value:
		return node
	for child: Node in node.get_children():
		var label: Label = _find_label(child, value)
		if label != null:
			return label
	return null

func _button_named(text: String) -> Button:
	for button: Button in game.menu.buttons:
		if button.text == text:
			return button
	_check(false, "Menu button exists: " + text)
	return game.menu.buttons[0]

func _open_echo_form() -> void:
	await _click(_button_named("Spielen"))
	await _click(game.menu.buttons[0])
	await _click(_button_named("Kampagne wählen"))

func _test_front_menu() -> void:
	var state: State = game.state
	var profile_path: String = game.progression_path
	_check(not game.progress.is_character_unlocked(State.Content.GUEST_ID), "A fresh display profile keeps the mystery locked")
	await _capture("32-hauptmenue.png")
	await _click(_button_named("Spielen"))
	_check(game.menu.buttons.size() >= 5 and not _has_text(game.menu.surface, "Vera")
		and not _has_text(game.menu.surface, "Slingshot"), "Cast contains the black VHS without a name or skill")
	await _capture("33-besetzung-mystery.png")
	await _click(game.menu.buttons[3])
	_check(_has_text(game.menu.surface, "Fortschritt 0 / 25") and not _has_text(game.menu.surface, "Vera"),
		"Locked detail only shows the requirement and progress")
	await _capture("34-mystery-bedingung.png")
	await _joy(JOY_BUTTON_B)
	await _click(game.menu.buttons[0])
	await _click(_button_named("Kampagne wählen"))
	await _click(game.menu.buttons[1])
	_check(_button_named("Run starten").disabled and _has_text(game.menu.surface, "Sieger auf I: 0 / 1"),
		"Locked difficulty details are inspectable without allowing a run")
	await _capture("35-stufenwahl-gesperrt.png")
	await _click(game.menu.buttons[0])
	game.menu.seed_field.text = "2590"
	await _click(_button_named("Run starten"))
	await _click(game.menu.buttons[0])
	game.set_physics_process(false)
	var opening_title: String = state.run.film.title
	var waypoint: int
	while state.run.phase == Run.Phase.PLAY and state.kills < 25:
		var offset: Vector2 = _route_point(waypoint) - state.player_position
		if offset.length() < 23:
			waypoint = (waypoint + 1) % ROUTE.size()
			offset = _route_point(waypoint) - state.player_position
		state.step(Vector2(signf(offset.x) if absf(offset.x) > 15.0 else 0.0,
			signf(offset.y) if absf(offset.y) > 15.0 else 0.0).limit_length(), Vector2.ZERO)
	if state.run.phase != Run.Phase.PLAY and state.kills < 25:
		game._show_menu()
		while state.run.phase == Run.Phase.LEVEL:
			await _click(game.menu.offer_buttons[0])
			await _click(game.menu.confirm_button)
		await _click(game.menu.footer_buttons[2])
		await _click(game.menu.buttons[0])
		waypoint = 0
		while state.run.phase == Run.Phase.PLAY and state.kills < 25:
			var offset: Vector2 = _route_point(waypoint) - state.player_position
			if offset.length() < 23:
				waypoint = (waypoint + 1) % ROUTE.size()
			state.step(offset.normalized(), Vector2.ZERO)
	_check(state.kills >= 25 and state.run.phase == Run.Phase.PLAY, "Normal Grand combat earns the mystery unlock")
	_press(KEY_ESCAPE)
	await _click(game.menu.buttons[2])
	_check(state.run.phase == Run.Phase.ABORTED and _has_text(game.menu.surface, "Neue VHS"),
		"Returning from combat reveals the earned VHS on its own summary")
	await _capture("36-vhs-enthuellung.png")
	root.remove_child(game)
	game.queue_free()
	game = SCENE.instantiate()
	game.progression_path = profile_path
	root.add_child(game)
	await _focus_game()
	state = game.state
	game.set_physics_process(false)
	_check(game.progress.is_character_unlocked(State.Content.GUEST_ID) and game.progress.snapshot()["stats"]["runs"] == 1,
		"Game reload reads the legitimately unlocked guest and does not repeat the run")
	await _click(_button_named("Collection"))
	await _click(game.menu.buttons[11])
	_check(game.menu.front_page == Director.Menu.Page.CHARACTER and _has_text(game.menu.surface, "Slingshot"),
		"Collection opens the newly discovered character and personal VHS shelf")
	await _capture("37-collection-regal.png")
	await _click(_button_named("Als Favorit merken"))
	await _click(_button_named("Zurück"))
	await _click(_button_named("Favoriten"))
	_check(_has_text(game.menu.surface, "Vera"), "Favorites filter shows the selected unlocked VHS")
	await _capture("38-collection-favorit.png")
	await _click(_button_named("Movies"))
	await _click(_button_named("Alle"))
	await _capture("39-collection-movies.png")
	await _click(_button_named(opening_title + "\nEntdeckt"))
	_check(game.menu.front_page == Director.Menu.Page.ENTRY and _has_text(game.menu.surface, "Stunt auf Stufe I"),
		"An actual discovered film opens a separate detail card")
	await _capture("39b-collection-film-detail.png")
	await _click(_button_named("Collection"))
	await _click(_button_named("Enemies"))
	await _capture("40-collection-enemies.png")
	await _click(_button_named("Items"))
	await _capture("41-collection-items.png")
	await _click(_button_named("Hauptmenü"))
	await _click(_button_named("Erfolge"))
	_check(_has_text(game.menu.surface, "First Blood   25/25"), "Achievements render saved progress")
	await _capture("42-erfolge.png")
	await _click(_button_named("Hauptmenü"))
	await _click(_button_named("Statistiken"))
	await _capture("43-statistiken.png")
	await _click(_button_named("Hauptmenü"))
	await _click(_button_named("Spielen"))
	await _click(game.menu.buttons[3])
	await _click(_button_named("Kampagne wählen"))
	game.menu.seed_field.text = "310"
	await _click(_button_named("Run starten"))
	await _click(game.menu.buttons[0])
	_check(state.is_slingshot() and state.run.seed_value == 310, "Unlocked guest starts a seeded run through the normal controls")
	await _capture("44-mystery-spielbar.png")
	await _test_front_finale()

func _test_front_finale() -> void:
	var state: State = game.state
	for tier: int in range(Run.Difficulty.Tier.FINAL_CUT):
		for index: int in range(Run.Difficulty.REQUIRED_WINNERS[tier + 1]):
			var report := State.Progress.Report.new()
			report.token = "visual-tier-%d-cast-%d" % [tier, index]
			report.character_id = State.Content.STARTING_IDS[index]
			report.difficulty = tier as Run.Difficulty.Tier
			report.outcome = State.Progress.Outcome.WON
			report.completed = Run.WAVE_COUNT
			report.wave = Run.WAVE_COUNT
			game.progress.record(report)
	_press(KEY_ESCAPE)
	await _click(game.menu.buttons[2])
	await _click(_button_named("Hauptmenü"))
	await _open_echo_form()
	await _click(game.menu.buttons[5])
	_check(_has_text(game.menu.surface, "Final Cut in W10 besiegen") and not _button_named("Run starten").disabled,
		"Final Cut shows its required objective before starting")
	await _capture("45-final-cut-pflichtziel.png")
	game.menu.seed_field.text = "2590"
	await _click(_button_named("Run starten"))
	state.run.wave = Run.WAVE_COUNT - 1
	await _click(game.menu.buttons[0])
	state.spawns_enabled = false
	state.run.wave_tick = 300
	state.elite.update(state, state.run.wave_tick)
	state.elite.enemy.position = state.player_position + Vector2(192, -49)
	state.elite.winding_up = true
	state.elite.strike_tick = state.tick + 36
	state.elite.strike_direction = Vector2.LEFT
	await _capture("46-final-cut-arena.png")
	state.run.wave_tick = Run.WAVE_TICKS - 1
	game._physics_process(State.STEP_SECONDS)
	_check(_has_text(game.menu.surface, "Das Finale blieb unbezwungen."), "Timer loss explains the unfinished finale")
	await _capture("47-final-cut-niederlage.png")
	var previous_seed: int = state.run.seed_value
	await _click(_button_named("Replay · gleicher Seed"))
	_check(state.run.phase == Run.Phase.FILM and state.run.difficulty == Run.Difficulty.Tier.FINAL_CUT
		and state.run.seed_value == previous_seed, "Replay keeps the tier and the exact seed")
	state.run.wave = Run.WAVE_COUNT - 1
	await _click(game.menu.buttons[0])
	state.spawns_enabled = false
	state.run.wave_tick = 300
	state.elite.update(state, state.run.wave_tick)
	state._knock_enemy(state.elite.enemy, Vector2.ZERO, state.elite.enemy.health)
	state.run.wave_tick = Run.WAVE_TICKS - 1
	game._physics_process(State.STEP_SECONDS)
	_check(game.progress.is_endless_unlocked() and state.run.phase == Run.Phase.WON,
		"Winning W10 saves the result and shows the new Tape action")
	await _capture("48-final-cut-sieg.png")
	var result_buttons: Array[Button] = game.menu.buttons
	for index: int in range(1, result_buttons.size()):
		_check(not result_buttons[index - 1].get_global_rect().intersects(result_buttons[index].get_global_rect()),
			"Result actions do not overlap at the default viewport")
	_check(Rect2(0, 0, 640, 360).encloses(result_buttons.back().get_global_rect()), "Endless Tape fits inside the result footer")
	await _click(_button_named("Endless Tape"))
	while state.run.phase == Run.Phase.LEVEL:
		await _click(game.menu.offer_buttons[0])
		await _click(game.menu.confirm_button)
	await _click(game.menu.footer_buttons[2])
	await _capture("49-endless-encore.png")
	await _click(game.menu.buttons[0])
	_check(state.wave == 11 and state.run.is_endless, "Continuing from the result really starts W11")
	_press(KEY_ESCAPE)
	await _click(game.menu.buttons[2])
	await _click(_button_named("Hauptmenü"))
	await _open_echo_form()
	await _click(_button_named("Endless Tape"))
	_check(state.run.standalone_tape and state.run.phase == Run.Phase.FILM,
		"An already unlocked tape is reachable from later new runs")
	previous_seed = state.run.seed_value
	await _click(game.menu.buttons[0])
	_press(KEY_ESCAPE)
	await _click(_button_named("Run beenden · Besetzung"))
	await _click(_button_named("Neuer Run · neuer Seed"))
	_check(state.run.standalone_tape and state.run.phase == Run.Phase.FILM and state.run.seed_value != previous_seed
		and game.menu.seed_text == str(state.run.seed_value), "Fresh seed preserves standalone Tape and updates the remembered seed")

func _has_text(node: Node, fragment: String) -> bool:
	if (node is Label or node is Button) and fragment in node.text:
		return true
	for child: Node in node.get_children():
		if _has_text(child, fragment):
			return true
	return false

func _test_camera() -> void:
	var state: State = game.state
	var viewport: Rect2 = Camera.VIEWPORT
	_check(root.size == Vector2i(1280, 720), "The unchanged 2× window is used")
	_check(game.menu.buttons[0].has_focus(), "Main menu initially focuses Play")
	await _joy(JOY_BUTTON_A)
	await _capture("01-besetzung-2x.png")
	await _joy(JOY_BUTTON_DPAD_RIGHT)
	_check(game.menu.buttons[1].has_focus(), "Gamepad D-pad reaches Knox")
	await _joy(JOY_BUTTON_DPAD_LEFT)
	await _joy(JOY_BUTTON_A)
	_check(game.menu.front_page == Director.Menu.Page.CHARACTER, "Gamepad opens personal VHS details")
	await _joy(JOY_BUTTON_A)
	game.menu.seed_field.text = "2590"
	_button_named("Run starten").grab_focus()
	await _joy(JOY_BUTTON_A)
	_check(state.profile == Profile.Kind.GRAND and state.run.seed_value == 2590, "Gamepad A starts the selected cast on Grand")
	var offers: Array[Run.Catalog.Card] = state.run.offers.duplicate()
	game.set_physics_process(false)
	await _click(game.menu.buttons[_film()])
	_check(state.player_position == state.field.get_center()
		and game.camera.visible_world().get_center() == state.player_position, "The stage opens centered on Grand")
	_check(game.stage.clip_contents and game.stage.get_global_rect() == viewport and game.hud.position == Vector2.ZERO,
		"Clipped combat stage and independent HUD have fixed screen geometry")
	state.spawns_enabled = false
	await _capture("02-mitte.png")

	var baseline: Image = root.get_texture().get_image()
	var offscreen: Vector2 = Vector2(326, viewport.position.y - 5)
	state.add_enemy(game.view.to_local(offscreen), false)
	await RenderingServer.frame_post_draw
	var actual: Image = root.get_texture().get_image()
	_check(actual.get_pixelv(Vector2i(offscreen)) == baseline.get_pixelv(Vector2i(offscreen)),
		"Offscreen enemies cannot draw into the HUD margin")
	state.enemies.clear()

	var world: Rect2 = game.camera.visible_world()
	var shot_origin: Vector2 = Vector2(state.player_position.x, world.position.y - 7)
	state.add_projectile(shot_origin, Vector2.DOWN * 310, State.Faction.HOSTILE, 1)
	state.add_projectile(shot_origin + Vector2(11, -4), Vector2.DOWN * 300, State.Faction.HOSTILE, 1)
	var markers: Array[Warnings.Marker] = game.hud.warnings.collect(state, world)
	_check(markers.size() == 1 and markers[0].direction == Vector2.UP, "Incoming shots share one north warning")
	await _capture("03-randwarnung.png")
	var marker_screen: Vector2 = markers[0].position - world.position + viewport.position if not markers.is_empty() else Vector2.ZERO
	var color: Color = root.get_texture().get_image().get_pixelv(Vector2i(marker_screen))
	_check(color.r > 0.7 and color.g < 0.6, "The committed draw shows a red warning arrow in the expected pixels")
	state.projectiles.clear()

	var start: Vector2 = game.camera.origin
	_drive(KEY_D, 46)
	_check(game.camera.origin.x > start.x and game.camera.look_ahead.x > 0.0, "Camera follows a real WASD run")
	await _aim_at(Vector2(570, 186), KEY_D)
	var before_turn: Vector2 = game.camera.origin
	_drive(KEY_A, 1)
	_check(game.camera.origin.distance_to(before_turn) <= Camera.MAX_FOLLOW_STEP and game.camera.look_ahead.x > 0,
		"Camera reverses smoothly on keyboard turn")
	_drive(KEY_A, 35)
	_check(game.camera.look_ahead.x < 0 and game.camera.origin.x < before_turn.x, "Camera follows the reversed movement")
	await _capture("04-richtungswechsel.png")

	_key(KEY_S, true)
	_drive(KEY_D, 210)
	_key(KEY_S, false)
	world = game.camera.visible_world()
	_check(world.end == state.field.end and state.field.encloses(world), "Camera clamps to bottom-right without outside space")
	await _aim_at(Vector2(594, 265))
	await _aim_at(Vector2(612, 44), KEY_NONE, false)
	await _capture("05-rechts-unten.png")
	_press(KEY_ESCAPE)
	var frozen_tick: int = state.tick
	var frozen_camera: Vector2 = game.camera.origin
	for step: int in range(8):
		game._physics_process(State.STEP_SECONDS)
	_check(game.paused and state.tick == frozen_tick and game.camera.origin == frozen_camera, "Pause freezes both world and camera")
	await _capture("06-pause.png")
	_press(KEY_ESCAPE)
	_check(game.camera.origin == frozen_camera and not game.paused, "Resume keeps the paused framing")

	# Use a loss fixture to exercise the normal result buttons.
	for hit: int in range(state.max_health):
		state.shield_ticks = 0
		state.hit_ticks = 0
		state._hurt_player(1)
	game._physics_process(State.STEP_SECONDS)
	_check(state.run.phase == Run.Phase.LOST and not game.stage.visible, "Result replaces the current framing")
	await _click(game.menu.buttons[0])
	_check(state.run.phase == Run.Phase.FILM and state.run.seed_value == 2590 and state.profile == Profile.Kind.GRAND
		and game.camera.visible_world().get_center() == state.field.get_center(), "Restart retains seed and resets camera")
	for index: int in range(offers.size()):
		_check(state.run.offers[index].id == offers[index].id, "Restart reproduces film offers")
	await _click(game.menu.buttons[_film()])
	_check(game.camera.visible_world().get_center() == state.player_position and game.camera.look_ahead == Vector2.ZERO,
		"Replay starts at the same camera origin")
	_press(KEY_ESCAPE)
	await _click(game.menu.buttons[2])
	_check(state.run.phase == Run.Phase.ABORTED, "Abort opens the run summary")
	await _click(_button_named("Hauptmenü"))
	_check(game.menu.seed_text == "2590" and game.menu.buttons[0].has_focus(), "Home retains the last seed")
	_press(KEY_F1)
	_check(game.lab != null and not game.stage.visible and not game.hud.visible, "F1 opens the isolated lab")
	_press(KEY_F5)
	_check(game.lab == null and game.menu.visible and game.menu.seed_text == "2590", "F5 returns without changing the seed")
	await _open_echo_form()
	await _click(_button_named("Seed leeren"))
	await _click(_button_named("Run starten"))
	_check(state.run.seed_value > 0 and game.menu.seed_text == str(state.run.seed_value), "Clear seed starts a fresh random run")

func _drive(key: Key, steps: int) -> void:
	_key(key, true)
	for step: int in range(steps):
		game._physics_process(State.STEP_SECONDS)
	_key(key, false)

func _aim_at(cursor: Vector2, key: Key = KEY_NONE, inside: bool = true) -> void:
	root.warp_mouse(cursor)
	await create_timer(0.06).timeout
	var actual: Vector2 = root.get_mouse_position()
	_check(actual.distance_to(cursor) < 2.0, "X11 pointer reached the requested viewport position")
	var target: Vector2 = game.view.to_local(actual)
	var expected: Vector2 = (target - game.state.player_position).normalized()
	var mouse := InputEventMouseButton.new()
	mouse.position = actual
	mouse.global_position = actual
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	if key != KEY_NONE:
		_drive(key, 1)
	else:
		game._physics_process(State.STEP_SECONDS)
	_check(game.controls.uses_mouse == inside, "Only the visible stage accepts manual mouse aim")
	if inside:
		_check(game.state.player_facing.dot(expected) > 0.999, "Aim uses the displayed world coordinates at the same tick")
	mouse = mouse.duplicate()
	mouse.pressed = false
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()

func _focus_game() -> void:
	root.grab_focus()
	for attempt: int in range(20):
		if root.has_focus() and game.has_focus:
			return
		await create_timer(0.05).timeout
	_check(false, "X11 window could not get focus")

func _route_point(index: int) -> Vector2:
	var relative: Vector2 = (ROUTE[index] - State.FIELD.position) / State.FIELD.size
	return game.state.field.position + relative * game.state.field.size

func _joy(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func _capture_melee() -> void:
	var state: State = game.state
	game._prepare_run(State.Fighter.Kind.KNOX, 2590)
	state.begin_scene(0)
	state.spawns_enabled = false
	state.add_enemy(state.field.get_center() + Vector2(67, 0), false)
	game.menu.hide()
	game.stage.show()
	game.hud.show()
	_key(KEY_D, true)
	for frame: int in range(33):
		game._physics_process(State.STEP_SECONDS)
	_key(KEY_D, false)
	_key(KEY_W, true)
	for frame: int in range(11):
		game._physics_process(State.STEP_SECONDS)
	_check(state.risk.piles.size() == 1, "Knox detaches a real pile using WASD")
	await _capture("12-knox-lawine.png")
	_clear_keys()
	game._prepare_run(State.Fighter.Kind.ROXY, 2590)
	state.begin_scene(0)
	state.spawns_enabled = false
	var pivot: Vector2 = state.roxy.balls[0].position
	state.add_enemy(pivot.lerp(state.player_position, 0.45), false)
	_key(KEY_SPACE, true)
	_key(KEY_A, true)
	for frame: int in range(25):
		game._physics_process(State.STEP_SECONDS)
	_key(KEY_A, false)
	var captured_release: bool = false
	for frame: int in range(230):
		game._physics_process(State.STEP_SECONDS)
		if not captured_release and state.risk.meter >= State.Loadout.surge_threshold(0) and state.risk.meter < 0.9:
			await _capture("31-roxy-zug-bereit.png")
			var frame_image: Image = root.get_texture().get_image()
			var green: Color = frame_image.get_pixel(roundi(470.0 * frame_image.get_width() / 640.0),
				roundi(336.0 * frame_image.get_height() / 360.0))
			_check(green.g > green.r and green.g > green.b, "Roxy's in-arena bar turns green at the release threshold")
			captured_release = true
		if state.risk.snap_direction != Vector2.ZERO:
			break
	_check(captured_release and state.risk.snap_direction != Vector2.ZERO,
		"Held Space passes the release window before the chain snaps")
	await _capture("13-roxy-rueckschlag.png")
	_clear_keys()

func _capture_enemy_roles() -> void:
	var state: State = game.state
	game._prepare_run(State.Fighter.Kind.ECHO, 2590)
	state.run.wave = 5
	state.run.offers = [State.Catalog.films()[8]]
	state.begin_scene(0)
	state.spawns_enabled = false
	var patterns: Array[State.EnemyPattern] = [State.EnemyPattern.INTERCEPTOR, State.EnemyPattern.MAGNET,
		State.EnemyPattern.SPLITTER, State.EnemyPattern.SHIELD_BEARER, State.EnemyPattern.TRAPPER]
	var positions: Array[Vector2] = [Vector2(185, 215), Vector2(365, 259), Vector2(484, 259),
		Vector2(479, 127), Vector2(286, 129)]
	for index: int in range(patterns.size()):
		state.add_enemy(positions[index] + state.field.get_center() - State.FIELD.get_center(), false)
		state.enemy_roles.configure(state.enemies.back(), patterns[index], state.tick - 38)
	for frame: int in range(10):
		state.step(Vector2.LEFT, Vector2.UP)
	_check(not state.enemy_roles.snares.is_empty(), "Trapper has a visible cue in the role capture")
	await _capture("14-gegnerrollen.png")

func _film() -> int:
	for index: int in range(game.state.run.offers.size()):
		if game.state.run.offers[index].id in [&"blackout", &"frozen", &"canyon"]:
			return index
	return 0

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_check(image.save_png(capture_directory.path_join(filename)) == OK, "Save " + filename)

func _click(button: Button) -> void:
	var position: Vector2
	var confirmed: bool
	for attempt: int in range(35):
		if not root.has_focus() or not game.has_focus:
			root.grab_focus()
		elif button.is_visible_in_tree() and not button.disabled:
			var bounds: Rect2 = button.get_global_rect()
			if attempt > 0 and bounds.has_point(root.get_mouse_position()):
				position = root.get_mouse_position()
				confirmed = true
				break
			if bounds.has_area() and attempt % 4 == 0:
				root.warp_mouse(bounds.get_center())
		await create_timer(0.02).timeout
	if not confirmed:
		_check(false, "X11 pointer did not reach %s (cursor %s, bounds %s, focused %s)" %
			[button.text, root.get_mouse_position(), button.get_global_rect(), root.has_focus() and game.has_focus])
		quit(1)
		return
	var mouse := InputEventMouseButton.new()
	mouse.position = position
	mouse.global_position = position
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	await process_frame
	mouse = mouse.duplicate()
	mouse.pressed = false
	root.push_input(mouse, true)
	await process_frame
	_check(game.get_viewport().get_visible_rect().size == Vector2(640, 360), "Logical viewport is 640 × 360")

func _press(keycode: Key) -> void:
	_key(keycode, true)
	_key(keycode, false)

func _key(keycode: Key, pressed: bool) -> void:
	if held.get(keycode, false) == pressed:
		return
	held[keycode] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _clear_keys() -> void:
	for keycode: Key in held.keys():
		_key(keycode, false)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
