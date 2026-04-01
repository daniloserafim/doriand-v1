extends RefCounted
class_name BoardGraphBuilder

const AXIAL_DIRECTIONS := [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]

const ROW_LENGTHS := [4, 5, 6, 7, 8, 7, 6, 5, 4]

func build_large_hex_board(board_definition: Dictionary) -> BoardState:
	var board_state := BoardState.new()
	board_state.metadata = {
		"shape": board_definition.get("shape", "large_hex_4_5"),
		"outer_side_lengths": board_definition.get("outer_side_lengths", [4, 5]),
	}

	var coordinate_map: Dictionary = {}
	for coordinate in _generate_large_hex_tile_coordinates():
		var tile := TileState.new()
		tile.axial_q = coordinate.x
		tile.axial_r = coordinate.y
		tile.tile_id = "tile_%d_%d" % [tile.axial_q, tile.axial_r]
		board_state.tiles[tile.tile_id] = tile
		coordinate_map[_coordinate_key(tile.get_axial_coordinate())] = tile.tile_id

	for tile_id in board_state.get_tile_ids():
		var tile: TileState = board_state.get_tile(tile_id)
		for direction in AXIAL_DIRECTIONS:
			var neighbor_key := _coordinate_key(tile.get_axial_coordinate() + direction)
			if coordinate_map.has(neighbor_key):
				tile.neighbor_tile_ids.append(coordinate_map[neighbor_key])

	var vertex_ids_by_key: Dictionary = {}
	var edge_ids_by_key: Dictionary = {}
	for tile_id in board_state.get_tile_ids():
		var tile: TileState = board_state.get_tile(tile_id)
		var corners := _get_tile_corner_keys(tile.get_axial_coordinate())
		for corner_key in corners:
			if not vertex_ids_by_key.has(corner_key):
				var vertex := VertexState.new()
				vertex.vertex_id = "vertex_%d" % (board_state.vertices.size() + 1)
				vertex.coordinate_key = corner_key
				board_state.vertices[vertex.vertex_id] = vertex
				vertex_ids_by_key[corner_key] = vertex.vertex_id
			var vertex_id: String = vertex_ids_by_key[corner_key]
			var vertex: VertexState = board_state.get_vertex(vertex_id)
			if not vertex.tile_ids.has(tile.tile_id):
				vertex.tile_ids.append(tile.tile_id)
			tile.vertex_ids.append(vertex_id)

		for edge_index in range(corners.size()):
			var corner_a_key: String = corners[edge_index]
			var corner_b_key: String = corners[(edge_index + 1) % corners.size()]
			var vertex_a_id: String = vertex_ids_by_key[corner_a_key]
			var vertex_b_id: String = vertex_ids_by_key[corner_b_key]
			var edge_key := _edge_key(vertex_a_id, vertex_b_id)
			if not edge_ids_by_key.has(edge_key):
				var edge := EdgeState.new()
				edge.edge_id = "edge_%d" % (board_state.edges.size() + 1)
				edge.vertex_a_id = vertex_a_id
				edge.vertex_b_id = vertex_b_id
				board_state.edges[edge.edge_id] = edge
				edge_ids_by_key[edge_key] = edge.edge_id
			var edge_id: String = edge_ids_by_key[edge_key]
			var edge: EdgeState = board_state.get_edge(edge_id)
			if not edge.tile_ids.has(tile.tile_id):
				edge.tile_ids.append(tile.tile_id)
			tile.edge_ids.append(edge_id)

	for edge_id in board_state.get_edge_ids():
		var edge: EdgeState = board_state.get_edge(edge_id)
		for vertex_id in edge.get_vertex_ids():
			var vertex: VertexState = board_state.get_vertex(vertex_id)
			if not vertex.adjacent_edge_ids.has(edge_id):
				vertex.adjacent_edge_ids.append(edge_id)
			for other_vertex_id in edge.get_vertex_ids():
				if other_vertex_id != vertex_id and not vertex.adjacent_vertex_ids.has(other_vertex_id):
					vertex.adjacent_vertex_ids.append(other_vertex_id)

	for edge_id in board_state.get_edge_ids():
		var edge: EdgeState = board_state.get_edge(edge_id)
		var adjacent_edges: Dictionary = {}
		for vertex_id in edge.get_vertex_ids():
			var vertex: VertexState = board_state.get_vertex(vertex_id)
			for adjacent_edge_id in vertex.adjacent_edge_ids:
				if adjacent_edge_id != edge_id:
					adjacent_edges[adjacent_edge_id] = true
		edge.adjacent_edge_ids.clear()
		for adjacent_edge_id in adjacent_edges.keys():
			edge.adjacent_edge_ids.append(String(adjacent_edge_id))

	return board_state

func _generate_large_hex_tile_coordinates() -> Array[Vector2i]:
	var coordinates: Array[Vector2i] = []
	for row_index in range(ROW_LENGTHS.size()):
		var row_length: int = ROW_LENGTHS[row_index]
		var axial_r := row_index - 4
		var axial_q_start: int = maxi(-4, -axial_r - 4)
		for column_index in range(row_length):
			coordinates.append(Vector2i(axial_q_start + column_index, axial_r))
	return coordinates

func _coordinate_key(coordinate: Vector2i) -> String:
	return "%d,%d" % [coordinate.x, coordinate.y]

func _edge_key(vertex_a_id: String, vertex_b_id: String) -> String:
	if vertex_a_id < vertex_b_id:
		return "%s|%s" % [vertex_a_id, vertex_b_id]
	return "%s|%s" % [vertex_b_id, vertex_a_id]

func _get_tile_corner_keys(coordinate: Vector2i) -> Array[String]:
	var center := _axial_to_world(coordinate)
	var corners: Array[String] = []
	for corner_index in range(6):
		var angle := -PI / 6.0 + (PI / 3.0 * corner_index)
		var corner_point := center + Vector2(cos(angle), sin(angle))
		corners.append(_vector_key(corner_point))
	return corners

func _axial_to_world(coordinate: Vector2i) -> Vector2:
	return Vector2(
		sqrt(3.0) * (float(coordinate.x) + float(coordinate.y) / 2.0),
		1.5 * float(coordinate.y)
	)

func _vector_key(value: Vector2) -> String:
	return "%.4f,%.4f" % [snapped(value.x, 0.0001), snapped(value.y, 0.0001)]
