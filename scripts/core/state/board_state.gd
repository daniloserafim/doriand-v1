extends RefCounted
class_name BoardState

var tiles: Dictionary = {}
var vertices: Dictionary = {}
var edges: Dictionary = {}
var ruins: Dictionary = {}
var metadata: Dictionary = {}

func get_tile(tile_id: String):
	return tiles.get(tile_id)

func get_vertex(vertex_id: String):
	return vertices.get(vertex_id)

func get_edge(edge_id: String):
	return edges.get(edge_id)

func get_ruin(ruin_id: String):
	return ruins.get(ruin_id)

func get_tile_ids() -> Array[String]:
	var ids: Array[String] = []
	for tile_id in tiles.keys():
		ids.append(String(tile_id))
	ids.sort()
	return ids

func get_vertex_ids() -> Array[String]:
	var ids: Array[String] = []
	for vertex_id in vertices.keys():
		ids.append(String(vertex_id))
	ids.sort()
	return ids

func get_edge_ids() -> Array[String]:
	var ids: Array[String] = []
	for edge_id in edges.keys():
		ids.append(String(edge_id))
	ids.sort()
	return ids

func get_ruin_ids() -> Array[String]:
	var ids: Array[String] = []
	for ruin_id in ruins.keys():
		ids.append(String(ruin_id))
	ids.sort()
	return ids
