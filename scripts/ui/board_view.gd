extends Control
class_name BoardView

signal vertex_selected(vertex_id: String)
signal edge_selected(edge_id: String)

const PADDING := 40.0
const VERTEX_RADIUS := 7.0

var _match_state: MatchState
var _show_marker_debug := false
var _valid_vertex_lookup: Dictionary = {}
var _valid_edge_lookup: Dictionary = {}
var _route_vertex_ids: Array[String] = []
var _route_edge_ids: Array[String] = []
var _preview_edge_ids: Array[String] = []
var _preview_vertex_ids: Array[String] = []
var _tile_centers: Dictionary = {}
var _vertex_positions: Dictionary = {}
var _edge_midpoints: Dictionary = {}
var _world_bounds := Rect2()
var _world_scale := 1.0

func set_board_context(match_state: MatchState, context: Dictionary, show_marker_debug: bool) -> void:
	_match_state = match_state
	_show_marker_debug = show_marker_debug
	_valid_vertex_lookup.clear()
	_valid_edge_lookup.clear()
	for vertex_id in Array(context.get("valid_vertex_ids", [])):
		_valid_vertex_lookup[String(vertex_id)] = true
	for edge_id in Array(context.get("valid_edge_ids", [])):
		_valid_edge_lookup[String(edge_id)] = true
	_route_vertex_ids.clear()
	for vertex_id in Array(context.get("route_vertex_ids", [])):
		_route_vertex_ids.append(String(vertex_id))
	_route_edge_ids.clear()
	for edge_id in Array(context.get("route_edge_ids", [])):
		_route_edge_ids.append(String(edge_id))
	_preview_edge_ids.clear()
	for edge_id in Array(context.get("preview_edge_ids", [])):
		_preview_edge_ids.append(String(edge_id))
	_preview_vertex_ids.clear()
	for vertex_id in Array(context.get("preview_vertex_ids", [])):
		_preview_vertex_ids.append(String(vertex_id))
	_rebuild_geometry_cache()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _match_state != null:
		_rebuild_geometry_cache()
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if _match_state == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var clicked_edge_id := _find_clicked_edge(event.position)
		if clicked_edge_id != "":
			edge_selected.emit(clicked_edge_id)
			return
		var clicked_vertex_id := _find_clicked_vertex(event.position)
		if clicked_vertex_id != "":
			vertex_selected.emit(clicked_vertex_id)

func _draw() -> void:
	if _match_state == null:
		return
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	for tile_id in _match_state.board_state.get_tile_ids():
		var tile: TileState = _match_state.board_state.get_tile(tile_id)
		var polygon := _get_tile_polygon(tile)
		draw_colored_polygon(polygon, _get_tile_color(tile))
		for edge_index in range(polygon.size()):
			draw_line(polygon[edge_index], polygon[(edge_index + 1) % polygon.size()], Color(0.15, 0.15, 0.18), 2.0)
		var center := _world_to_screen(_tile_centers[tile_id])
		draw_string(font, center + Vector2(-20, -6), _terrain_short_label(tile), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)
		if tile.tile_id == _match_state.stage_state.totem_tile_id:
			draw_circle(center + Vector2(28, -18), 12.0, Color("f0b43a"))
			draw_string(font, center + Vector2(22, -12), "T", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.15, 0.12, 0.05))
		if tile.tile_id == _match_state.stage_state.storm_tile_id:
			draw_circle(center + Vector2(28, 18), 12.0, Color("6086b7"))
			draw_string(font, center + Vector2(22, 24), "S", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)
		if _show_marker_debug:
			draw_string(font, center + Vector2(-24, 10), "%s/%d" % [tile.marker_back_id, tile.marker_front_value], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size - 2, Color(0.08, 0.08, 0.08))
	for edge_id in _match_state.board_state.get_edge_ids():
		_draw_edge(edge_id)
	for ruin_id in _match_state.board_state.get_ruin_ids():
		var ruin: RuinState = _match_state.board_state.get_ruin(ruin_id)
		var ruin_position := _world_to_screen(_vertex_positions[ruin.vertex_id])
		draw_circle(ruin_position, VERTEX_RADIUS + 4.0, Color(0.1, 0.1, 0.1))
		draw_circle(ruin_position, VERTEX_RADIUS + 1.0, Color(0.72, 0.62, 0.34))
	for player_id in _match_state.get_player_ids():
		_draw_player_structures(player_id)
	for vertex_id in _match_state.board_state.get_vertex_ids():
		var screen_position := _world_to_screen(_vertex_positions[vertex_id])
		var is_valid := _valid_vertex_lookup.has(vertex_id)
		var preview := _preview_vertex_ids.has(vertex_id)
		draw_circle(screen_position, VERTEX_RADIUS, Color(0.2, 0.22, 0.24, 0.75))
		if is_valid:
			draw_arc(screen_position, VERTEX_RADIUS + 6.0, 0.0, TAU, 18, Color(0.15, 0.85, 0.45), 3.0)
		elif preview:
			draw_arc(screen_position, VERTEX_RADIUS + 6.0, 0.0, TAU, 18, Color(0.95, 0.78, 0.25), 3.0)
		if _route_vertex_ids.has(vertex_id):
			draw_circle(screen_position, VERTEX_RADIUS + 8.0, Color(0.93, 0.93, 0.25, 0.18))

func _draw_edge(edge_id: String) -> void:
	var edge: EdgeState = _match_state.board_state.get_edge(edge_id)
	var a := _world_to_screen(_vertex_positions[edge.vertex_a_id])
	var b := _world_to_screen(_vertex_positions[edge.vertex_b_id])
	var base_color := Color(0.18, 0.18, 0.2)
	var width := 4.0
	if _route_edge_ids.has(edge_id):
		draw_line(a, b, Color(0.96, 0.9, 0.25), 10.0)
	if _preview_edge_ids.has(edge_id):
		draw_line(a, b, Color(0.93, 0.62, 0.22, 0.55), 10.0)
	if _valid_edge_lookup.has(edge_id):
		draw_line(a, b, Color(0.15, 0.85, 0.45, 0.35), 10.0)
	var edge_structure := DomainRulesHelper.get_structure_reference_at_edge(_match_state, edge_id)
	if not edge_structure.is_empty():
		var structure_type := String(edge_structure.get("type", ""))
		base_color = _get_player_color(String(edge_structure.get("owner_player_id", "")))
		width = 8.0 if structure_type == "bridge" else 6.0
		if structure_type == "bridge":
			draw_line(a, b, Color(0.93, 0.93, 0.93), width + 4.0)
	draw_line(a, b, base_color, width)

func _draw_player_structures(player_id: String) -> void:
	var player_state: PlayerState = _match_state.get_player_state(player_id)
	for fortress_id in player_state.fortresses.keys():
		var fortress: FortressState = player_state.fortresses[fortress_id]
		var screen_position := _world_to_screen(_vertex_positions[fortress.vertex_id])
		var fortress_color := _get_player_color(player_id)
		draw_circle(screen_position, VERTEX_RADIUS + 5.0, fortress_color)
		draw_circle(screen_position, VERTEX_RADIUS + 2.0, Color.WHITE if fortress.has_relic else Color(0.2, 0.2, 0.2))
		var label := "C"
		if fortress.fortress_type == "tower":
			label = "T"
		elif fortress.fortress_type == "castle":
			label = "K"
		draw_string(get_theme_default_font(), screen_position + Vector2(-4, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, get_theme_default_font_size() - 1, Color.BLACK)
	for building_id in player_state.buildings.keys():
		var building: BuildingState = player_state.buildings[building_id]
		if building.vertex_id == "":
			continue
		var screen_position := _world_to_screen(_vertex_positions[building.vertex_id])
		var building_color := _get_player_color(player_id)
		draw_circle(screen_position, VERTEX_RADIUS + 3.0, building_color.darkened(0.2))
		draw_circle(screen_position, VERTEX_RADIUS, Color.WHITE)
		draw_string(get_theme_default_font(), screen_position + Vector2(-4, 4), "G", HORIZONTAL_ALIGNMENT_LEFT, -1.0, get_theme_default_font_size() - 1, building_color)

func _rebuild_geometry_cache() -> void:
	_tile_centers.clear()
	_vertex_positions.clear()
	_edge_midpoints.clear()
	if _match_state == null:
		return
	var min_point := Vector2(INF, INF)
	var max_point := Vector2(-INF, -INF)
	for tile_id in _match_state.board_state.get_tile_ids():
		var tile: TileState = _match_state.board_state.get_tile(tile_id)
		var center := _axial_to_world(tile.get_axial_coordinate())
		_tile_centers[tile_id] = center
		min_point = _vector_min(min_point, center - Vector2.ONE)
		max_point = _vector_max(max_point, center + Vector2.ONE)
	for vertex_id in _match_state.board_state.get_vertex_ids():
		var vertex: VertexState = _match_state.board_state.get_vertex(vertex_id)
		var components := vertex.coordinate_key.split(",")
		var point := Vector2(components[0].to_float(), components[1].to_float())
		_vertex_positions[vertex_id] = point
		min_point = _vector_min(min_point, point)
		max_point = _vector_max(max_point, point)
	for edge_id in _match_state.board_state.get_edge_ids():
		var edge: EdgeState = _match_state.board_state.get_edge(edge_id)
		_edge_midpoints[edge_id] = (_vertex_positions[edge.vertex_a_id] + _vertex_positions[edge.vertex_b_id]) / 2.0
	_world_bounds = Rect2(min_point, max_point - min_point)
	var available_size := Vector2(max(size.x - PADDING * 2.0, 1.0), max(size.y - PADDING * 2.0, 1.0))
	_world_scale = min(available_size.x / max(_world_bounds.size.x, 1.0), available_size.y / max(_world_bounds.size.y, 1.0))

func _world_to_screen(world_point: Vector2) -> Vector2:
	return (world_point - _world_bounds.position) * _world_scale + Vector2(PADDING, PADDING)

func _get_tile_polygon(tile: TileState) -> PackedVector2Array:
	var center: Vector2 = _tile_centers[tile.tile_id]
	var polygon := PackedVector2Array()
	for corner_index in range(6):
		var angle := -PI / 6.0 + (PI / 3.0 * corner_index)
		polygon.append(_world_to_screen(center + Vector2(cos(angle), sin(angle))))
	return polygon

func _find_clicked_vertex(position: Vector2) -> String:
	var clicked_vertex_id := ""
	var best_distance := INF
	var candidate_ids: Array = _valid_vertex_lookup.keys() if not _valid_vertex_lookup.is_empty() else _match_state.board_state.get_vertex_ids()
	for vertex_id_variant in candidate_ids:
		var vertex_id := String(vertex_id_variant)
		var screen_position := _world_to_screen(_vertex_positions[vertex_id])
		var distance := screen_position.distance_to(position)
		if distance <= 16.0 and distance < best_distance:
			best_distance = distance
			clicked_vertex_id = vertex_id
	return clicked_vertex_id

func _find_clicked_edge(position: Vector2) -> String:
	var clicked_edge_id := ""
	var best_distance := INF
	var candidate_ids := _valid_edge_lookup.keys() if not _valid_edge_lookup.is_empty() else []
	for edge_id_variant in candidate_ids:
		var edge_id := String(edge_id_variant)
		var edge: EdgeState = _match_state.board_state.get_edge(edge_id)
		var a := _world_to_screen(_vertex_positions[edge.vertex_a_id])
		var b := _world_to_screen(_vertex_positions[edge.vertex_b_id])
		var distance := _distance_to_segment(position, a, b)
		if distance <= 12.0 and distance < best_distance:
			best_distance = distance
			clicked_edge_id = edge_id
	return clicked_edge_id

func _terrain_short_label(tile: TileState) -> String:
	match tile.terrain_type:
		"crystal_desert":
			return "CD"
		"forest":
			return "FO"
		"snowy_mountain":
			return "SM"
		"volcanic_mountain":
			return "VM"
		"prairie":
			return "PR"
		"water":
			return "LA" if tile.water_classification == "lake" else "SE"
		_:
			return "??"

func _get_tile_color(tile: TileState) -> Color:
	match tile.terrain_type:
		"crystal_desert":
			return Color("d9c08a")
		"forest":
			return Color("4d8b57")
		"snowy_mountain":
			return Color("cfd7e2")
		"volcanic_mountain":
			return Color("a55742")
		"prairie":
			return Color("c1b96a")
		"water":
			return Color("6ca7c9") if tile.water_classification == "sea" else Color("88c7d9")
		_:
			return Color("777777")

func _get_player_color(player_id: String) -> Color:
	return Color("ce5340") if player_id == "player_1" else Color("3a66bf")

func _axial_to_world(coordinate: Vector2i) -> Vector2:
	return Vector2(
		sqrt(3.0) * (float(coordinate.x) + float(coordinate.y) / 2.0),
		1.5 * float(coordinate.y)
	)

func _vector_min(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(minf(a.x, b.x), minf(a.y, b.y))

func _vector_max(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(maxf(a.x, b.x), maxf(a.y, b.y))

func _distance_to_segment(point: Vector2, segment_a: Vector2, segment_b: Vector2) -> float:
	var segment := segment_b - segment_a
	var length_squared := segment.length_squared()
	if is_zero_approx(length_squared):
		return point.distance_to(segment_a)
	var weight := clampf((point - segment_a).dot(segment) / length_squared, 0.0, 1.0)
	var closest := segment_a + segment * weight
	return point.distance_to(closest)
