extends RefCounted
class_name BoardGraphUtilities

static func get_adjacent_tile_ids(board_state: BoardState, tile_id: String) -> Array[String]:
	var tile: TileState = board_state.get_tile(tile_id)
	if tile == null:
		return []
	return tile.neighbor_tile_ids.duplicate()

static func get_adjacent_vertex_ids(board_state: BoardState, vertex_id: String) -> Array[String]:
	var vertex: VertexState = board_state.get_vertex(vertex_id)
	if vertex == null:
		return []
	return vertex.adjacent_vertex_ids.duplicate()

static func get_adjacent_edge_ids(board_state: BoardState, edge_id: String) -> Array[String]:
	var edge: EdgeState = board_state.get_edge(edge_id)
	if edge == null:
		return []
	return edge.adjacent_edge_ids.duplicate()

static func get_tiles_for_vertex(board_state: BoardState, vertex_id: String) -> Array[String]:
	var vertex: VertexState = board_state.get_vertex(vertex_id)
	if vertex == null:
		return []
	return vertex.tile_ids.duplicate()

static func get_tiles_for_edge(board_state: BoardState, edge_id: String) -> Array[String]:
	var edge: EdgeState = board_state.get_edge(edge_id)
	if edge == null:
		return []
	return edge.tile_ids.duplicate()

static func connected_vertex_components(board_state: BoardState, included_vertex_ids: Array[String] = []) -> Array:
	var allowed: Dictionary = {}
	if included_vertex_ids.is_empty():
		for vertex_id in board_state.get_vertex_ids():
			allowed[vertex_id] = true
	else:
		for vertex_id in included_vertex_ids:
			allowed[vertex_id] = true

	var visited: Dictionary = {}
	var components: Array = []
	for vertex_id in allowed.keys():
		if visited.has(vertex_id):
			continue
		var component: Array = []
		var frontier: Array[String] = [vertex_id]
		visited[vertex_id] = true
		while not frontier.is_empty():
			var current_id: String = frontier.pop_front()
			component.append(current_id)
			var vertex: VertexState = board_state.get_vertex(current_id)
			for neighbor_id in vertex.adjacent_vertex_ids:
				if allowed.has(neighbor_id) and not visited.has(neighbor_id):
					visited[neighbor_id] = true
					frontier.append(neighbor_id)
		components.append(component)
	return components

static func shortest_vertex_path(board_state: BoardState, start_vertex_id: String, end_vertex_id: String) -> Array[String]:
	return _shortest_path(board_state, start_vertex_id, end_vertex_id, true)

static func shortest_edge_path(board_state: BoardState, start_edge_id: String, end_edge_id: String) -> Array[String]:
	return _shortest_path(board_state, start_edge_id, end_edge_id, false)

static func tile_ring(board_state: BoardState, center_tile_id: String, radius: int) -> Array[String]:
	var center_tile: TileState = board_state.get_tile(center_tile_id)
	if center_tile == null:
		return []
	var ring: Array[String] = []
	for tile_id in board_state.get_tile_ids():
		var tile: TileState = board_state.get_tile(tile_id)
		if _axial_distance(center_tile.get_axial_coordinate(), tile.get_axial_coordinate()) == radius:
			ring.append(tile_id)
	return ring

static func detect_enclosed_vertex_regions(
	board_state: BoardState,
	is_traversable_edge: Callable,
	is_boundary_vertex: Callable
) -> Array[Dictionary]:
	var visited: Dictionary = {}
	var enclosed_regions: Array = []
	for vertex_id in board_state.get_vertex_ids():
		if visited.has(vertex_id):
			continue
		var region: Array[String] = []
		var touches_boundary := false
		var frontier: Array[String] = [vertex_id]
		visited[vertex_id] = true
		while not frontier.is_empty():
			var current_id: String = frontier.pop_front()
			region.append(current_id)
			if is_boundary_vertex.is_valid() and is_boundary_vertex.call(current_id):
				touches_boundary = true
			var vertex: VertexState = board_state.get_vertex(current_id)
			for edge_id in vertex.adjacent_edge_ids:
				if is_traversable_edge.is_valid() and not is_traversable_edge.call(edge_id):
					continue
				var edge: EdgeState = board_state.get_edge(edge_id)
				for neighbor_vertex_id in edge.get_vertex_ids():
					if neighbor_vertex_id != current_id and not visited.has(neighbor_vertex_id):
						visited[neighbor_vertex_id] = true
						frontier.append(neighbor_vertex_id)
		if not touches_boundary:
			enclosed_regions.append({
				"vertex_ids": region,
				"touches_boundary": touches_boundary,
			})
	return enclosed_regions

static func distance_in_number_of_paths(board_state: BoardState, start_vertex_id: String, end_vertex_id: String) -> int:
	var path := shortest_vertex_path(board_state, start_vertex_id, end_vertex_id)
	if path.is_empty():
		return -1
	return max(0, path.size() - 1)

static func _shortest_path(board_state: BoardState, start_id: String, end_id: String, use_vertices: bool) -> Array[String]:
	if start_id == "" or end_id == "":
		return []
	if start_id == end_id:
		return [start_id]
	var frontier: Array[String] = [start_id]
	var visited: Dictionary = {start_id: true}
	var previous: Dictionary = {}
	while not frontier.is_empty():
		var current_id: String = frontier.pop_front()
		var neighbors: Array[String] = []
		if use_vertices:
			var vertex: VertexState = board_state.get_vertex(current_id)
			if vertex:
				neighbors = vertex.adjacent_vertex_ids
		else:
			var edge: EdgeState = board_state.get_edge(current_id)
			if edge:
				neighbors = edge.adjacent_edge_ids
		for neighbor_id in neighbors:
			if visited.has(neighbor_id):
				continue
			visited[neighbor_id] = true
			previous[neighbor_id] = current_id
			if neighbor_id == end_id:
				return _rebuild_path(previous, start_id, end_id)
			frontier.append(neighbor_id)
	return []

static func _rebuild_path(previous: Dictionary, start_id: String, end_id: String) -> Array[String]:
	var path: Array[String] = [end_id]
	var current_id: String = end_id
	while previous.has(current_id):
		current_id = previous[current_id]
		path.push_front(current_id)
	if path.front() != start_id:
		return []
	return path

static func _axial_distance(a: Vector2i, b: Vector2i) -> int:
	var delta_q := a.x - b.x
	var delta_r := a.y - b.y
	var delta_s := (-a.x - a.y) - (-b.x - b.y)
	return int((abs(delta_q) + abs(delta_r) + abs(delta_s)) / 2)
