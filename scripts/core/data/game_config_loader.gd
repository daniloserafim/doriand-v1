extends RefCounted
class_name GameConfigLoader

func load_from_file(path: String) -> GameConfig:
	var config := GameConfig.new()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to open game config at %s" % path)
		return config
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Game config must be a JSON object at %s" % path)
		return config
	config.match_seed = int(parsed.get("match_seed", 1))
	config.player_count = int(parsed.get("player_count", 2))
	config.starting_hand_size = int(parsed.get("starting_hand_size", 7))
	config.max_turn_duration_seconds = int(parsed.get("max_turn_duration_seconds", 60))
	config.stage_count = int(parsed.get("stage_count", 5))
	config.initial_stage_hand_size = int(parsed.get("initial_stage_hand_size", 7))
	config.content_manifest_path = String(parsed.get("content_manifest_path", ""))
	config.board_definition = Dictionary(parsed.get("board_definition", {}))
	return config
