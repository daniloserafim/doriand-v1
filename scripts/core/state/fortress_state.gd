extends RefCounted
class_name FortressState

var fortress_id: String = ""
var owner_player_id: String = ""
var vertex_id: String = ""
var defense_bonus: int = 1
var defense_value: int = 15
var fortress_type: String = "fortress"
var has_relic: bool = false
var production_choice_by_tile_id: Dictionary = {}
var inactive_relic_ids: Array[String] = []
var destroyed: bool = false
var collapsed: bool = false
var collapsed_defense_value: int = 0

func to_dictionary() -> Dictionary:
	return {
		"fortress_id": fortress_id,
		"owner_player_id": owner_player_id,
		"vertex_id": vertex_id,
		"defense_bonus": defense_bonus,
		"defense_value": defense_value,
		"fortress_type": fortress_type,
		"has_relic": has_relic,
		"production_choice_by_tile_id": production_choice_by_tile_id.duplicate(true),
		"inactive_relic_ids": inactive_relic_ids.duplicate(),
		"destroyed": destroyed,
		"collapsed": collapsed,
		"collapsed_defense_value": collapsed_defense_value,
	}
