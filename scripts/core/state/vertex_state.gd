extends RefCounted
class_name VertexState

var vertex_id: String = ""
var coordinate_key: String = ""
var adjacent_vertex_ids: Array[String] = []
var adjacent_edge_ids: Array[String] = []
var tile_ids: Array[String] = []
var landmark_type: String = "landmark"
var occupant_building_id: String = ""

func to_dictionary() -> Dictionary:
	return {
		"vertex_id": vertex_id,
		"coordinate_key": coordinate_key,
		"adjacent_vertex_ids": adjacent_vertex_ids.duplicate(),
		"adjacent_edge_ids": adjacent_edge_ids.duplicate(),
		"tile_ids": tile_ids.duplicate(),
		"landmark_type": landmark_type,
		"occupant_building_id": occupant_building_id,
	}
