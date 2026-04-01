extends RefCounted
class_name GameConfig

var match_seed: int = 1
var player_count: int = 2
var starting_hand_size: int = 7
var max_turn_duration_seconds: int = 60
var stage_count: int = 5
var initial_stage_hand_size: int = 7
var content_manifest_path: String = ""
var board_definition: Dictionary = {}

func to_dictionary() -> Dictionary:
	return {
		"match_seed": match_seed,
		"player_count": player_count,
		"starting_hand_size": starting_hand_size,
		"max_turn_duration_seconds": max_turn_duration_seconds,
		"stage_count": stage_count,
		"initial_stage_hand_size": initial_stage_hand_size,
		"content_manifest_path": content_manifest_path,
		"board_definition": board_definition.duplicate(true),
	}
