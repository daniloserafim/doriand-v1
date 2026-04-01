extends RefCounted
class_name TileState

var tile_id: String = ""
var axial_q: int = 0
var axial_r: int = 0
var terrain_type: String = "prairie"
var water_classification: String = ""
var marker_back_id: String = ""
var marker_front_value: int = 0
var spiral_index: int = -1
var neighbor_tile_ids: Array[String] = []
var vertex_ids: Array[String] = []
var edge_ids: Array[String] = []

func get_axial_coordinate() -> Vector2i:
	return Vector2i(axial_q, axial_r)

func to_dictionary() -> Dictionary:
	return {
		"tile_id": tile_id,
		"axial_q": axial_q,
		"axial_r": axial_r,
		"terrain_type": terrain_type,
		"water_classification": water_classification,
		"marker_back_id": marker_back_id,
		"marker_front_value": marker_front_value,
		"spiral_index": spiral_index,
		"neighbor_tile_ids": neighbor_tile_ids.duplicate(),
		"vertex_ids": vertex_ids.duplicate(),
		"edge_ids": edge_ids.duplicate(),
	}
