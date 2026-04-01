extends RefCounted
class_name EdgeState

var edge_id: String = ""
var vertex_a_id: String = ""
var vertex_b_id: String = ""
var tile_ids: Array[String] = []
var adjacent_edge_ids: Array[String] = []
var path_type: String = "path"
var occupant_banner_id: String = ""
var occupant_building_id: String = ""

func get_vertex_ids() -> Array[String]:
	return [vertex_a_id, vertex_b_id]

func to_dictionary() -> Dictionary:
	return {
		"edge_id": edge_id,
		"vertex_a_id": vertex_a_id,
		"vertex_b_id": vertex_b_id,
		"tile_ids": tile_ids.duplicate(),
		"adjacent_edge_ids": adjacent_edge_ids.duplicate(),
		"path_type": path_type,
		"occupant_banner_id": occupant_banner_id,
		"occupant_building_id": occupant_building_id,
	}
