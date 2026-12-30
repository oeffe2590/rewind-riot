extends RefCounted

const State = preload("res://src/director-state.gd")
const Progress = State.Progress
const Catalog = State.Catalog
const Content = State.Content

const CATEGORIES: Array[String] = ["cast", "films", "items", "enemies"]
const FILTERS: Array[String] = ["Alle", "Frei", "Gesperrt", "Favoriten"]

class Entry:
	var id: StringName
	var title: String
	var description: String
	var is_open: bool
	var is_seen: bool
	var is_favorite: bool

	func _init(key: StringName, name: String, detail: String, unlocked: bool, seen: bool, favorite: bool) -> void:
		id = key
		title = name
		description = detail
		is_open = unlocked
		is_seen = seen
		is_favorite = favorite

	func status() -> String:
		if not is_open:
			return "Gesperrt"
		return "Entdeckt" if is_seen else "Verfügbar"

static func entries(category: String, progress: Progress, filter_index: int = 0) -> Array[Entry]:
	var result: Array[Entry] = []
	if category == "cast":
		for character: Content.Character in Content.characters():
			var unlocked: bool = progress.is_character_unlocked(character.id)
			result.append(Entry.new(character.id, progress.character_name(character.id),
				requirement(character.id, progress) if not unlocked else "", unlocked, unlocked,
				progress.is_favorite(category, character.id)))
	elif category == "enemies":
		for encounter: Dictionary in State.Enemies.collection_entries():
			var id := StringName(encounter["id"])
			var seen: bool = progress.is_discovered(category, id)
			result.append(Entry.new(id, encounter["name"] if seen else "Unbekannter Gegner",
				encounter["hint"] if seen else "Besiege diesen Gegner in einem Run.", seen, seen,
				progress.is_favorite(category, id)))
	else:
		var rewards: Array[StringName] = []
		for achievement: Content.Achievement in Content.achievements():
			if achievement.reward_id != &"":
				rewards.append(achievement.reward_id)
		var cards: Array[Catalog.Card] = Catalog.films(rewards) if category == "films" else Catalog.shop(rewards)
		for card: Catalog.Card in cards:
			var id: StringName = Catalog.shop_discovery_id(card) if category == "items" else card.id
			var open: bool = id not in rewards or id in progress.unlocked_rewards()
			var seen: bool = open and progress.is_discovered(category, id)
			var title: String = card.title if seen else ("Unbekannter Film" if category == "films" else "Unbekannter Artikel")
			var detail: String = requirement(id, progress) if not open else (
				"Wähle diesen Film für eine Szene." if category == "films" else "Kaufe diesen Artikel in einem Run.")
			if seen:
				detail = card.description
				if category == "films":
					detail += "\n\nStunt auf Stufe I\n" + card.stunt
				elif card.fighter >= 0:
					detail += "\n\nBesetzung · " + State.Fighter.NAMES[card.fighter]
			result.append(Entry.new(id, title, detail, open, seen, progress.is_favorite(category, id)))
	match filter_index:
		1: return result.filter(func(entry: Entry) -> bool: return entry.is_open)
		2: return result.filter(func(entry: Entry) -> bool: return not entry.is_open)
		3: return result.filter(func(entry: Entry) -> bool: return entry.is_favorite)
	return result

static func requirement(id: StringName, progress: Progress) -> String:
	for achievement: Content.Achievement in Content.achievements():
		if achievement.reward_id == id:
			return "%s\nFortschritt %d / %d" % [achievement.condition,
				progress.achievement_progress(achievement.id), achievement.target]
	return ""
