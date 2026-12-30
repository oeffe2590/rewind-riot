extends RefCounted

const Fighter = preload("res://src/fighter.gd")
const GUEST_ID: StringName = &"guest_01"
const STARTING_IDS: Array[StringName] = [&"echo", &"knox", &"roxy"]

class Character:
	var id: StringName
	var title: String
	var archetype: Fighter.Kind
	var color: Color
	var unlock: StringName

	func _init(key: StringName, name: String, kind: Fighter.Kind, tint: Color, requirement: StringName = &"") -> void:
		id = key
		title = name
		archetype = kind
		color = tint
		unlock = requirement

class Achievement:
	var id: StringName
	var title: String
	var condition: String
	var metric: StringName
	var target: int
	var character_id: StringName
	var reward_id: StringName

	func _init(key: StringName, name: String, detail: String, measure: StringName, threshold: int,
			personal: StringName = &"", reward: StringName = &"") -> void:
		id = key
		title = name
		condition = detail
		metric = measure
		target = threshold
		character_id = personal
		reward_id = reward

static func characters() -> Array[Character]:
	return [
		Character.new(&"echo", "Echo", Fighter.Kind.ECHO, Fighter.COLORS[Fighter.Kind.ECHO]),
		Character.new(&"knox", "Knox", Fighter.Kind.KNOX, Fighter.COLORS[Fighter.Kind.KNOX]),
		Character.new(&"roxy", "Roxy", Fighter.Kind.ROXY, Fighter.COLORS[Fighter.Kind.ROXY]),
		Character.new(GUEST_ID, "Vera", Fighter.Kind.ROXY, Color("#a6edac"), &"first_blood"),
	]

static func find_character(id: StringName) -> Character:
	for character: Character in characters():
		if character.id == id:
			return character
	return null

static func achievements() -> Array[Achievement]:
	return [
		Achievement.new(&"first_blood", "First Blood", "Besiege insgesamt 25 Gegner.", &"kills", 25, &"", GUEST_ID),
		Achievement.new(&"deja_vu", "Déjà Vu", "Erzeuge in einem Run zehn Nachbilder mit Echo.", &"afterimages", 10, &"echo"),
		Achievement.new(&"crowd_control", "Crowd Control", "Sammle mit Knox zwölf Gegner in einer Lawine.", &"pile_size", 12, &"knox"),
		Achievement.new(&"chain_reaction", "Chain Reaction", "Löse in einem Run fünf starke Einzüge mit Roxy aus.", &"surges", 5, &"roxy"),
		Achievement.new(&"one_hit_wonder", "One Hit Wonder", "Lande einen Treffer mit mindestens 6 LP Wucht.", &"hit", 6),
		Achievement.new(&"perfect_take", "Perfect Take", "Überstehe eine Welle ohne LP-Verlust.", &"clean_waves", 1, &"", &"footwork"),
		Achievement.new(&"double_feature", "Double Feature", "Gewinne zwei Kampagnen.", &"wins", 2, &"", &"aftershock"),
		Achievement.new(&"all_star_cast", "All-Star Cast", "Gewinne mit drei verschiedenen Figuren.", &"winning_characters", 3, &"", &"second_unit"),
		Achievement.new(&"low_budget", "Low Budget", "Gewinne eine Kampagne ohne Kauf oder Neuwurf.", &"no_shop_win", 1),
		Achievement.new(&"collectors_edition", "Collector’s Edition", "Entdecke zwölf verschiedene Filme und Shopartikel.", &"discoveries", 12, &"", &"pickup_kit"),
		Achievement.new(&"box_office_hit", "Box Office Hit", "Verdiene in einem Run mindestens 100 Credits.", &"credits", 100),
		Achievement.new(&"final_curtain", "Final Curtain", "Gewinne Final Cut mit drei verschiedenen Figuren.", &"final_winners", 3),
	]
