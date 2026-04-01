extends RefCounted
class_name GameConfigLoader

const Log := preload("res://scripts/core/debug/logger.gd")

func load_from_file(path: String) -> GameConfig:
	var config := GameConfig.new()
	Log.log("Loading game config.", "config", {"path": path})
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		Log.error("Unable to open game config at %s" % path, "config")
		return config
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		Log.error("Game config must be a JSON object at %s" % path, "config")
		return config
	config.match_seed = int(parsed.get("match_seed", 1))
	config.player_count = int(parsed.get("player_count", 2))
	config.starting_hand_size = int(parsed.get("starting_hand_size", 7))
	config.max_turn_duration_seconds = int(parsed.get("max_turn_duration_seconds", 60))
	config.stage_count = int(parsed.get("stage_count", 5))
	config.initial_stage_hand_size = int(parsed.get("initial_stage_hand_size", 7))
	config.content_manifest_path = String(parsed.get("content_manifest_path", ""))
	config.board_definition = Dictionary(parsed.get("board_definition", {}))
	Log.log("Game config loaded.", "config", config.to_dictionary() if config.has_method("to_dictionary") else {
		"match_seed": config.match_seed,
		"player_count": config.player_count,
		"starting_hand_size": config.starting_hand_size,
		"max_turn_duration_seconds": config.max_turn_duration_seconds,
		"stage_count": config.stage_count,
		"initial_stage_hand_size": config.initial_stage_hand_size,
		"content_manifest_path": config.content_manifest_path,
	})
	return config
