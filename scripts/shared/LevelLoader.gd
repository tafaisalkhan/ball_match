extends Node
class_name LevelLoader
## LevelLoader — Reads JSON level files and returns typed data dictionaries.
## Usage: LevelLoader.load_levels("res://data/levels/math/addition_levels.json")

static func load_levels(json_path: String) -> Array:
	var file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if not file:
		push_error("LevelLoader: Cannot open " + json_path)
		return []
	var json_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(json_text)
	if parsed == null:
		push_error("LevelLoader: Invalid JSON in " + json_path)
		return []
	if parsed is Array:
		return parsed
	elif parsed is Dictionary and parsed.has("levels") and parsed["levels"] is Array:
		return parsed["levels"]
	push_error("LevelLoader: Expected Array or {'levels': [...]} at root of " + json_path)
	return []

static func load_config() -> Dictionary:
	# game_config.json is a single dict, not array
	var file: FileAccess = FileAccess.open("res://data/game_config.json", FileAccess.READ)
	if not file:
		return {}
	var txt: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	return {}

static func get_level(json_path: String, index: int) -> Dictionary:
	var levels: Array = load_levels(json_path)
	if levels.is_empty():
		return {}
	var entry_index := maxi(0, index)
	if entry_index >= levels.size():
		var advanced_count := mini(35, levels.size())
		entry_index = levels.size() - advanced_count + posmod(index - levels.size(), advanced_count)
	var entry: Variant = levels[entry_index]
	if entry is Dictionary:
		return entry
	return {}

static func levels_count(json_path: String) -> int:
	return load_levels(json_path).size()
