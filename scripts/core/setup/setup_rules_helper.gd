extends RefCounted
class_name SetupRulesHelper

const KINGDOM_IDS := [
	"aurora_conclave",
	"cinder_crown",
	"tide_union",
	"verdant_houses",
	"obsidian_circle",
	"gilded_compass",
]

const BASIC_RESOURCE_BY_TERRAIN := {
	"crystal_desert": "crystal",
	"forest": "wood",
	"snowy_mountain": "ore",
	"volcanic_mountain": "ember",
	"prairie": "grain",
	"water": "fish",
}

static func build_marker_back_ids() -> Array[String]:
	var marker_ids: Array[String] = []
	for prefix in ["1", "2"]:
		for code in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
			marker_ids.append("%s%s" % [prefix, code])
	return marker_ids

static func build_marker_front_values() -> Array[int]:
	var counts := {
		2: 6,
		3: 6,
		4: 7,
		5: 7,
		9: 7,
		10: 7,
		11: 6,
		12: 6,
	}
	var values: Array[int] = []
	for number in [2, 3, 4, 5, 9, 10, 11, 12]:
		for _count in range(int(counts[number])):
			values.append(number)
	return values

static func get_tile_ring_radius(tile: TileState) -> int:
	var q := tile.axial_q
	var r := tile.axial_r
	var s := -q - r
	return maxi(abs(q), maxi(abs(r), abs(s)))

static func get_outer_ring_tile_ids(board_state: BoardState) -> Array[String]:
	var tile_ids: Array[String] = []
	for tile_id in board_state.get_tile_ids():
		var tile: TileState = board_state.get_tile(tile_id)
		if get_tile_ring_radius(tile) == 4:
			tile_ids.append(tile_id)
	return tile_ids

static func get_spiral_tile_order(board_state: BoardState, starting_outer_tile_id: String) -> Array[String]:
	var order: Array[String] = []
	var reference_tile: TileState = board_state.get_tile(starting_outer_tile_id)
	var reference_angle := _get_tile_angle(reference_tile)
	for radius in range(4, -1, -1):
		var ring_tiles_with_angles: Array[Dictionary] = []
		for tile_id in board_state.get_tile_ids():
			var tile: TileState = board_state.get_tile(tile_id)
			if get_tile_ring_radius(tile) == radius:
				ring_tiles_with_angles.append({
					"tile_id": tile_id,
					"angle": _get_tile_angle(tile),
				})
		var ring_tile_ids := _sort_ring_tiles_by_angle(ring_tiles_with_angles)
		if ring_tile_ids.is_empty():
			continue
		var start_index := 0
		var best_distance := INF
		for ring_index in range(ring_tile_ids.size()):
			var angle_distance := absf(_normalize_angle(_get_tile_angle(board_state.get_tile(ring_tile_ids[ring_index])) - reference_angle))
			if angle_distance < best_distance:
				best_distance = angle_distance
				start_index = ring_index
		for offset in range(ring_tile_ids.size()):
			order.append(ring_tile_ids[(start_index + offset) % ring_tile_ids.size()])
	return order

static func get_valid_setup_vertices(match_state: MatchState, _player_id: String) -> Array[String]:
	var valid_vertex_ids: Array[String] = []
	for vertex_id in match_state.board_state.get_vertex_ids():
		if not is_vertex_open(match_state.board_state, vertex_id):
			continue
		if not is_vertex_spacing_valid(match_state, vertex_id):
			continue
		valid_vertex_ids.append(vertex_id)
	return valid_vertex_ids

static func is_vertex_open(board_state: BoardState, vertex_id: String) -> bool:
	var vertex: VertexState = board_state.get_vertex(vertex_id)
	if vertex == null:
		return false
	return vertex.occupant_building_id == "" and vertex.landmark_type != "ruin"

static func is_vertex_spacing_valid(match_state: MatchState, vertex_id: String, min_distance: int = 2) -> bool:
	for blocked_vertex_id in get_blocked_vertex_ids(match_state):
		var distance := BoardGraphUtilities.distance_in_number_of_paths(match_state.board_state, vertex_id, blocked_vertex_id)
		if distance >= 0 and distance < min_distance:
			return false
	return true

static func get_blocked_vertex_ids(match_state: MatchState) -> Array[String]:
	var blocked: Array[String] = []
	for ruin_id in match_state.board_state.get_ruin_ids():
		var ruin: RuinState = match_state.board_state.get_ruin(ruin_id)
		if ruin and ruin.vertex_id != "":
			blocked.append(ruin.vertex_id)
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for fortress_id in player_state.fortresses.keys():
			var fortress: FortressState = player_state.fortresses[fortress_id]
			if fortress.vertex_id != "":
				blocked.append(fortress.vertex_id)
	return blocked

static func get_resource_types_for_vertex(board_state: BoardState, vertex_id: String) -> Array[String]:
	var vertex: VertexState = board_state.get_vertex(vertex_id)
	var resource_ids: Array[String] = []
	var seen: Dictionary = {}
	if vertex == null:
		return resource_ids
	for tile_id in vertex.tile_ids:
		var tile: TileState = board_state.get_tile(tile_id)
		var resource_id: String = BASIC_RESOURCE_BY_TERRAIN.get(tile.terrain_type, "")
		if resource_id != "" and not seen.has(resource_id):
			seen[resource_id] = true
			resource_ids.append(resource_id)
	return resource_ids

static func _get_tile_angle(tile: TileState) -> float:
	return atan2(float(tile.axial_r), float(tile.axial_q) + float(tile.axial_r) / 2.0)

static func _normalize_angle(angle: float) -> float:
	while angle < -PI:
		angle += TAU
	while angle > PI:
		angle -= TAU
	return angle

static func _sort_ring_tiles_by_angle(ring_tiles_with_angles: Array[Dictionary]) -> Array[String]:
	var sorted_tiles := ring_tiles_with_angles.duplicate(true)
	for index in range(1, sorted_tiles.size()):
		var current_entry: Dictionary = sorted_tiles[index]
		var compare_index := index - 1
		while compare_index >= 0 and float(sorted_tiles[compare_index]["angle"]) > float(current_entry["angle"]):
			sorted_tiles[compare_index + 1] = sorted_tiles[compare_index]
			compare_index -= 1
		sorted_tiles[compare_index + 1] = current_entry
	var tile_ids: Array[String] = []
	for entry in sorted_tiles:
		tile_ids.append(String(entry["tile_id"]))
	return tile_ids
