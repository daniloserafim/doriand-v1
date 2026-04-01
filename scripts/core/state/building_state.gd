extends RefCounted
class_name BuildingState

var building_id: String = ""
var owner_player_id: String = ""
var vertex_id: String = ""
var edge_id: String = ""
var building_type: String = "building"
var defense_value: int = 0
var stored_toll_ou: int = 0
var destroyed: bool = false
var collapsed: bool = false

func to_dictionary() -> Dictionary:
	return {
		"building_id": building_id,
		"owner_player_id": owner_player_id,
		"vertex_id": vertex_id,
		"edge_id": edge_id,
		"building_type": building_type,
		"defense_value": defense_value,
		"stored_toll_ou": stored_toll_ou,
		"destroyed": destroyed,
		"collapsed": collapsed,
	}
