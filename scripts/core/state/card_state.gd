extends RefCounted
class_name CardState

var card_instance_id: String = ""
var definition_id: String = ""
var owner_player_id: String = ""
var zone: String = "draw_pile"
var exhausted: bool = false
var stage_level: int = 1

func to_dictionary() -> Dictionary:
	return {
		"card_instance_id": card_instance_id,
		"definition_id": definition_id,
		"owner_player_id": owner_player_id,
		"zone": zone,
		"exhausted": exhausted,
		"stage_level": stage_level,
	}
