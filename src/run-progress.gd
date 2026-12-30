extends RefCounted

const Content = preload("res://src/run-content.gd")
const Difficulty = preload("res://src/run-difficulty.gd")
const DEFAULT_PATH: String = "user://progression.json"
const VERSION: int = 2
const MAX_FILE_BYTES: int = 1024 * 1024
const REPORT_HISTORY: int = 96

enum Outcome { WON, LOST, ABORTED, ENDLESS }

class Report:
	var token: String
	var character_id: StringName
	var difficulty: Difficulty.Tier
	var outcome: Outcome
	var completed: int
	var wave: int
	var kills: int
	var credits: int
	var no_shop: bool
	var standalone_tape: bool
	var films: PackedStringArray
	var items: PackedStringArray
	var enemies: PackedStringArray
	var metrics: Dictionary[StringName, int] = {}

var data: Dictionary = _fresh()
var save_path: String
var last_error: Error = OK
var needs_save: bool = false
var may_save: bool = true
var using_backup: bool = false
var newly_earned: PackedStringArray

func load_from(path: String = DEFAULT_PATH) -> Error:
	save_path = path
	data = _fresh()
	needs_save = false
	may_save = true
	using_backup = false
	newly_earned.clear()
	last_error = OK
	if path.is_empty():
		return OK
	var primary_exists: bool = FileAccess.file_exists(path)
	var backup_exists: bool = FileAccess.file_exists(path + ".bak")
	if not primary_exists and not backup_exists:
		return OK
	var primary: Dictionary = _read(path) if primary_exists else {}
	if _is_count(primary.get("version")) and primary.get("version") > VERSION:
		may_save = false
		last_error = ERR_UNAVAILABLE
		return last_error
	var previous_version: Variant = primary.get("version")
	if _is_valid(_upgrade(primary)):
		data = primary
		needs_save = previous_version != VERSION
		return OK
	var backup: Dictionary = _read(path + ".bak") if backup_exists else {}
	if _is_valid(_upgrade(backup)):
		data = backup
		using_backup = true
		needs_save = true
		return OK
	may_save = false
	last_error = ERR_FILE_CORRUPT
	return last_error

func save() -> Error:
	if not may_save:
		return last_error
	if save_path.is_empty() or not needs_save:
		needs_save = false
		last_error = OK
		return OK
	var temporary: String = save_path + ".new"
	var pending: FileAccess = FileAccess.open(temporary, FileAccess.WRITE)
	if pending == null:
		last_error = FileAccess.get_open_error()
		return last_error
	pending.store_string(JSON.stringify(data))
	pending.flush()
	last_error = pending.get_error()
	pending.close()
	if last_error != OK:
		return last_error
	var installed: String = ProjectSettings.globalize_path(save_path)
	var candidate: String = ProjectSettings.globalize_path(temporary)
	var backup: String = installed + ".bak"
	if FileAccess.file_exists(save_path) and not using_backup:
		last_error = DirAccess.rename_absolute(installed, backup)
		if last_error != OK:
			return last_error
	last_error = DirAccess.rename_absolute(candidate, installed)
	if last_error == OK:
		using_backup = false
		needs_save = false
	elif FileAccess.file_exists(save_path + ".bak") and not FileAccess.file_exists(save_path):
		using_backup = true
	return last_error

func record(report: Report) -> Error:
	if report == null or report.token.is_empty() or not Difficulty.is_valid(report.difficulty) \
			or Content.find_character(report.character_id) == null or report.outcome not in Outcome.values() \
			or report.wave < 1 or report.completed < 0 or report.completed > report.wave or report.kills < 0 or report.credits < 0 \
			or (report.outcome == Outcome.WON and (report.completed != Difficulty.CAMPAIGN_WAVES or report.wave != Difficulty.CAMPAIGN_WAVES)):
		return ERR_INVALID_PARAMETER
	var seen: Array = data["reports"]
	if report.token in seen:
		return save()
	seen.append(report.token)
	if seen.size() > REPORT_HISTORY:
		seen.pop_front()
	var stats: Dictionary = data["stats"]
	stats["kills"] = int(stats.get("kills", 0)) + report.kills
	var character_key: String = String(report.character_id)
	var roster_stats: Dictionary = data["castStats"]
	var individual: Dictionary = roster_stats.get(character_key, {})
	if report.outcome != Outcome.ENDLESS or report.standalone_tape:
		stats["runs"] = int(stats.get("runs", 0)) + 1
		individual["runs"] = int(individual.get("runs", 0)) + 1
	if report.outcome != Outcome.ENDLESS:
		var results: Array[String] = ["wins", "losses", "abandoned"]
		var key: String = results[report.outcome]
		stats[key] = int(stats.get(key, 0)) + 1
		individual[key] = int(individual.get(key, 0)) + 1
	elif report.standalone_tape:
		stats["tapes"] = int(stats.get("tapes", 0)) + 1
		individual["tapes"] = int(individual.get("tapes", 0)) + 1
	individual["kills"] = int(individual.get("kills", 0)) + report.kills
	roster_stats[character_key] = individual
	var character_records: Dictionary = data["records"]
	var name_key: String = String(report.character_id)
	var record_data: Dictionary = character_records.get(name_key, {})
	var mode_key: String = "endless" if report.outcome == Outcome.ENDLESS else str(report.difficulty)
	var best: Dictionary = record_data.get(mode_key, {})
	best["wave"] = maxi(int(best.get("wave", 0)), report.completed)
	best["reachedWave"] = maxi(int(best.get("reachedWave", 0)), report.wave)
	best["kills"] = maxi(int(best.get("kills", 0)), report.kills)
	best["credits"] = maxi(int(best.get("credits", 0)), report.credits)
	record_data[mode_key] = best
	character_records[name_key] = record_data
	for id: String in report.films:
		data["films"][id] = true
	for id: String in report.items:
		data["items"][id] = true
	for id: String in report.enemies:
		data["enemies"][id] = true
	if report.outcome == Outcome.WON:
		var shelf: Dictionary = data["shelf"]
		var tier_key: String = str(report.difficulty)
		var winners: Array = shelf.get(tier_key, [])
		if name_key not in winners:
			winners.append(name_key)
		shelf[tier_key] = winners
	_update_achievements(report)
	needs_save = true
	return save()

func winners(tier: int) -> PackedStringArray:
	return PackedStringArray(data["shelf"].get(str(tier), []))

func is_difficulty_unlocked(tier: int) -> bool:
	if not Difficulty.is_valid(tier):
		return false
	for index: int in range(1, tier + 1):
		if winners(index - 1).size() < Difficulty.REQUIRED_WINNERS[index]:
			return false
	return true

func has_personal_clear(id: StringName, tier: int) -> bool:
	return String(id) in winners(tier)

func is_endless_unlocked() -> bool:
	return not winners(Difficulty.Tier.FINAL_CUT).is_empty()

func is_character_unlocked(id: StringName) -> bool:
	var character: Content.Character = Content.find_character(id)
	return character != null and (character.unlock == &"" or has_achievement(character.unlock))

func character_name(id: StringName) -> String:
	var character: Content.Character = Content.find_character(id)
	if character == null:
		return ""
	return character.title if is_character_unlocked(id) else "Mystery"

func unlocked_rewards() -> Array[StringName]:
	var result: Array[StringName] = []
	for achievement: Content.Achievement in Content.achievements():
		if achievement.reward_id != &"" and has_achievement(achievement.id):
			result.append(achievement.reward_id)
	return result

func has_achievement(id: StringName) -> bool:
	return data["earned"].has(String(id))

func achievement_progress(id: StringName) -> int:
	return int(data["progress"].get(String(id), 0))

func character_stats(id: StringName) -> Dictionary:
	return data["castStats"].get(String(id), {}).duplicate()

func is_discovered(category: String, id: StringName) -> bool:
	if category == "items" and id in [&"time_stabilizer", &"shock_absorber"] and data["items"].has("stability"):
		return true
	return category in ["films", "items", "enemies"] and data[category].has(String(id))

func is_favorite(category: String, id: StringName) -> bool:
	return data["favorites"].has(category + "/" + String(id))

func toggle_favorite(category: String, id: StringName) -> Error:
	var allowed: bool = is_character_unlocked(id) if category == "cast" else is_discovered(category, id)
	if not allowed:
		return ERR_UNAUTHORIZED
	var key: String = category + "/" + String(id)
	if is_favorite(category, id):
		data["favorites"].erase(key)
	else:
		data["favorites"][key] = true
	needs_save = true
	return save()

func snapshot() -> Dictionary:
	return data.duplicate(true)

func _update_achievements(report: Report) -> void:
	var all_winners: Dictionary = {}
	for tier: int in range(Difficulty.NAMES.size()):
		for name: String in winners(tier):
			all_winners[name] = true
	var stats: Dictionary = data["stats"]
	var measures := report.metrics.duplicate()
	measures[&"wins"] = int(stats.get("wins", 0))
	measures[&"kills"] = int(stats.get("kills", 0))
	measures[&"winning_characters"] = all_winners.size()
	measures[&"final_winners"] = winners(Difficulty.Tier.FINAL_CUT).size()
	measures[&"discoveries"] = data["films"].size() + data["items"].size()
	measures[&"credits"] = report.credits
	measures[&"no_shop_win"] = 1 if report.outcome == Outcome.WON and report.no_shop else 0
	newly_earned.clear()
	for achievement: Content.Achievement in Content.achievements():
		if achievement.character_id != &"" and achievement.character_id != report.character_id:
			continue
		var key: String = String(achievement.id)
		var value: int = maxi(achievement_progress(achievement.id), measures.get(achievement.metric, 0))
		data["progress"][key] = mini(value, achievement.target)
		if value >= achievement.target and not has_achievement(achievement.id):
			data["earned"][key] = true
			newly_earned.append(key)

static func _fresh() -> Dictionary:
	return {"version": VERSION, "stats": {}, "records": {}, "shelf": {}, "films": {}, "items": {},
		"earned": {}, "progress": {}, "reports": [], "castStats": {}, "enemies": {}, "favorites": {}}

static func _upgrade(candidate: Dictionary) -> Dictionary:
	if candidate.get("version") == 1:
		candidate["version"] = VERSION
		candidate["castStats"] = {}
		candidate["enemies"] = {}
		candidate["favorites"] = {}
		# Older files saved successful difficulty marks but not aggregate runs per character.
		if candidate.get("shelf") is Dictionary:
			var roster_stats: Dictionary = candidate["castStats"]
			for shelf: Variant in candidate["shelf"].values():
				if not shelf is Array:
					continue
				for id: Variant in shelf:
					if id is String:
						var known: Dictionary = roster_stats.get(id, {})
						known["wins"] = int(known.get("wins", 0)) + 1
						known["runs"] = known["wins"]
						roster_stats[id] = known
	return candidate

static func _read(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data

static func _is_valid(candidate: Dictionary) -> bool:
	if candidate.get("version") != VERSION or not candidate.get("reports") is Array:
		return false
	if candidate["reports"].size() > REPORT_HISTORY:
		return false
	for token: Variant in candidate["reports"]:
		if not token is String or token.is_empty() or token.length() > 96:
			return false
	for name: String in ["stats", "records", "shelf", "films", "items", "earned", "progress", "castStats", "enemies", "favorites"]:
		if not candidate.get(name) is Dictionary:
			return false
	for name: String in ["films", "items", "earned", "enemies", "favorites"]:
		for value: Variant in candidate[name].values():
			if value != true:
				return false
	for name: String in ["stats", "progress"]:
		for value: Variant in candidate[name].values():
			if not _is_count(value):
				return false
	for tier_key: String in candidate["shelf"]:
		if not tier_key.is_valid_int() or not Difficulty.is_valid(tier_key.to_int()):
			return false
		var shelf: Variant = candidate["shelf"][tier_key]
		if not shelf is Array or shelf.size() > Content.characters().size():
			return false
		var unique: Dictionary = {}
		for id: Variant in shelf:
			if not id is String or unique.has(id) or Content.find_character(StringName(id)) == null:
				return false
			unique[id] = true
	for track: Variant in candidate["castStats"].values():
		if not track is Dictionary or not track.values().all(_is_count):
			return false
	for file_records: Variant in candidate["records"].values():
		if not file_records is Dictionary:
			return false
		for best: Variant in file_records.values():
			if not best is Dictionary or not _is_count(best.get("wave")) or not _is_count(best.get("kills")) \
					or not _is_count(best.get("credits")) or not _is_count(best.get("reachedWave", 0)):
				return false
	return true

static func _is_count(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value <= 9007199254740991 and int(value) == value
