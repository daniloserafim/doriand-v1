extends RefCounted
class_name BoardSetupGenerator

func decorate_board(board_state: BoardState, random_provider: RandomProvider, content_catalog: CardCatalog) -> void:
	_assign_terrain(board_state, random_provider, content_catalog)
	_assign_markers(board_state, random_provider, content_catalog)
	_place_ruins(board_state, random_provider, content_catalog)
	_assert_board_setup(board_state, content_catalog)

func _assign_terrain(board_state: BoardState, random_provider: RandomProvider, content_catalog: CardCatalog) -> void:
	var terrain_bag: Array[String] = []
	var terrain_counts := content_catalog.board_terrain_counts if content_catalog != null else {}
	for terrain_type in terrain_counts.keys():
		for _count in range(int(terrain_counts[terrain_type])):
			terrain_bag.append(String(terrain_type))
	terrain_bag = random_provider.shuffle_array(terrain_bag)
	var tile_ids := board_state.get_tile_ids()
	for tile_index in range(tile_ids.size()):
		var tile: TileState = board_state.get_tile(tile_ids[tile_index])
		tile.terrain_type = terrain_bag[tile_index]
		tile.water_classification = ""
	for tile_id in tile_ids:
		var tile: TileState = board_state.get_tile(tile_id)
		if tile.terrain_type != "water":
			continue
		var has_adjacent_water := false
		for neighbor_tile_id in tile.neighbor_tile_ids:
			var neighbor_tile: TileState = board_state.get_tile(neighbor_tile_id)
			if neighbor_tile.terrain_type == "water":
				has_adjacent_water = true
				break
		tile.water_classification = "sea" if has_adjacent_water else "lake"

func _assign_markers(board_state: BoardState, random_provider: RandomProvider, content_catalog: CardCatalog) -> void:
	var outer_ring_tile_ids := SetupRulesHelper.get_outer_ring_tile_ids(board_state)
	var starting_outer_tile_id: String = outer_ring_tile_ids[random_provider.next_int(0, outer_ring_tile_ids.size() - 1)]
	var spiral_order := SetupRulesHelper.get_spiral_tile_order(board_state, starting_outer_tile_id)
	var loaded_marker_back_ids := content_catalog.marker_back_ids if content_catalog != null else SetupRulesHelper.build_marker_back_ids()
	var loaded_marker_front_values := content_catalog.marker_front_values if content_catalog != null else SetupRulesHelper.build_marker_front_values()
	for tile_index in range(spiral_order.size()):
		var tile: TileState = board_state.get_tile(spiral_order[tile_index])
		tile.spiral_index = tile_index
		tile.marker_back_id = loaded_marker_back_ids[tile_index]
		tile.marker_front_value = loaded_marker_front_values[tile_index]
	board_state.metadata["marker_spiral_start_tile_id"] = starting_outer_tile_id
	board_state.metadata["marker_spiral_tile_ids"] = spiral_order.duplicate()

func _place_ruins(board_state: BoardState, random_provider: RandomProvider, content_catalog: CardCatalog) -> void:
	board_state.ruins.clear()
	var candidate_vertex_ids := random_provider.shuffle_array(board_state.get_vertex_ids())
	var selected_vertex_ids: Array[String] = []
	for vertex_id in candidate_vertex_ids:
		if not _is_ruin_spacing_valid(board_state, vertex_id, selected_vertex_ids):
			continue
		selected_vertex_ids.append(vertex_id)
		if selected_vertex_ids.size() == int(content_catalog.ruin_count if content_catalog != null else 5):
			break
	assert(selected_vertex_ids.size() == int(content_catalog.ruin_count if content_catalog != null else 5))
	for ruin_index in range(selected_vertex_ids.size()):
		var vertex_id: String = selected_vertex_ids[ruin_index]
		var ruin := RuinState.new()
		ruin.ruin_id = "ruin_%d" % (ruin_index + 1)
		ruin.vertex_id = vertex_id
		ruin.is_public = true
		board_state.ruins[ruin.ruin_id] = ruin
		var vertex: VertexState = board_state.get_vertex(vertex_id)
		vertex.landmark_type = "ruin"

func _is_ruin_spacing_valid(board_state: BoardState, vertex_id: String, existing_vertex_ids: Array[String]) -> bool:
	for existing_vertex_id in existing_vertex_ids:
		var distance := BoardGraphUtilities.distance_in_number_of_paths(board_state, vertex_id, existing_vertex_id)
		if distance >= 0 and distance < 2:
			return false
	return true

func _assert_board_setup(board_state: BoardState, content_catalog: CardCatalog) -> void:
	var terrain_counts: Dictionary = {}
	var marker_number_counts: Dictionary = {}
	var visited_spiral: Dictionary = {}
	for tile_id in board_state.get_tile_ids():
		var tile: TileState = board_state.get_tile(tile_id)
		terrain_counts[tile.terrain_type] = int(terrain_counts.get(tile.terrain_type, 0)) + 1
		marker_number_counts[tile.marker_front_value] = int(marker_number_counts.get(tile.marker_front_value, 0)) + 1
		visited_spiral[tile.marker_back_id] = true
	assert(board_state.tiles.size() == 52)
	var expected_terrain_counts := content_catalog.board_terrain_counts if content_catalog != null else {}
	for terrain_type in expected_terrain_counts.keys():
		assert(int(terrain_counts.get(terrain_type, 0)) == int(expected_terrain_counts[terrain_type]))
	assert(marker_number_counts.get(2, 0) == 6)
	assert(marker_number_counts.get(3, 0) == 6)
	assert(marker_number_counts.get(4, 0) == 7)
	assert(marker_number_counts.get(5, 0) == 7)
	assert(marker_number_counts.get(9, 0) == 7)
	assert(marker_number_counts.get(10, 0) == 7)
	assert(marker_number_counts.get(11, 0) == 6)
	assert(marker_number_counts.get(12, 0) == 6)
	assert(marker_number_counts.get(6, 0) == 0)
	assert(marker_number_counts.get(7, 0) == 0)
	assert(marker_number_counts.get(8, 0) == 0)
	assert(visited_spiral.size() == 52)
	assert(board_state.ruins.size() == int(content_catalog.ruin_count if content_catalog != null else 5))
	for ruin_id in board_state.get_ruin_ids():
		var ruin: RuinState = board_state.get_ruin(ruin_id)
		for other_ruin_id in board_state.get_ruin_ids():
			if ruin_id == other_ruin_id:
				continue
			var other_ruin: RuinState = board_state.get_ruin(other_ruin_id)
			var distance := BoardGraphUtilities.distance_in_number_of_paths(board_state, ruin.vertex_id, other_ruin.vertex_id)
			assert(distance >= 2)
