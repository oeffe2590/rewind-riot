extends CanvasLayer

const Audio = preload("res://src/game-audio.gd")
const Director = preload("res://src/director-state.gd")
const Comparison = preload("res://src/director-comparison.gd")
const Run = Director.Run
const Fighter = Director.Fighter
const Profile = Director.Profile
const INK := Color("#e6f0f3")
const MUTED := Color("#a5bac7")
const ACCENT := Color("#66e5d6")

const PANEL := Color("#172a37")
const GAIN := Color("#8de9a6")
const LOSS := Color("#ff9a9e")
const OFFER_SIZE := Vector2(176, 47)
const MAX_RUN_SEED: int = 999999999

signal selected(index: int)
signal audio_closed

@onready var game_audio: Audio = get_node("/root/GameAudio")
var surface := Control.new()
var is_audio_open: bool
var seed_field: LineEdit
var seed_error: Label
var seed_text: String
var buttons: Array[Button] = []
var focused_offer: int
var confirm_button: Button
var stats_button: Button
var detail_scroll: ScrollContainer
var offer_buttons: Array[Button] = []
var offer_style := _offer_style(false)
var active_offer_style := _offer_style(true)
var offer_focus_style := _offer_focus_style()
var footer_buttons: Array[Button] = []
var detail_title: Label
var synergy_hint: Label
var detail_content: VBoxContainer

func _ready() -> void:
	add_child(surface)
	game_audio.settings_saved.connect(_show_audio_save_status)
	surface.size = Vector2(640, 360)

func get_run_seed() -> int:
	seed_text = seed_field.text.strip_edges()
	if seed_text.is_empty():
		return randi_range(1, MAX_RUN_SEED)
	if not seed_text.is_valid_int() or seed_text.begins_with("+") or seed_text.begins_with("-"):
		seed_error.show()
		seed_field.grab_focus()
		return -1
	return seed_text.to_int()

func _reset() -> void:
	is_audio_open = false
	for child: Node in surface.get_children():
		surface.remove_child(child)
		child.queue_free()
	buttons.clear()
	offer_buttons.clear()
	footer_buttons.clear()
	confirm_button = null
	stats_button = null
	detail_scroll = null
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
	_heading("Pause", "%s   ·   %s   ·   Welle %s" % [state.character.title, Profile.summary(state.profile), state.run.wave_label()])
	var film: Run.Catalog.Card = state.run.film
	_caption("Gefahr   " + film.display_name() + " · " + film.description, Rect2(22, 111, 596, 34), 12, INK)
	for index: int in range(state.run.stunts.size()):
		var stunt: Run.Catalog.Card = state.run.stunts[index]
		var position := Vector2(22 + (index % 2) * 302, 151 + (index / 2.0 - (index % 2) * 0.5) * 51)
		_caption(stunt.display_name() + "\n" + stunt.stunt, Rect2(position, Vector2(286, 46)), 11, MUTED)
	_show_items(state.run, 286)
	_button("Weiterspielen", 0, Rect2(22, 308, 176, 39))
	_button("Werte und Ausrüstung", 5, Rect2(208, 308, 171, 39))
	_button("Run beenden · Besetzung", 1, Rect2(383, 308, 235, 39))
	_button("Ton", -1, Rect2(502, 58, 116, 28)).pressed.connect(show_audio_settings)
	buttons[0].grab_focus()

func show_audio_settings() -> void:
	_reset()
	is_audio_open = true
	_heading("Ton", "")
	var music: HSlider = _audio_row(Audio.MUSIC_BUS, "Musik", 122)
	_audio_row(Audio.EFFECTS_BUS, "Effekte", 184)
	var status: Label = _caption("", Rect2(22, 247, 596, 34), 12, LOSS)
	status.name = &"AudioSaveStatus"
	_show_audio_save_status(game_audio.settings_error)
	_button("Zurück", -1, Rect2(22, 319, 136, 30)).pressed.connect(audio_closed.emit)
	music.grab_focus()

func _audio_row(bus: StringName, caption: String, y: float) -> HSlider:
	_caption(caption, Rect2(22, y, 108, 36), 15, INK)
	var value: Label = _caption("%d %%" % game_audio.volume_percent(bus), Rect2(394, y, 74, 36), 13, INK)
	var slider := HSlider.new()
	slider.name = String(bus) + "Volume"
	slider.accessibility_name = caption
	slider.position = Vector2(145, y + 9)
	slider.size = Vector2(236, 20)
	slider.max_value = 100
	slider.step = 1
	slider.value = game_audio.volume_percent(bus)
	slider.value_changed.connect(game_audio.set_volume_percent.bind(bus))
	slider.value_changed.connect(func(percent: float) -> void: value.text = "%d %%" % roundi(percent))
	if bus == Audio.EFFECTS_BUS:
		slider.drag_ended.connect(func(changed: bool) -> void:
			if changed:
				game_audio.play_effect(Audio.Effect.UI))
	surface.add_child(slider)
	var mute := CheckButton.new()
	mute.name = String(bus) + "Mute"
	mute.accessibility_name = caption + " stumm"
	mute.position = Vector2(480, y)
	mute.size = Vector2(138, 36)
	mute.text = "Stumm"
	mute.button_pressed = game_audio.is_muted(bus)
	mute.toggled.connect(game_audio.set_muted.bind(bus))
	mute.pressed.connect(func() -> void: game_audio.play_effect(Audio.Effect.UI))
	surface.add_child(mute)
	return slider

func _show_audio_save_status(error: Error) -> void:
	if not is_audio_open:
		return
	var status: Label = surface.get_node("AudioSaveStatus")
	status.text = "" if error == OK else "Toneinstellungen konnten nicht gespeichert werden · " + error_string(error)

func show_phase(state: Director, offer_index: int = 0, return_from_stats: bool = false) -> void:
	_reset()
	var run: Run = state.run
	match run.phase:
		Run.Phase.FILM:
			_heading("Film wählen", "Welle %s   ·   Filmreihen %d / %d   ·   Gefahr gilt eine Welle" %
				[run.wave_label(run.wave + 1), run.stunts.size(), Run.FILM_SLOTS])
			for index: int in range(run.offers.size()):
				var card: Run.Catalog.Card = run.offers[index]
				var y: float = 112 + index * 75
				var action: String = "Encore" if card.is_encore else "Neue Reihe" if card.tier == 1 else "Stunt aufwerten"
				var title: String = card.title if card.is_encore else card.display_name()
				_button(title + "\n" + action, index, Rect2(22, y, 195, 59))
				var reward: String = "Stunt   " + card.stunt if not card.is_encore else card.stunt
				_caption("Gefahr   " + card.description + "\n" + reward, Rect2(229, y, 385, 62), 12, INK)
			var active: PackedStringArray = _film_titles(run)
			if not active.is_empty():
				_caption("Aktiv   " + "  /  ".join(active), Rect2(22, 324, 596, 26), 11, MUTED)
		Run.Phase.LEVEL, Run.Phase.SHOP:
			_show_decision(state, offer_index, return_from_stats)
			return
	for button: Button in buttons:
		if not button.disabled:
			button.grab_focus()
			break

func _film_titles(run: Run) -> PackedStringArray:
	var titles: PackedStringArray = []
	for card: Run.Catalog.Card in run.stunts:
		titles.append(card.display_name())
	return titles

func show_stats(state: Director) -> void:
	_reset()
	var run: Run = state.run
	_heading("Werte und Ausrüstung", "%s  ·  Welle %s  ·  Seed %d" %
		[state.character.title, run.wave_label(), run.seed_value])
	_make_scroll(Rect2(22, 111, 596, 184))
	var values: Dictionary[StringName, float] = state.current_loadout().values(state.fighter, state.is_slingshot())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 18)
	detail_content.add_child(columns)
	var common := VBoxContainer.new()
	var weapon := VBoxContainer.new()
	for column: VBoxContainer in [common, weapon]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(column)
	_block("Figur", ACCENT, common, 14)
	_block(state.character.title + " · " + ("Schleuder" if state.is_slingshot() else ["Zeitkopien", "Lawine", "Kugel und Kette"][state.fighter]), ACCENT, weapon, 14)
	for key: StringName in values:
		if key == &"max_health":
			continue
		var column: VBoxContainer = common if key in [&"health", &"speed", &"dodge", &"heal", &"magnet", &"guard", &"cash"] else weapon
		_stat_row(column, Comparison.label(key), Comparison.value(key, values))
	_block("%d Treffer ausgewichen" % state.dodge_count, MUTED, common)
	_block("Laufen lädt die Schleuder. Space / X wirft oder holt die Kugel zurück." if state.is_slingshot() else [
		"Kopienplätze übernehmen jeweils 62 % des vorherigen Schadens. Überladen bringt zeitweise eine weitere Kopie.",
		"Wucht und Radius hängen auch von Schwung und Größe der Lawine ab. Zusatzschutz gilt gegen Fronttreffer und Lawinenexplosionen.",
		"Kugelschaden hängt auch vom Schwung ab. Zieh die Kette ein, um gefangene Standardgegner abzuräumen."
	][state.fighter], MUTED, weapon)
	_block("Ausrüstung", ACCENT, detail_content, 14)
	var equipment: Dictionary[String, PackedInt32Array] = {}
	for card: Run.Catalog.Card in run.equipment:
		var copies: PackedInt32Array = equipment.get(card.title, PackedInt32Array([0, 0, 0, 0, 0]))
		copies[card.tier] += 1
		equipment[card.title] = copies
	if equipment.is_empty():
		_block("Keine Ausrüstung gekauft.", MUTED, detail_content)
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
		_block(item.strip_edges(), INK, detail_content)
	var synergies: PackedStringArray = Comparison.synergies(&"", state.run.upgrades, run)
	if not synergies.is_empty():
		_block("Aktive Synergien", ACCENT, detail_content, 14)
		for line: String in synergies:
			_block(line, INK, detail_content)
	var back: Button = _button("Zurück", 6, Rect2(22, 309, 176, 38))
	back.focus_neighbor_top = back.get_path_to(detail_scroll)
	detail_scroll.focus_neighbor_bottom = detail_scroll.get_path_to(back)
	back.grab_focus()

func _show_items(run: Run, y: float) -> void:
	var specials: PackedStringArray = run.active_specials()
	if not specials.is_empty():
		_caption("Ausrüstung   " + "  /  ".join(specials), Rect2(22, y, 596, 19), 11, ACCENT)

func _show_decision(state: Director, offer_index: int, return_from_stats: bool) -> void:
	var run: Run = state.run
	var shop: bool = run.phase == Run.Phase.SHOP
	var identity: String = "%s  ·  Welle %s  ·  Seed %d" % [state.character.title, run.wave_label(), run.seed_value]
	var status: String = "%d Cr" % run.credits if shop else "Level %d · %d EP" % [run.level + 1, state.experience]
	_heading("CUT!  /  Videothek" if shop else "CUT!  /  Level-Up", identity)
	var balance: Label = _caption(status, Rect2(450, 49, 168, 28), 18, ACCENT)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_caption("ANGEBOTE" if shop else "LEVEL-WAHL", Rect2(22, 109, 176, 20), 11, MUTED)
	for index: int in range(run.offers.size()):
		var card: Run.Catalog.Card = run.offers[index]
		var status_line: String
		if shop:
			status_line = "Gekauft" if run.purchased.has(card.id) else "%d Cr" % run.item_price(card)
		else:
			status_line = run.set_offers[index].title
		var offer: Button = _button(card.display_name() + "\n" + status_line, -1,
			Rect2(Vector2(22, 132 + index * 55), OFFER_SIZE))
		offer.tooltip_text = card.display_name() + " · " + status_line
		offer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		offer.add_theme_stylebox_override(&"focus", offer_focus_style)
		offer.focus_entered.connect(_focus_offer.bind(state, index))
		offer.pressed.connect(_focus_offer.bind(state, index))
		offer_buttons.append(offer)
	var panel := ColorRect.new()
	panel.position = Vector2(210, 110)
	panel.size = Vector2(408, 193)
	panel.color = PANEL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(panel)
	detail_title = _caption("", Rect2(221, 110, 290, 25), 14, ACCENT)
	synergy_hint = _caption("", Rect2(505, 110, 102, 25), 11, GAIN)
	synergy_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_make_scroll(Rect2(221, 136, 386, 162))
	detail_content.add_theme_constant_override(&"separation", 2)
	if shop:
		footer_buttons.append(_button("Neu würfeln · %d Cr" % run.reroll_price(), 3, Rect2(22, 307, 151, 40),
			not run.can_reroll(state.health < state.max_health)))
	stats_button = _button("Werte und Ausrüstung", 5, Rect2(183 if shop else 22, 307, 157, 40))
	footer_buttons.append(stats_button)
	if shop:
		footer_buttons.append(_button("Zur Filmwahl", 4, Rect2(350, 307, 108, 40)))
	confirm_button = _button("Bestätigen", -1, Rect2(468, 307, 150, 40))
	confirm_button.pressed.connect(func() -> void: selected.emit(focused_offer))
	footer_buttons.append(confirm_button)
	if offer_buttons.is_empty():
		focused_offer = -1
		confirm_button.disabled = true
		detail_title.text = "Keine Angebote"
		_wire_decision_focus()
		stats_button.grab_focus()
		return
	_focus_offer(state, clampi(offer_index, 0, offer_buttons.size() - 1))
	if return_from_stats:
		stats_button.grab_focus()
	else:
		offer_buttons[focused_offer].grab_focus()

func _focus_offer(state: Director, index: int) -> void:
	focused_offer = index
	var preview: Director.OfferPreview = state.preview_offer(index)
	if preview == null:
		return
	var shop: bool = state.run.phase == Run.Phase.SHOP
	detail_title.text = "Kaufvorschau · " + preview.card.display_name() if shop else "Dauerhaft · " + preview.card.display_name()
	confirm_button.disabled = not preview.can_confirm
	confirm_button.text = "Kaufen · %d Cr" % preview.price if shop else "Upgrade wählen"
	if preview.was_bought:
		confirm_button.text = "Gekauft"
	var synergies: PackedStringArray = [] if preview.was_bought else Comparison.synergies(preview.card.id, preview.projected_ranks, state.run)
	synergy_hint.text = "Synergien ↓" if not synergies.is_empty() else ""
	confirm_button.add_theme_color_override(&"font_color", ACCENT)
	for offer_index: int in range(offer_buttons.size()):
		var offer: Button = offer_buttons[offer_index]
		var is_active: bool = offer_index == index
		for style_name: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			offer.add_theme_stylebox_override(style_name, active_offer_style if is_active else offer_style)
		offer.add_theme_color_override(&"font_color", ACCENT if is_active else INK)
		offer.add_theme_color_override(&"font_focus_color", ACCENT)
		offer.size = OFFER_SIZE
	for child: Node in detail_content.get_children():
		detail_content.remove_child(child)
		child.queue_free()
	detail_scroll.scroll_vertical = 0
	if not preview.unavailable_reason.is_empty():
		_block(preview.unavailable_reason, MUTED if preview.was_bought else LOSS, detail_content)
	if not preview.was_bought:
		var shown_header: bool
		for key: StringName in preview.after:
			if key == &"max_health":
				continue
			var direction: int = Comparison.direction(key, preview)
			if direction != 0:
				if not shown_header:
					_compare_row("Wert", "Jetzt", "Danach", MUTED, MUTED)
					shown_header = true
				_compare_row(Comparison.label(key), Comparison.value(key, preview.before),
					("↑ " if direction > 0 else "↓ ") + Comparison.value(key, preview.after),
					GAIN if Comparison.is_improvement(key, direction) else LOSS)
		if shop and preview.can_confirm:
			if not shown_header:
				_compare_row("Wert", "Jetzt", "Danach", MUTED, MUTED)
			_compare_row("Guthaben", "%d Cr" % state.run.credits, "↓ %d Cr" % preview.balance, LOSS)
			_compare_row("Preis Neuwurf", "%d Cr" % state.run.reroll_price(), "↑ %d Cr" % preview.next_reroll_price, LOSS)
	var explanation: String = Comparison.detail(preview, state.fighter)
	if not explanation.is_empty():
		_block(explanation, INK, detail_content)
	if preview.location != null:
		_block("Nächste Welle · " + preview.location.title, ACCENT, detail_content, 13)
		_block(preview.location.description, INK, detail_content)
	if not synergies.is_empty():
		_block("Synergien", ACCENT, detail_content, 13)
		for line: String in synergies:
			_block(line, INK, detail_content)
	_wire_decision_focus()

func _wire_decision_focus() -> void:
	var enabled: Array[Button] = footer_buttons.filter(func(button: Button) -> bool: return not button.disabled)
	for index: int in range(offer_buttons.size()):
		var offer: Button = offer_buttons[index]
		var right: Control = confirm_button if not confirm_button.disabled else detail_scroll
		offer.focus_neighbor_top = offer.get_path_to(offer_buttons[maxi(index - 1, 0)])
		offer.focus_neighbor_bottom = offer.get_path_to(offer_buttons[index + 1] if index + 1 < offer_buttons.size() else enabled[0])
		offer.focus_neighbor_left = offer.get_path_to(offer)
		offer.focus_neighbor_right = offer.get_path_to(right)
	for index: int in range(enabled.size()):
		var button: Button = enabled[index]
		button.focus_neighbor_left = button.get_path_to(enabled[maxi(index - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(enabled[index + 1] if index + 1 < enabled.size() else detail_scroll)
		button.focus_neighbor_bottom = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(offer_buttons[focused_offer] if focused_offer >= 0 else detail_scroll)
	detail_scroll.focus_neighbor_left = detail_scroll.get_path_to(offer_buttons[focused_offer] if focused_offer >= 0 else stats_button)
	detail_scroll.focus_neighbor_bottom = detail_scroll.get_path_to(enabled.back())

func _make_scroll(rect: Rect2) -> void:
	detail_scroll = ScrollContainer.new()
	detail_scroll.position = rect.position
	detail_scroll.size = rect.size
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.focus_mode = Control.FOCUS_ALL
	detail_scroll.get_v_scroll_bar().step = 18
	detail_scroll.gui_input.connect(_scroll_detail)
	surface.add_child(detail_scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override(&"margin_right", 9)
	detail_scroll.add_child(inset)
	detail_content = VBoxContainer.new()
	detail_content.add_theme_constant_override(&"separation", 3)
	inset.add_child(detail_content)

func _scroll_detail(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
		var direction: int = -1 if event.is_action_pressed(&"ui_up", true) else 1
		var bar: VScrollBar = detail_scroll.get_v_scroll_bar()
		var target: float = clampf(bar.value + direction * 34, 0, maxf(0, bar.max_value - bar.page))
		if not is_equal_approx(target, bar.value):
			detail_scroll.scroll_vertical = roundi(target)
			detail_scroll.accept_event()

func _offer_style(is_active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#203a45") if is_active else Color("#14232e")
	style.border_color = ACCENT
	style.border_width_left = 3 if is_active else 0
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.set_corner_radius_all(3)
	return style

func _offer_focus_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = _offer_style(false)
	style.draw_center = false
	style.border_color = INK
	style.set_border_width_all(1)
	return style

func _compare_row(title: String, before: String, after: String, tone: Color, title_tone: Color = INK) -> void:
	var row := HBoxContainer.new()
	detail_content.add_child(row)
	var name_label: Label = _block(title, title_tone, row)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index: int in range(2):
		var cell: Label = _block(before if index == 0 else after, title_tone if index == 0 else tone, row)
		cell.custom_minimum_size.x = 83
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _stat_row(column: VBoxContainer, title: String, value: String) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	_block(title, INK, row).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_block(value, ACCENT, row)

func _block(value: String, tone: Color, parent: Container, font_size: int = 12) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", tone)
	if parent is VBoxContainer:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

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
	button.pressed.connect(game_audio.play_effect.bind(Audio.Effect.UI))
	if index >= 0:
		button.pressed.connect(func() -> void: selected.emit(index))
	surface.add_child(button)
	buttons.append(button)
	return button
