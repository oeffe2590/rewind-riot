extends CanvasLayer

const Director = preload("res://src/director-state.gd")
const Run = Director.Run
const Fighter = Director.Fighter
const Profile = Director.Profile
const INK := Color("#e6f0f3")
const MUTED := Color("#a5bac7")
const ACCENT := Color("#66e5d6")

signal selected(index: int)

var surface := Control.new()
var seed_field: LineEdit
var seed_error: Label
var seed_text: String
var selected_profile: Profile.Kind = Profile.Kind.WIDE
var buttons: Array[Button] = []

func _ready() -> void:
	add_child(surface)
	surface.size = Vector2(640, 360)

func get_run_seed() -> int:
	seed_text = seed_field.text.strip_edges()
	if seed_text.is_empty():
		return randi_range(1, 999999999)
	if not seed_text.is_valid_int() or seed_text.begins_with("+") or seed_text.begins_with("-"):
		seed_error.show()
		seed_field.grab_focus()
		return -1
	return seed_text.to_int()

func _reset() -> void:
	for child: Node in surface.get_children():
		surface.remove_child(child)
		child.queue_free()
	buttons.clear()
	show()
	var background := ColorRect.new()
	background.color = Color("#101d28")
	background.size = surface.size
	surface.add_child(background)
	var line := ColorRect.new()
	line.color = ACCENT
	line.position = Vector2(22, 23)
	line.size = Vector2(25, 3)
	surface.add_child(line)
	_caption("REWIND RIOT  /  DIRECTOR’S CUT", Rect2(56, 14, 540, 24), 12, ACCENT)

func show_pause(state: Director) -> void:
	_reset()
	_heading("Pause", "%s   ·   %s   ·   Welle %d / %d" % [Fighter.NAMES[state.fighter], Profile.summary(state.profile), state.wave, Run.WAVE_COUNT])
	var film: Run.Catalog.Card = state.run.film
	_caption("Gefahr   " + film.title + " · " + film.description, Rect2(22, 111, 596, 22), 12, INK)
	for index: int in range(state.run.stunts.size()):
		var stunt: Run.Catalog.Card = state.run.stunts[index]
		var position := Vector2(22 + (index % 2) * 302, 136 + (index / 2.0 - (index % 2) * 0.5) * 30)
		_caption(stunt.title + " · " + stunt.stunt, Rect2(position, Vector2(286, 28)), 10, MUTED)
	_show_items(state.run, 286)
	_button("Weiterspielen", 0, Rect2(22, 308, 176, 39))
	_button("Werte und Ausrüstung", 5, Rect2(208, 308, 171, 39))
	_button("Run beenden · Besetzung", 1, Rect2(383, 308, 235, 39))
	buttons[0].grab_focus()

func show_phase(state: Director) -> void:
	_reset()
	var run: Run = state.run
	match run.phase:
		Run.Phase.START:
			_heading("Arena und Besetzung", "Karte einstellen und Figur wählen · Zehn Wellen à 30 Sekunden")
			_button("Echo · Time Fracture\nKopien überladen", 0, Rect2(22, 197, 190, 64))
			_button("Knox · Controlled Chaos\nLawinen schieben", 1, Rect2(225, 197, 190, 64))
			_button("Roxy · Breaking Point\nLeine unter Zug halten", 2, Rect2(428, 197, 190, 64))
			var group := ButtonGroup.new()
			for index: int in range(Profile.SIZES.size()):
				var kind: Profile.Kind = index as Profile.Kind
				var caption: String = "%s\n%s · Limit %d" % [
					Profile.summary(kind), Profile.PRESSURE[kind], Profile.SPAWN_LIMITS[kind]]
				var choice: Button = _button(caption, -1, Rect2(22 + index * 203, 111, 190, 70))
				choice.toggle_mode = true
				choice.button_group = group
				choice.set_pressed_no_signal(kind == selected_profile)
				_mark_profile(choice, caption, choice.button_pressed)
				choice.toggled.connect(func(active: bool) -> void:
					_mark_profile(choice, caption, active)
					if active:
						selected_profile = kind)
			seed_field = LineEdit.new()
			seed_field.position = Vector2(22, 282)
			seed_field.size = Vector2(219, 36)
			seed_field.placeholder_text = "Seed (leer = zufällig)"
			seed_field.text = seed_text
			seed_field.max_length = 9
			surface.add_child(seed_field)
			seed_error = _caption("Seed muss aus Ziffern bestehen.", Rect2(22, 321, 300, 24), 12, Color("#f07079"))
			seed_error.hide()
			seed_field.text_changed.connect(func(_value: String) -> void: seed_error.hide())
			var random_seed: Button = _button("Seed leeren", -1, Rect2(252, 282, 163, 36))
			random_seed.pressed.connect(func() -> void:
				seed_field.clear()
				buttons[state.fighter].grab_focus())
			_button("F1 · Variantenlabor", 3, Rect2(429, 282, 189, 36))
			buttons[state.fighter].grab_focus()
			return
		Run.Phase.FILM:
			_heading("Film wählen", "Welle %d / %d   ·   Gefahr nur in dieser Szene   ·   Stunt bis zum Ende" %
				[run.wave + 1, Run.WAVE_COUNT])
			for index: int in range(run.offers.size()):
				var card: Run.Catalog.Card = run.offers[index]
				var y: float = 112 + index * 75
				_button(card.title, index, Rect2(22, y, 195, 59))
				_caption("Gefahr   " + card.description + "\nStunt      " + card.stunt, Rect2(229, y, 385, 62), 12, INK)
		Run.Phase.LEVEL:
			_heading("CUT!  /  Level Up", "Level %d   ·   %d EP   ·   Schauplatz für die nächste Welle wählen" % [run.level + 1, state.experience])
			for index: int in range(run.offers.size()):
				var card: Run.Catalog.Card = run.offers[index]
				var location: Run.LevelSet.Set = run.set_offers[index]
				var y: float = 112 + index * 75
				_button(location.title + "\n" + card.title, index, Rect2(22, y, 195, 59))
				_caption(location.description + "\nUpgrade   " + card.description, Rect2(229, y, 389, 62), 12, location.color)
			_caption("Gewählte Schauplätze spielen nacheinander. Upgrades bleiben bis zum Ende.",
				Rect2(22, 336, 596, 18), 11, MUTED)
		Run.Phase.SHOP:
			_heading("CUT!  /  Videothek", "%d Credits   ·   %d/%d LP   ·   Käufe gelten bis zum Ende" % [run.credits, state.health, state.max_health])
			_offer_rows(run, state, true)
			_show_items(run, 274)
			_button("Neu würfeln · %d Cr" % run.reroll_price(), 3, Rect2(22, 299, 180, 39),
				not run.can_reroll(state.health < state.max_health))
			_button("Werte und Ausrüstung", 5, Rect2(216, 299, 195, 39))
			_button("Weiter zur Filmwahl", 4, Rect2(425, 299, 193, 39))
		Run.Phase.WON, Run.Phase.LOST:
			_heading("Im Kasten!" if run.phase == Run.Phase.WON else "Dreh abgebrochen",
				"%s   ·   %s   ·   Welle %d / %d   ·   Seed %d" % [Fighter.NAMES[state.fighter], Profile.summary(state.profile), run.wave, Run.WAVE_COUNT, run.seed_value])
			_caption("%d Kills   ·   %d EP   ·   Level %d   ·   %d Credits" %
				[state.kills, state.experience, run.level, run.credits], Rect2(22, 125, 596, 29), 17, INK)
			var titles: PackedStringArray = []
			for card: Run.Catalog.Card in run.stunts:
				titles.append(card.title)
			_caption("Stunts   " + "  /  ".join(titles), Rect2(22, 173, 596, 64), 13, MUTED)
			_show_items(run, 241)
			_button("Neustart · gleicher Seed", 0, Rect2(22, 272, 225, 44))
			_button("Werte und Ausrüstung", 5, Rect2(253, 272, 166, 44))
			_button("Besetzung wählen", 1, Rect2(425, 272, 193, 44))
	for button: Button in buttons:
		if not button.disabled:
			button.grab_focus()
			break

func show_stats(state: Director) -> void:
	_reset()
	var run: Run = state.run
	var pace: float = state.settings.player_speed
	if state.fighter == Fighter.Kind.KNOX:
		pace *= Director.Knox.SPEED_FACTOR
	_heading("Werte und Ausrüstung", "%s  ·  Welle %d / %d  ·  Seed %d" %
		[Fighter.NAMES[state.fighter], state.wave, Run.WAVE_COUNT, run.seed_value])
	_caption("%d/%d LP   ·   Tempo %.0f   ·   Ausweichen %d%%  ·  CUT-Heilung %d LP" %
		[state.health, state.max_health, pace, state.dodge_percent(), state.cut_recovery()],
		Rect2(22, 110, 596, 22), 13, ACCENT)
	var offense: String
	match state.fighter:
		Fighter.Kind.ECHO:
			var power: float = state._weapon_damage_units(Director.Faction.PLAYER, -1) / float(Director.DAMAGE_UNITS_PER_HP)
			offense = "Schuss %s LP   ·   %.0f Schuss/s   ·   %d Kopien" % [
				("%.2f" % power).replace(".", ","), state.settings.shots_per_second, state.settings.copy_count]
		Fighter.Kind.KNOX:
			offense = "Wuchtschaden +%d LP   ·   Explosionsradius +%d   ·   Abpraller +%d" % [
				run.knox_impact_bonus(), run.rank(&"impact") * 9, run.rank(&"metal")]
		Fighter.Kind.ROXY:
			offense = "Kugelschaden +%d LP   ·   Kettenreichweite %.0f" % [run.rank(&"damage"), state.roxy.anchor_limit]
	_caption(offense + "   ·   %d Treffer ausgewichen" % state.dodge_count, Rect2(22, 138, 596, 20), 11, INK)
	var equipment: Dictionary[String, PackedInt32Array] = {}
	for card: Run.Catalog.Card in run.equipment:
		var copies: PackedInt32Array = equipment.get(card.title, PackedInt32Array([0, 0, 0, 0, 0]))
		copies[card.tier] += 1
		equipment[card.title] = copies
	if equipment.is_empty():
		_caption("Keine Ausrüstung gekauft.", Rect2(22, 181, 596, 23), 11, MUTED)
	var index: int
	for title: String in equipment:
		var copies: PackedInt32Array = equipment[title]
		var variants: PackedStringArray = []
		for tier: int in range(1, copies.size()):
			if copies[tier] > 0:
				var rank_name: String = ["I", "II", "III", "IV"][tier - 1]
				variants.append(rank_name if copies[tier] == 1 else "%s×%d" % [rank_name, copies[tier]])
		var item: String = title + "  " + " · ".join(variants)
		if copies[0] > 1:
			item += " ×%d" % copies[0]
		var position := Vector2(22 + (index % 2) * 302, 171 + floori(index / 2.0) * 19)
		_caption(item, Rect2(position, Vector2(286, 19)), 11, INK)
		index += 1
	_button("Zurück", 6, Rect2(22, 309, 176, 38))
	buttons[0].grab_focus()

func _show_items(run: Run, y: float) -> void:
	var specials: PackedStringArray = run.active_specials()
	if not specials.is_empty():
		_caption("Ausrüstung   " + "  /  ".join(specials), Rect2(22, y, 596, 19), 11, ACCENT)

func _offer_rows(run: Run, state: Director, shop: bool) -> void:
	for index: int in range(run.offers.size()):
		var card: Run.Catalog.Card = run.offers[index]
		var y: float = 115 + index * 55
		var text: String = card.display_name()
		var sold: bool = shop and run.purchased.has(card.id)
		if shop:
			text += " · %s" % ("gekauft" if sold else "%d Cr" % run.item_price(card))
		var disabled: bool = shop and not run.can_buy(card, state.health < state.max_health)
		_button(text, index, Rect2(22, y, 218, 45), disabled)
		_caption(card.description, Rect2(254, y, 364, 44), 13, INK)

func _mark_profile(button: Button, caption: String, active: bool) -> void:
	button.text = "✓ " + caption if active else caption
	for property: StringName in [&"font_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(property, ACCENT if active else INK)

func _heading(title: String, detail: String) -> void:
	_caption(title, Rect2(22, 40, 596, 40), 28, INK)
	_caption(detail, Rect2(22, 82, 596, 24), 13, MUTED)

func _caption(value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	surface.add_child(label)
	return label

func _button(value: String, index: int, rect: Rect2, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.disabled = disabled
	button.add_theme_font_size_override(&"font_size", 13)
	if index >= 0:
		button.pressed.connect(func() -> void: selected.emit(index))
	surface.add_child(button)
	buttons.append(button)
	return button
