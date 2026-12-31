extends "res://src/director-menu.gd"

const Catalog = Run.Catalog
const Collection = preload("res://src/director-collection.gd")
const Content = Director.Content
const Progress = Director.Progress
const Difficulty = Run.Difficulty
const ROMAN: Array[String] = ["I", "II", "III", "IV", "V", "VI"]
const PAGE_SIZE: int = 6
const FRESH_RUN_ACTION: int = 7

enum Page { HOME, CAST, CHARACTER, DIFFICULTY, COLLECTION, ENTRY, ACHIEVEMENTS, STATISTICS, RESULT }

signal run_requested(character_id: StringName, seed_value: int, tier: Difficulty.Tier, tape: bool)
signal lab_requested
signal exit_requested(force: bool)

var progress: Progress
var director_state: Director
var front_page: Page = Page.HOME
var character_parent: Page = Page.CAST
var selected_character: StringName = &"echo"
var selected_tier: Difficulty.Tier = Difficulty.Tier.ORIGINAL
var cast_page: int
var category_index: int
var filter_index: int
var collection_page: int
var achievement_page: int
var selected_entry: Collection.Entry
var is_front_visible: bool

class Portrait:
	extends Control

	var kind: int
	var tint: Color
	var is_locked: bool

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Color("#080d14") if is_locked else Color("#162a36"))
		draw_rect(Rect2(Vector2.ZERO, size), tint.darkened(0.45), false, 1.0)
		if is_locked:
			draw_rect(Rect2(center - Vector2(18, 12), Vector2(36, 24)), Color("#263640"), false, 2.0)
			for offset: float in [-9.0, 9.0]:
				draw_circle(center + Vector2(offset, 0), 4, Color("#6a7d86"), false, 1.5, true)
			draw_line(center + Vector2(-4, 0), center + Vector2(4, 0), Color("#6a7d86"), 1.5)
			return
		match kind:
			0:
				for offset: float in [-12.0, 0.0, 12.0]:
					draw_arc(center + Vector2(offset, 0), 9, -1.15, 2.55, 24, tint, 2.0, true)
			1:
				draw_colored_polygon(PackedVector2Array([center + Vector2(-19, -10), center + Vector2(14, -10),
					center + Vector2(20, 10), center + Vector2(-12, 10)]), tint)
				draw_line(center + Vector2(-3, -13), center + Vector2(4, 13), Color("#101d28"), 3)
			2, 3:
				var tip: Vector2 = center + Vector2(12, -6 if kind == 2 else -12)
				draw_line(center + Vector2(-15, 11), tip, tint, 2.0, true)
				draw_circle(tip, 8, tint, kind == 2, -1.0 if kind == 2 else 2.0, true)

func show_phase(state: Director, offer_index: int = 0, return_from_stats: bool = false) -> void:
	director_state = state
	if state.run.phase == Run.Phase.START:
		_render_front()
	elif state.run.phase in [Run.Phase.WON, Run.Phase.LOST, Run.Phase.ABORTED]:
		_show_result()
	else:
		is_front_visible = false
		super.show_phase(state, offer_index, return_from_stats)

func show_pause(state: Director) -> void:
	is_front_visible = false
	super.show_pause(state)

func show_stats(state: Director) -> void:
	is_front_visible = false
	super.show_stats(state)

func reset_front() -> void:
	front_page = Page.HOME

func remember_seed() -> void:
	if is_instance_valid(seed_field) and seed_field.is_inside_tree():
		seed_text = seed_field.text

func back_from_front() -> bool:
	if is_audio_open:
		audio_closed.emit()
		return true
	if not visible or not is_front_visible:
		return false
	match front_page:
		Page.HOME: return false
		Page.CHARACTER: _go(character_parent)
		Page.DIFFICULTY:
			remember_seed()
			_go(Page.CHARACTER)
		Page.ENTRY: _go(Page.COLLECTION)
		Page.RESULT: selected.emit(1)
		_: _go(Page.HOME)
	return true

func _go(page: Page) -> void:
	front_page = page
	_render_front()

func _render_front() -> void:
	_reset()
	seed_field = null
	is_front_visible = true
	match front_page:
		Page.HOME: _home()
		Page.CAST: _cast()
		Page.CHARACTER: _character()
		Page.DIFFICULTY: _difficulty()
		Page.COLLECTION: _collection()
		Page.ENTRY: _entry()
		Page.ACHIEVEMENTS: _achievements()
		Page.STATISTICS: _statistics()
		_: _home()

func _action(text: String, rectangle: Rect2, callback: Callable, disabled: bool = false) -> Button:
	var button: Button = _button(text, -1, rectangle, disabled)
	button.pressed.connect(callback)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return button

func _panel(rectangle: Rect2, color: Color = PANEL) -> void:
	var panel := ColorRect.new()
	panel.position = rectangle.position
	panel.size = rectangle.size
	panel.color = color
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(panel)

func _back(label: String, page: Page) -> Button:
	return _action(label, Rect2(22, 319, 136, 30), _go.bind(page))

func _save_notice(y: float = 287.0) -> void:
	if progress.last_error != OK:
		_caption("Speichern/Laden fehlgeschlagen · " + error_string(progress.last_error),
			Rect2(22, y, 596, 22), 11, LOSS)
	elif progress.using_backup:
		_caption("Letzte gültige Sicherung geladen.", Rect2(22, y, 596, 22), 11, GAIN)

func _home() -> void:
	_heading("Rewind Riot", "Grand   ·   Director’s Cut")
	var labels: Array[String] = ["Spielen", "Collection", "Erfolge", "Statistiken"]
	var pages: Array[Page] = [Page.CAST, Page.COLLECTION, Page.ACHIEVEMENTS, Page.STATISTICS]
	_panel(Rect2(282, 115, 336, 160))
	_caption("Kampagne", Rect2(298, 125, 270, 24), 19, INK)
	var count: int
	for tier: int in range(Difficulty.NAMES.size()):
		if progress.is_difficulty_unlocked(tier):
			count += 1
	_caption("%d / %d Stufen verfügbar" % [count, Difficulty.NAMES.size()], Rect2(298, 167, 274, 24), 13, MUTED)
	_caption("%d Figuren verfügbar" % Content.characters().filter(func(profile: Content.Character) -> bool:
		return progress.is_character_unlocked(profile.id)).size(), Rect2(298, 192, 274, 23), 13, MUTED)
	if progress.is_endless_unlocked():
		_caption("Endless Tape verfügbar", Rect2(298, 223, 274, 23), 13, GAIN)
	for index: int in range(labels.size()):
		_action(labels[index], Rect2(22, 111 + index * 43, 234, 37), _go.bind(pages[index]))
	_action("F1 · Variantenlabor", Rect2(22, 319, 234, 30), func() -> void: lab_requested.emit())
	_action("Ton", Rect2(268, 319, 174, 30), show_audio_settings)
	_action("Trotzdem beenden" if progress.last_error != OK else "Beenden",
		Rect2(454, 319, 164, 30), func() -> void: exit_requested.emit(progress.last_error != OK))
	_save_notice()
	buttons[0].grab_focus()

func _cast() -> void:
	_heading("Besetzung", "Figur öffnen · persönliches Regal · Kampagne wählen")
	var profiles: Array[Content.Character] = Content.characters()
	for slot: int in range(PAGE_SIZE):
		var index: int = cast_page * PAGE_SIZE + slot
		if index >= profiles.size():
			break
		var profile: Content.Character = profiles[index]
		var unlocked: bool = progress.is_character_unlocked(profile.id)
		var rect := Rect2(22 + (slot % 3) * 200, 113 + (slot / 3.0 - (slot % 3) / 3.0) * 92, 192, 83)
		var button: Button = _action("", rect, _choose_character.bind(profile.id, Page.CAST))
		_art(button, profile, unlocked, Rect2(9, 10, 58, 60))
		var title: String = profile.title if unlocked else "Mystery"
		_card_label(button, title, Rect2(76, 11, 109, 26), 15, profile.color if unlocked else INK)
		_card_label(button, _shelf_line(profile.id) if unlocked else "Gesperrt", Rect2(76, 42, 109, 29), 11, MUTED)
		_connect_focus(button, profile.id == selected_character)
	_page_buttons(cast_page, profiles.size(), _cast_turn)
	_back("Hauptmenü", Page.HOME)
	if surface.get_viewport().gui_get_focus_owner() == null:
		buttons[0].grab_focus()

func _cast_turn(delta: int) -> void:
	cast_page += delta
	_go(Page.CAST)

func _choose_character(id: StringName, source: Page) -> void:
	selected_character = id
	character_parent = source
	_go(Page.CHARACTER)

func _art(parent: Control, profile: Content.Character, unlocked: bool, rect: Rect2) -> void:
	var art := Portrait.new()
	art.position = rect.position
	art.size = rect.size
	art.tint = profile.color if unlocked else Color("#526672")
	art.kind = 3 if profile.id == Content.GUEST_ID else profile.archetype
	art.is_locked = not unlocked
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)

func _card_label(parent: Control, value: String, rect: Rect2, font_size: int, tint: Color) -> void:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", tint)
	label.text = value
	parent.add_child(label)

func _connect_focus(button: Button, preferred: bool) -> void:
	if preferred:
		button.grab_focus()

func _character() -> void:
	var profile: Content.Character = Content.find_character(selected_character)
	var unlocked: bool = progress.is_character_unlocked(selected_character)
	_heading(progress.character_name(selected_character), "Persönliches VHS-Regal" if unlocked else "Gesperrte VHS")
	_art(surface, profile, unlocked, Rect2(22, 115, 110, 108))
	if not unlocked:
		_caption(Collection.requirement(selected_character, progress), Rect2(153, 116, 445, 103), 16, INK)
		_back("Zurück", character_parent).grab_focus()
		return
	var details: Array[String] = _character_details(profile)
	for index: int in range(details.size()):
		_caption(details[index], Rect2(153, 113 + index * 27, 465, 26), 12, INK if index == 0 else MUTED)
	for tier: int in range(ROMAN.size()):
		var cleared: bool = progress.has_personal_clear(selected_character, tier)
		var pos := Vector2(22 + tier * 100, 234)
		_panel(Rect2(pos, Vector2(95, 31)), Color("#24453f") if cleared else PANEL)
		_caption(ROMAN[tier] + (" · Sieg" if cleared else " · Offen"), Rect2(pos + Vector2(7, 0), Vector2(82, 31)),
			11, GAIN if cleared else MUTED)
	var track: Dictionary = progress.character_stats(selected_character)
	var best: Vector2i = _best_for(selected_character)
	var personal: PackedStringArray = []
	for achievement: Content.Achievement in Content.achievements():
		if achievement.character_id == selected_character:
			personal.append("%s %d/%d" % [achievement.title, progress.achievement_progress(achievement.id), achievement.target])
	var line: String = "%d Runs · %d Siege · beste Welle %d · %d Kills im besten Run" % [
		int(track.get("runs", 0)), int(track.get("wins", 0)), best.x, best.y]
	_caption(line + ("\n" + "  /  ".join(personal) if not personal.is_empty() else ""),
		Rect2(22, 271, 596, 43), 11, MUTED)
	_back("Zurück", character_parent)
	_action("Kampagne wählen", Rect2(430, 319, 188, 30), _go.bind(Page.DIFFICULTY)).grab_focus()
	if character_parent == Page.COLLECTION:
		_favorite_action("cast", selected_character, Page.CHARACTER)

func _character_details(profile: Content.Character) -> Array[String]:
	if profile.id == Content.GUEST_ID:
		return ["Slingshot · Laufen lädt, Space / X wirft oder holt die Kugel zurück.",
			"Stärke · Reichweite und schneller Wechsel zwischen Wurf und Schwung.",
			"Schwäche · Würfe brauchen Anlauf und eine freie Bahn.", "Start · 11 LP · 149 Tempo"]
	match profile.archetype:
		Fighter.Kind.ECHO: return ["Time Fracture · Schüsse und zeitversetzte Kopien.",
			"Stärke · Fernkampf und zusätzliche Feuerwinkel.", "Schwäche · Der eigene Zeitbruch schlägt zurück.",
			"Start · 10 LP · 143 Tempo · zwei reguläre Kopien"]
		Fighter.Kind.KNOX: return ["Controlled Chaos · Anlauf sammelt Gegner in Lawinen.",
			"Stärke · Aufprall räumt Gruppen ab.", "Schwäche · Fronttreffer und träge Richtungswechsel.",
			"Start · 12 LP · 129 Tempo am Ende des Anlaufs"]
	return ["Breaking Point · Kugel schwingen oder Leine verankern und einziehen.",
		"Stärke · Flächenschaden bei starkem Zug.", "Schwäche · Überzug lässt die Kugel zurückschlagen.",
		"Start · 12 LP · 143 Tempo · Zugschwelle 48 %"]

func _shelf_line(id: StringName) -> String:
	for tier: int in range(ROMAN.size() - 1, -1, -1):
		if progress.has_personal_clear(id, tier):
			return "Bestes Tape " + ROMAN[tier]
	return "Regal offen"

func _difficulty() -> void:
	var identity: String = progress.character_name(selected_character) + "   ·   Grand   ·   Zehn Wellen"
	if progress.is_endless_unlocked():
		identity += "   ·   Endless startet mit Final-Cut-Druck"
	_heading("Kampagne wählen", identity)
	for tier: int in range(Difficulty.NAMES.size()):
		var open: bool = progress.is_difficulty_unlocked(tier)
		var rect := Rect2(22 + (tier % 3) * 200, 109 + (tier / 3.0 - (tier % 3) / 3.0) * 58, 191, 50)
		var label: String = "%s · %s\n%s" % [ROMAN[tier], Difficulty.NAMES[tier], "Frei" if open else "Gesperrt"]
		var button: Button = _action(label, rect, _select_tier.bind(tier as Difficulty.Tier))
		if tier == selected_tier:
			button.add_theme_stylebox_override(&"normal", active_offer_style)
			button.grab_focus()
	var rank: int = selected_tier
	var line: String = "Gegner   LP +%d %%   Tempo +%d %%   Zahl +%d %%   Schaden +%d %%" % [
		Difficulty.HEALTH_PERCENT[rank], Difficulty.SPEED_PERCENT[rank],
		Difficulty.COUNT_PERCENT[rank], Difficulty.DAMAGE_PERCENT[rank]]
	var rules: Array[String] = ["", "", "Veteranen-Eliten.", "Veteranen und stärkere Filmgefahren.",
		"Veteranen, stärkere Filmgefahren und gemischte Gegnergruppen.",
		"Pflichtziel · Final Cut in W10 besiegen und die Welle überleben."]
	var gate: String = ""
	if rank > 0:
		gate = "Sieger auf %s: %d / %d" % [
			ROMAN[rank - 1], progress.winners(rank - 1).size(), Difficulty.REQUIRED_WINNERS[rank]]
	_caption(line + "\n" + rules[rank] + ("  ·  " if not rules[rank].is_empty() and not gate.is_empty() else "") + gate,
		Rect2(22, 226, 596, 56), 12, INK)
	_seed_input()
	_back("Zurück", Page.CHARACTER)
	_action("Seed leeren", Rect2(164, 319, 102, 30), func() -> void: seed_field.clear(); seed_field.grab_focus())
	if progress.is_endless_unlocked():
		_action("Endless Tape", Rect2(271, 319, 156, 30), _request_run.bind(true))
	_action("Run starten", Rect2(432, 319, 186, 30), _request_run.bind(false), not progress.is_difficulty_unlocked(rank))

func _select_tier(tier: Difficulty.Tier) -> void:
	remember_seed()
	selected_tier = tier
	_go(Page.DIFFICULTY)

func _seed_input() -> void:
	seed_field = LineEdit.new()
	seed_field.position = Vector2(22, 286)
	seed_field.size = Vector2(190, 27)
	seed_field.placeholder_text = "Seed (leer = zufällig)"
	seed_field.text = seed_text
	seed_field.max_length = 9
	seed_field.add_theme_font_size_override(&"font_size", 12)
	seed_field.text_submitted.connect(func(_value: String) -> void:
		if progress.is_difficulty_unlocked(selected_tier):
			_request_run(false))
	surface.add_child(seed_field)
	seed_error = _caption("Seed muss aus Ziffern bestehen.", Rect2(219, 286, 395, 27), 12, LOSS)
	seed_error.hide()
	seed_field.text_changed.connect(func(_value: String) -> void: seed_error.hide())

func _request_run(tape: bool) -> void:
	var seed_value: int = get_run_seed()
	if seed_value >= 0:
		run_requested.emit(selected_character, seed_value, selected_tier, tape)

func _collection() -> void:
	_heading("Collection", "Karten öffnen · Entdeckungen ansehen · Favoriten merken")
	var names: Array[String] = ["Cast", "Movies", "Items", "Enemies"]
	for index: int in range(names.size()):
		var category: Button = _action(names[index], Rect2(22 + index * 150, 110, 146, 28), _set_category.bind(index))
		if index == category_index:
			category.add_theme_stylebox_override(&"normal", active_offer_style)
	for index: int in range(Collection.FILTERS.size()):
		var filter: Button = _action(Collection.FILTERS[index], Rect2(22 + index * 110, 143, 105, 26), _set_filter.bind(index))
		if index == filter_index:
			filter.add_theme_stylebox_override(&"normal", active_offer_style)
	var category: String = Collection.CATEGORIES[category_index]
	var entries: Array[Collection.Entry] = Collection.entries(category, progress, filter_index)
	collection_page = mini(collection_page, maxi(0, ceili(entries.size() / float(PAGE_SIZE)) - 1))
	var first: Button
	for slot: int in range(PAGE_SIZE):
		var index: int = collection_page * PAGE_SIZE + slot
		if index >= entries.size():
			break
		var entry: Collection.Entry = entries[index]
		var pos := Vector2(22 + (slot % 3) * 200, 176 + (slot / 3.0 - (slot % 3) / 3.0) * 66)
		var label: String = ("%s\n%s" % [entry.title, entry.status()]) + ("  ★" if entry.is_favorite else "")
		var button: Button = _action(label, Rect2(pos, Vector2(192, 60)), _open_entry.bind(entry))
		if first == null:
			first = button
	if first == null:
		_caption("In dieser Ansicht liegen noch keine Karten.", Rect2(22, 201, 595, 37), 14, MUTED)
		buttons[category_index].grab_focus()
	else:
		first.grab_focus()
	_page_buttons(collection_page, entries.size(), _collection_turn)
	_back("Hauptmenü", Page.HOME)
	_save_notice(292)

func _set_category(index: int) -> void:
	category_index = index
	collection_page = 0
	_go(Page.COLLECTION)

func _set_filter(index: int) -> void:
	filter_index = index
	collection_page = 0
	_go(Page.COLLECTION)

func _collection_turn(delta: int) -> void:
	collection_page += delta
	_go(Page.COLLECTION)

func _open_entry(entry: Collection.Entry) -> void:
	if category_index == 0:
		_choose_character(entry.id, Page.COLLECTION)
		return
	selected_entry = entry
	_go(Page.ENTRY)

func _entry() -> void:
	var category: String = Collection.CATEGORIES[category_index]
	_heading(selected_entry.title, selected_entry.status())
	_panel(Rect2(22, 113, 596, 162))
	_caption(selected_entry.description, Rect2(38, 129, 560, 126), 15, INK)
	_back("Collection", Page.COLLECTION).grab_focus()
	if selected_entry.is_seen:
		_favorite_action(category, selected_entry.id, Page.ENTRY)
	_save_notice()

func _favorite_action(category: String, id: StringName, page: Page) -> void:
	var label: String = "Favorit entfernen" if progress.is_favorite(category, id) else "Als Favorit merken"
	_action(label, Rect2(166, 319, 162, 30), func() -> void:
		progress.toggle_favorite(category, id)
		_go(page))

func _page_buttons(current: int, count: int, turn: Callable) -> void:
	var pages: int = ceili(count / float(PAGE_SIZE))
	if pages <= 1:
		return
	_action("‹", Rect2(453, 319, 40, 30), turn.bind(-1), current == 0)
	_caption("%d / %d" % [current + 1, pages], Rect2(501, 319, 70, 30), 12, MUTED)
	_action("›", Rect2(576, 319, 42, 30), turn.bind(1), current == pages - 1)

func _achievements() -> void:
	var achievements: Array[Content.Achievement] = Content.achievements()
	var earned: int = achievements.filter(func(achievement: Content.Achievement) -> bool:
		return progress.has_achievement(achievement.id)).size()
	_heading("Erfolge", "%d / %d erreicht" % [earned, achievements.size()])
	for slot: int in range(PAGE_SIZE):
		var index: int = achievement_page * PAGE_SIZE + slot
		if index >= achievements.size():
			break
		var achievement: Content.Achievement = achievements[index]
		var x: float = 22 + (slot % 2) * 300
		var y: float = 111 + (slot / 2.0 - (slot % 2) * 0.5) * 65
		var value: int = progress.achievement_progress(achievement.id)
		var tone: Color = GAIN if progress.has_achievement(achievement.id) else ACCENT
		_panel(Rect2(x, y, 292, 60))
		_caption("%s   %d/%d" % [achievement.title, value, achievement.target], Rect2(x + 8, y + 3, 276, 19), 13, tone)
		_caption(achievement.condition, Rect2(x + 8, y + 23, 276, 22), 10, INK)
		if achievement.reward_id != &"":
			_caption(_reward_label(achievement), Rect2(x + 8, y + 45, 276, 13), 9, MUTED)
	_page_buttons(achievement_page, achievements.size(), _achievement_turn)
	_back("Hauptmenü", Page.HOME)
	for button: Button in buttons:
		if not button.disabled:
			button.grab_focus()
			break

func _achievement_turn(delta: int) -> void:
	achievement_page += delta
	_go(Page.ACHIEVEMENTS)

func _reward_label(achievement: Content.Achievement) -> String:
	var reward: StringName = achievement.reward_id
	if reward == Content.GUEST_ID:
		return "Besetzung · " + progress.character_name(reward)
	var label: String = "Neuer Shopartikel" if reward in [&"footwork", &"pickup_kit"] else "Neue Filmreihe"
	if progress.has_achievement(achievement.id):
		for card: Catalog.Card in Catalog.shop([reward]) + Catalog.films([reward]):
			if card.id == reward:
				return "Freigeschaltet · " + card.title
	return "Belohnung · " + label

func _statistics() -> void:
	_heading("Statistiken", "Kampagnen und Endless Tape")
	var snapshot: Dictionary = progress.snapshot()
	var stats: Dictionary = snapshot["stats"]
	var titles: Array[String] = ["Runs", "Siege", "Niederlagen", "Abbrüche", "Kills", "Endless-Starts"]
	var keys: Array[String] = ["runs", "wins", "losses", "abandoned", "kills", "tapes"]
	for index: int in range(titles.size()):
		var x: float = 22 + (index % 3) * 200
		var y: float = 113 + (index / 3.0 - (index % 3) / 3.0) * 69
		_panel(Rect2(x, y, 192, 60))
		_caption(titles[index], Rect2(x + 10, y + 4, 172, 20), 11, MUTED)
		_caption(str(int(stats.get(keys[index], 0))), Rect2(x + 10, y + 25, 172, 30), 20, INK)
	var best: int
	for records: Dictionary in snapshot["records"].values():
		var tape: Dictionary = records.get("endless", {})
		best = maxi(best, int(tape.get("reachedWave", 0)))
	_caption("Endless · höchste erreichte Welle " + (str(best) if best > 0 else "–"),
		Rect2(22, 259, 596, 29), 13, MUTED)
	_back("Hauptmenü", Page.HOME).grab_focus()
	_save_notice()

func _best_for(id: StringName) -> Vector2i:
	var result := Vector2i.ZERO
	var records: Dictionary = progress.snapshot()["records"].get(String(id), {})
	for best: Dictionary in records.values():
		result.x = maxi(result.x, int(best.get("wave", 0)))
		result.y = maxi(result.y, int(best.get("kills", 0)))
	return result

func _show_result() -> void:
	_reset()
	front_page = Page.RESULT
	is_front_visible = true
	var state: Director = director_state
	var run: Run = state.run
	var won: bool = run.phase == Run.Phase.WON
	var abandoned: bool = run.phase == Run.Phase.ABORTED
	_heading("Im Kasten!" if won else ("Run abgebrochen" if abandoned else "Dreh abgebrochen"),
		"%s   ·   %s   ·   Welle %s   ·   Seed %d" % [state.character.title,
			Difficulty.NAMES[run.difficulty], run.wave_label(), run.seed_value])
	if run.difficulty == Difficulty.Tier.FINAL_CUT and not run.is_endless and not won and not abandoned:
		_caption("Das Finale blieb unbezwungen." if state.health > 0 else "Alle LP verloren.",
			Rect2(22, 110, 596, 27), 14, LOSS)
	_caption("%d Kills · %d EP · Level %d · %d Credits" % [state.kills, state.experience, run.level, run.credits],
		Rect2(22, 141, 596, 24), 15, INK)
	var unlocked: PackedStringArray = []
	for achievement: Content.Achievement in Content.achievements():
		if String(achievement.id) in progress.newly_earned:
			unlocked.append(achievement.title)
	if not unlocked.is_empty():
		_caption("Neu erreicht   " + "  /  ".join(unlocked), Rect2(22, 170, 596, 43), 12, GAIN)
	if "first_blood" in progress.newly_earned and progress.is_character_unlocked(Content.GUEST_ID):
		var guest: Content.Character = Content.find_character(Content.GUEST_ID)
		_art(surface, guest, true, Rect2(22, 218, 74, 59))
		_caption("Neue VHS · " + progress.character_name(guest.id), Rect2(108, 222, 492, 30), 15, GAIN)
	else:
		_caption("Filmreihen   " + "  /  ".join(_film_titles(run)), Rect2(22, 220, 596, 48), 12, MUTED)
	_save_notice()
	var actions := HBoxContainer.new()
	actions.position = Vector2(22, 318)
	actions.size = Vector2(596, 30)
	actions.add_theme_constant_override(&"separation", 5)
	surface.add_child(actions)
	_button("Replay · gleicher Seed", 0, Rect2())
	_button("Neuer Run · neuer Seed", FRESH_RUN_ACTION, Rect2())
	_button("Hauptmenü", 1, Rect2())
	_button("Werte", 5, Rect2())
	if run.can_continue_endless():
		_button("Endless Tape", 6, Rect2())
	for button: Button in buttons:
		button.add_theme_font_size_override(&"font_size", 12)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.reparent(actions, false)
	buttons[0].grab_focus()
