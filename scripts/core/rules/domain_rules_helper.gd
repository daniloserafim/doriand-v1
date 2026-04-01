extends RefCounted
class_name DomainRulesHelper

const STRUCTURE_COSTS := {
	"wall": {"PE": 1, "BA": 1, "SR": 1},
	"bridge": {"PE": 2, "BA": 2, "SR": 3},
	"guard_post": {"BA": 1, "MA": 1, "SR": 1},
	"camp": {"AL": 1, "AG": 1, "MA": 1, "SR": 1},
	"tower": {"PE": 2, "BA": 2, "CR": 1, "SR": 3},
	"castle": {"PE": 2, "CR": 2, "MA": 2, "BA": 1, "AG": 1, "SR": 5},
}

const STRUCTURE_DEFENSE := {
	"wall": 25,
	"bridge": 30,
	"guard_post": 20,
	"camp": 15,
	"tower": 35,
	"castle": 50,
}

const STRUCTURE_LIMITS := {
	"wall": 20,
	"bridge": 5,
	"guard_post": 3,
	"fortress": 4,
}

const FORTRESS_TYPES := {"camp": true, "tower": true, "castle": true}
const EDGE_STRUCTURE_TYPES := {"wall": true, "bridge": true}
const VERTEX_STRUCTURE_TYPES := {"guard_post": true, "camp": true, "tower": true, "castle": true}

static func get_structure_cost(structure_type: String) -> Dictionary:
	return Dictionary(STRUCTURE_COSTS.get(structure_type, {})).duplicate(true)

static func get_structure_defense(structure_type: String) -> int:
	return int(STRUCTURE_DEFENSE.get(structure_type, 0))

static func is_fortress_type(structure_type: String) -> bool:
	return FORTRESS_TYPES.has(structure_type)

static func is_edge_structure_type(structure_type: String) -> bool:
	return EDGE_STRUCTURE_TYPES.has(structure_type)

static func is_vertex_structure_type(structure_type: String) -> bool:
	return VERTEX_STRUCTURE_TYPES.has(structure_type)

static func get_player_guard_post_count(player_state: PlayerState) -> int:
	var count := 0
	for building_id in player_state.buildings.keys():
		var building: BuildingState = player_state.buildings[building_id]
		if building.building_type == "guard_post":
			count += 1
	return count

static func get_player_edge_structure_count(player_state: PlayerState, structure_type: String) -> int:
	var count := 0
	for building_id in player_state.buildings.keys():
		var building: BuildingState = player_state.buildings[building_id]
		if building.building_type == structure_type:
			count += 1
	return count

static func can_add_structure_of_type(player_state: PlayerState, structure_type: String) -> bool:
	match structure_type:
		"wall", "bridge":
			return get_player_edge_structure_count(player_state, structure_type) < int(STRUCTURE_LIMITS.get(structure_type, 0))
		"guard_post":
			return get_player_guard_post_count(player_state) < int(STRUCTURE_LIMITS.get("guard_post", 0))
		"camp", "tower", "castle":
			return player_state.fortresses.size() < int(STRUCTURE_LIMITS.get("fortress", 0))
		_:
			return false

static func get_structure_limit_key(structure_type: String) -> String:
	if is_fortress_type(structure_type):
		return "fortress"
	return structure_type

static func get_structure_limit(structure_type: String) -> int:
	return int(STRUCTURE_LIMITS.get(get_structure_limit_key(structure_type), 0))

static func get_structure_reference_at_vertex(match_state: MatchState, vertex_id: String) -> Dictionary:
	var vertex: VertexState = match_state.board_state.get_vertex(vertex_id)
	if vertex == null or vertex.occupant_building_id == "":
		return {}
	var structure_id := vertex.occupant_building_id
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.fortresses.has(structure_id):
			var fortress: FortressState = player_state.fortresses[structure_id]
			return {
				"id": structure_id,
				"owner_player_id": player_id,
				"kind": "fortress",
				"type": fortress.fortress_type,
				"vertex_id": fortress.vertex_id,
				"data": fortress,
			}
		if player_state.buildings.has(structure_id):
			var building: BuildingState = player_state.buildings[structure_id]
			return {
				"id": structure_id,
				"owner_player_id": player_id,
				"kind": "building",
				"type": building.building_type,
				"vertex_id": building.vertex_id,
				"data": building,
			}
	return {}

static func get_structure_reference_at_edge(match_state: MatchState, edge_id: String) -> Dictionary:
	var edge: EdgeState = match_state.board_state.get_edge(edge_id)
	if edge == null or edge.occupant_building_id == "":
		return {}
	var structure_id := edge.occupant_building_id
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.buildings.has(structure_id):
			var building: BuildingState = player_state.buildings[structure_id]
			return {
				"id": structure_id,
				"owner_player_id": player_id,
				"kind": "building",
				"type": building.building_type,
				"edge_id": building.edge_id,
				"data": building,
			}
	return {}

static func get_owned_source_vertex_ids(match_state: MatchState, player_id: String) -> Array[String]:
	var vertex_ids: Array[String] = []
	var player_state: PlayerState = match_state.get_player_state(player_id)
	for fortress_id in player_state.fortresses.keys():
		var fortress: FortressState = player_state.fortresses[fortress_id]
		vertex_ids.append(fortress.vertex_id)
	for building_id in player_state.buildings.keys():
		var building: BuildingState = player_state.buildings[building_id]
		if building.vertex_id != "":
			vertex_ids.append(building.vertex_id)
	vertex_ids.sort()
	return vertex_ids

static func get_edge_between_vertices(board_state: BoardState, vertex_a_id: String, vertex_b_id: String) -> String:
	var vertex: VertexState = board_state.get_vertex(vertex_a_id)
	if vertex == null:
		return ""
	for edge_id in vertex.adjacent_edge_ids:
		var edge: EdgeState = board_state.get_edge(edge_id)
		if edge == null:
			continue
		var edge_vertices := edge.get_vertex_ids()
		if edge_vertices.has(vertex_a_id) and edge_vertices.has(vertex_b_id):
			return edge_id
	return ""

static func is_water_water_edge(match_state: MatchState, edge_id: String) -> bool:
	var edge: EdgeState = match_state.board_state.get_edge(edge_id)
	if edge == null or edge.tile_ids.size() != 2:
		return false
	for tile_id in edge.tile_ids:
		var tile: TileState = match_state.board_state.get_tile(tile_id)
		if tile == null or tile.terrain_type != "water":
			return false
	return true

static func analyze_route(
	match_state: MatchState,
	acting_player_id: String,
	source_vertex_id: String,
	route_vertex_ids: Array[String]
) -> Dictionary:
	var normalized_route := route_vertex_ids.duplicate()
	if normalized_route.is_empty():
		normalized_route = [source_vertex_id]
	if normalized_route[0] != source_vertex_id:
		return {
			"ok": false,
			"code": "route_must_start_at_source",
			"message": "The expedition route must start at the chosen source vertex.",
		}
	var source_structure := get_structure_reference_at_vertex(match_state, source_vertex_id)
	if source_structure.is_empty() or String(source_structure.get("owner_player_id", "")) != acting_player_id:
		return {
			"ok": false,
			"code": "invalid_source_vertex",
			"message": "The expedition source must contain one of the player's structures.",
		}
	var traversed_edge_ids: Array[String] = []
	var permission_owner_lookup: Dictionary = {}
	var toll_guard_post_ids: Array[String] = []
	var seen_toll_guard_posts: Dictionary = {}
	var al_cost := 0
	var ou_toll := 0
	for route_index in range(normalized_route.size() - 1):
		var from_vertex_id: String = normalized_route[route_index]
		var to_vertex_id: String = normalized_route[route_index + 1]
		var edge_id := get_edge_between_vertices(match_state.board_state, from_vertex_id, to_vertex_id)
		if edge_id == "":
			return {
				"ok": false,
				"code": "route_not_contiguous",
				"message": "Each expedition step must follow a single adjacent path edge.",
			}
		traversed_edge_ids.append(edge_id)
		var edge_structure := get_structure_reference_at_edge(match_state, edge_id)
		if edge_structure.is_empty():
			if is_water_water_edge(match_state, edge_id):
				return {
					"ok": false,
					"code": "bridge_required",
					"message": "Water-to-water crossings require a bridge.",
				}
			al_cost += 1
		else:
			var edge_owner_id := String(edge_structure.get("owner_player_id", ""))
			var edge_type := String(edge_structure.get("type", ""))
			if edge_type == "wall" and edge_owner_id != acting_player_id:
				return {
					"ok": false,
					"code": "enemy_wall_blocks_route",
					"message": "Enemy walls block expeditions.",
				}
			if edge_type == "bridge" and edge_owner_id != acting_player_id:
				permission_owner_lookup[edge_owner_id] = true
		var vertex_structure := get_structure_reference_at_vertex(match_state, to_vertex_id)
		if not vertex_structure.is_empty():
			if String(vertex_structure.get("type", "")) == "guard_post" and String(vertex_structure.get("owner_player_id", "")) != acting_player_id:
				var guard_post_id := String(vertex_structure.get("id", ""))
				if not seen_toll_guard_posts.has(guard_post_id):
					seen_toll_guard_posts[guard_post_id] = true
					toll_guard_post_ids.append(guard_post_id)
					ou_toll += 1
	var permission_owner_ids: Array[String] = []
	for owner_id in permission_owner_lookup.keys():
		permission_owner_ids.append(String(owner_id))
	permission_owner_ids.sort()
	return {
		"ok": true,
		"source_vertex_id": source_vertex_id,
		"route_vertex_ids": normalized_route.duplicate(),
		"route_edge_ids": traversed_edge_ids,
		"destination_vertex_id": String(normalized_route[normalized_route.size() - 1]),
		"costs": {"AL": al_cost, "OU": ou_toll},
		"toll_guard_post_ids": toll_guard_post_ids.duplicate(),
		"permission_owner_ids": permission_owner_ids,
		"permission_required": not permission_owner_ids.is_empty(),
	}

static func can_pay_cost(player_state: PlayerState, cost: Dictionary) -> bool:
	for resource_id in cost.keys():
		var normalized_id := String(resource_id)
		var amount := int(cost[resource_id])
		if normalized_id == "AL":
			var available_food := int(player_state.resource_state.amounts.get("AL", 0))
			available_food += int(player_state.resource_state.amounts.get("AG", 0))
			available_food += int(player_state.resource_state.amounts.get("BA", 0))
			if available_food < amount:
				return false
		elif int(player_state.resource_state.amounts.get(normalized_id, 0)) < amount:
			return false
	return true

static func pay_cost(player_state: PlayerState, cost: Dictionary) -> void:
	for resource_id in cost.keys():
		var normalized_id := String(resource_id)
		var amount := int(cost[resource_id])
		if normalized_id == "AL":
			var remaining: int = amount
			var spend_from_al: int = mini(remaining, int(player_state.resource_state.amounts.get("AL", 0)))
			player_state.resource_state.amounts["AL"] = int(player_state.resource_state.amounts.get("AL", 0)) - spend_from_al
			remaining -= spend_from_al
			for fallback_id in ["AG", "BA"]:
				if remaining <= 0:
					break
				var spend_amount: int = mini(remaining, int(player_state.resource_state.amounts.get(fallback_id, 0)))
				player_state.resource_state.amounts[fallback_id] = int(player_state.resource_state.amounts.get(fallback_id, 0)) - spend_amount
				remaining -= spend_amount
		else:
			player_state.resource_state.amounts[normalized_id] = int(player_state.resource_state.amounts.get(normalized_id, 0)) - amount

static func add_costs(first_cost: Dictionary, second_cost: Dictionary) -> Dictionary:
	var combined := first_cost.duplicate(true)
	for resource_id in second_cost.keys():
		combined[String(resource_id)] = int(combined.get(String(resource_id), 0)) + int(second_cost[resource_id])
	return combined

static func get_vertex_spacing_blockers(match_state: MatchState, ignored_vertex_id: String = "") -> Array[String]:
	var blocked: Array[String] = []
	for ruin_id in match_state.board_state.get_ruin_ids():
		var ruin: RuinState = match_state.board_state.get_ruin(ruin_id)
		if ruin != null and ruin.vertex_id != "" and ruin.vertex_id != ignored_vertex_id:
			blocked.append(ruin.vertex_id)
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for fortress_id in player_state.fortresses.keys():
			var fortress: FortressState = player_state.fortresses[fortress_id]
			if fortress.vertex_id != "" and fortress.vertex_id != ignored_vertex_id:
				blocked.append(fortress.vertex_id)
		for building_id in player_state.buildings.keys():
			var building: BuildingState = player_state.buildings[building_id]
			if building.building_type == "guard_post" and building.vertex_id != "" and building.vertex_id != ignored_vertex_id:
				blocked.append(building.vertex_id)
	return blocked

static func is_vertex_spacing_valid(match_state: MatchState, vertex_id: String, ignored_vertex_id: String = "", min_distance: int = 2) -> bool:
	for blocked_vertex_id in get_vertex_spacing_blockers(match_state, ignored_vertex_id):
		var distance := BoardGraphUtilities.distance_in_number_of_paths(match_state.board_state, vertex_id, blocked_vertex_id)
		if distance >= 0 and distance < min_distance:
			return false
	return true

static func get_reachable_vertices_through_owned_edges(match_state: MatchState, player_id: String, source_vertex_id: String) -> Dictionary:
	var visited: Dictionary = {}
	var source_structure := get_structure_reference_at_vertex(match_state, source_vertex_id)
	if source_structure.is_empty() or String(source_structure.get("owner_player_id", "")) != player_id:
		return visited
	var frontier: Array[String] = [source_vertex_id]
	visited[source_vertex_id] = true
	while not frontier.is_empty():
		var current_id: String = frontier.pop_front()
		var current_vertex: VertexState = match_state.board_state.get_vertex(current_id)
		for edge_id in current_vertex.adjacent_edge_ids:
			var edge_structure := get_structure_reference_at_edge(match_state, edge_id)
			if edge_structure.is_empty() or String(edge_structure.get("owner_player_id", "")) != player_id:
				continue
			var edge: EdgeState = match_state.board_state.get_edge(edge_id)
			for neighbor_vertex_id in edge.get_vertex_ids():
				if not visited.has(neighbor_vertex_id):
					visited[neighbor_vertex_id] = true
					frontier.append(neighbor_vertex_id)
	return visited

static func is_target_connected_through_owned_structures(
	match_state: MatchState,
	player_id: String,
	source_vertex_id: String,
	target_kind: String,
	target_id: String
) -> bool:
	var reachable_vertices := get_reachable_vertices_through_owned_edges(match_state, player_id, source_vertex_id)
	if reachable_vertices.is_empty():
		return false
	for vertex_id in get_target_access_vertices(match_state, target_kind, target_id):
		if reachable_vertices.has(vertex_id):
			return true
	return false

static func get_target_access_vertices(match_state: MatchState, target_kind: String, target_id: String) -> Array[String]:
	match target_kind:
		"vertex":
			return [target_id]
		"edge":
			var edge: EdgeState = match_state.board_state.get_edge(target_id)
			return [] if edge == null else edge.get_vertex_ids()
		_:
			return []

static func collect_guard_post_tolls(match_state: MatchState, player_id: String) -> Dictionary:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var collected := 0
	var collected_guard_post_ids: Array[String] = []
	for building_id in player_state.buildings.keys():
		var building: BuildingState = player_state.buildings[building_id]
		if building.building_type != "guard_post" or building.stored_toll_ou <= 0:
			continue
		collected += building.stored_toll_ou
		collected_guard_post_ids.append(building_id)
		building.stored_toll_ou = 0
	player_state.resource_state.amounts["OU"] = int(player_state.resource_state.amounts.get("OU", 0)) + collected
	return {"collected_ou": collected, "guard_post_ids": collected_guard_post_ids}

static func get_boundary_vertex_lookup(board_state: BoardState) -> Dictionary:
	var lookup: Dictionary = {}
	for edge_id in board_state.get_edge_ids():
		var edge: EdgeState = board_state.get_edge(edge_id)
		if edge.tile_ids.size() > 1:
			continue
		for vertex_id in edge.get_vertex_ids():
			lookup[vertex_id] = true
	return lookup

static func detect_player_sieges(match_state: MatchState, player_id: String, extra_barrier_edge_ids: Array[String] = []) -> Array[Dictionary]:
	var barrier_lookup: Dictionary = {}
	for building_id in match_state.get_player_state(player_id).buildings.keys():
		var building: BuildingState = match_state.get_player_state(player_id).buildings[building_id]
		if building.edge_id != "" and ["wall", "bridge"].has(building.building_type):
			barrier_lookup[building.edge_id] = true
	for edge_id in extra_barrier_edge_ids:
		barrier_lookup[String(edge_id)] = true
	var boundary_lookup := get_boundary_vertex_lookup(match_state.board_state)
	var regions := BoardGraphUtilities.detect_enclosed_vertex_regions(
		match_state.board_state,
		func(edge_id: String) -> bool:
			return not barrier_lookup.has(edge_id),
		func(vertex_id: String) -> bool:
			return boundary_lookup.has(vertex_id)
	)
	var sieges: Array[Dictionary] = []
	for region in regions:
		var region_vertex_lookup: Dictionary = {}
		for vertex_id in Array(region.get("vertex_ids", [])):
			region_vertex_lookup[String(vertex_id)] = true
		var enclosed_tile_ids: Array[String] = []
		for tile_id in match_state.board_state.get_tile_ids():
			var tile: TileState = match_state.board_state.get_tile(tile_id)
			var enclosed := true
			for vertex_id in tile.vertex_ids:
				if not region_vertex_lookup.has(vertex_id):
					enclosed = false
					break
			if enclosed:
				enclosed_tile_ids.append(tile_id)
		if enclosed_tile_ids.is_empty():
			continue
		sieges.append({
			"player_id": player_id,
			"vertex_ids": Array(region.get("vertex_ids", [])).duplicate(),
			"tile_ids": enclosed_tile_ids,
			"size": enclosed_tile_ids.size(),
		})
	return sieges

static func get_largest_siege_size(match_state: MatchState, player_id: String) -> int:
	var best := 0
	for siege in detect_player_sieges(match_state, player_id):
		best = max(best, int(siege.get("size", 0)))
	return best

static func preview_suppression_for_edge(match_state: MatchState, player_id: String, edge_id: String) -> Dictionary:
	var sieges := detect_player_sieges(match_state, player_id, [edge_id])
	var captured_ids: Array[String] = []
	for siege in sieges:
		for entry in get_enemy_structure_targets_in_region(match_state, player_id, siege):
			captured_ids.append(String(entry.get("id", "")))
	return {
		"largest_siege_size": _largest_siege_size_from_list(sieges),
		"captured_structure_ids": captured_ids,
		"sieges": sieges,
	}

static func get_enemy_structure_targets_in_region(match_state: MatchState, conqueror_player_id: String, siege: Dictionary) -> Array[Dictionary]:
	var region_vertex_lookup: Dictionary = {}
	for vertex_id in Array(siege.get("vertex_ids", [])):
		region_vertex_lookup[String(vertex_id)] = true
	var targets: Array[Dictionary] = []
	for player_id in match_state.get_player_ids():
		if player_id == conqueror_player_id:
			continue
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for fortress_id in player_state.fortresses.keys():
			var fortress: FortressState = player_state.fortresses[fortress_id]
			if region_vertex_lookup.has(fortress.vertex_id):
				targets.append({"id": fortress_id, "owner_player_id": player_id, "kind": "fortress"})
		for building_id in player_state.buildings.keys():
			var building: BuildingState = player_state.buildings[building_id]
			if building.vertex_id != "" and region_vertex_lookup.has(building.vertex_id):
				targets.append({"id": building_id, "owner_player_id": player_id, "kind": "building"})
				continue
			if building.edge_id != "":
				var edge: EdgeState = match_state.board_state.get_edge(building.edge_id)
				if edge != null:
					var edge_inside := true
					for edge_vertex_id in edge.get_vertex_ids():
						if not region_vertex_lookup.has(edge_vertex_id):
							edge_inside = false
							break
					if edge_inside:
						targets.append({"id": building_id, "owner_player_id": player_id, "kind": "building"})
	return targets

static func apply_tactical_suppression(match_state: MatchState, conqueror_player_id: String) -> Dictionary:
	var sieges := detect_player_sieges(match_state, conqueror_player_id)
	var captured: Array[String] = []
	var destroyed: Array[String] = []
	var captured_fortress_ids: Array[String] = []
	var destroyed_fortress_ids: Array[String] = []
	var transferred_relic_ids: Array[String] = []
	var detail_lines: Array[String] = []
	var toll_ou_gained := 0
	for siege in sieges:
		for target in get_enemy_structure_targets_in_region(match_state, conqueror_player_id, siege):
			var outcome := apply_frame_takeover(match_state, conqueror_player_id, String(target.get("owner_player_id", "")), String(target.get("kind", "")), String(target.get("id", "")), false)
			for captured_id in Array(outcome.get("captured_ids", [])):
				captured.append(String(captured_id))
			for destroyed_id in Array(outcome.get("destroyed_ids", [])):
				destroyed.append(String(destroyed_id))
			for fortress_id in Array(outcome.get("captured_fortress_ids", [])):
				captured_fortress_ids.append(String(fortress_id))
			for fortress_id in Array(outcome.get("destroyed_fortress_ids", [])):
				destroyed_fortress_ids.append(String(fortress_id))
			for relic_id in Array(outcome.get("transferred_relic_ids", [])):
				transferred_relic_ids.append(String(relic_id))
			for detail_line in Array(outcome.get("detail_lines", [])):
				detail_lines.append(String(detail_line))
			toll_ou_gained += int(outcome.get("toll_ou_gained", 0))
	return {
		"captured_ids": captured,
		"destroyed_ids": destroyed,
		"captured_fortress_ids": captured_fortress_ids,
		"destroyed_fortress_ids": destroyed_fortress_ids,
		"transferred_relic_ids": transferred_relic_ids,
		"detail_lines": detail_lines,
		"largest_siege_size": _largest_siege_size_from_list(sieges),
		"toll_ou_gained": toll_ou_gained,
		"sieges": sieges,
	}

static func apply_frame_takeover(
	match_state: MatchState,
	conqueror_player_id: String,
	loser_player_id: String,
	target_kind: String,
	target_id: String,
	allow_ruin_camp: bool
) -> Dictionary:
	var detail_lines: Array[String] = []
	var captured_ids: Array[String] = []
	var destroyed_ids: Array[String] = []
	var captured_fortress_ids: Array[String] = []
	var destroyed_fortress_ids: Array[String] = []
	var transferred_relic_ids: Array[String] = []
	var toll_ou_gained := 0
	var conqueror_state: PlayerState = match_state.get_player_state(conqueror_player_id)
	var loser_state: PlayerState = match_state.get_player_state(loser_player_id)
	if target_kind == "building" and loser_state != null and loser_state.buildings.has(target_id):
		var building: BuildingState = loser_state.buildings[target_id]
		if building.building_type == "wall":
			_remove_building(match_state, loser_state, building)
			destroyed_ids.append(target_id)
			detail_lines.append("Suppression destroyed wall %s." % target_id)
		else:
			if building.building_type == "guard_post" and building.stored_toll_ou > 0:
				conqueror_state.resource_state.amounts["OU"] = int(conqueror_state.resource_state.amounts.get("OU", 0)) + building.stored_toll_ou
				toll_ou_gained += building.stored_toll_ou
				detail_lines.append("%s gained %d OU from captured guard post %s." % [conqueror_player_id, building.stored_toll_ou, target_id])
				building.stored_toll_ou = 0
			if can_add_structure_of_type(conqueror_state, building.building_type):
				loser_state.buildings.erase(target_id)
				building.owner_player_id = conqueror_player_id
				conqueror_state.buildings[target_id] = building
				captured_ids.append(target_id)
				detail_lines.append("%s took control of %s." % [conqueror_player_id, target_id])
			else:
				_remove_building(match_state, loser_state, building)
				destroyed_ids.append(target_id)
				detail_lines.append("Captured %s was destroyed because %s would exceed the %s limit." % [target_id, conqueror_player_id, building.building_type])
	elif target_kind == "fortress" and loser_state != null and loser_state.fortresses.has(target_id):
		var fortress: FortressState = loser_state.fortresses[target_id]
		var hosted_relic_ids := _extract_hosted_relic_ids(loser_state, fortress.fortress_id)
		for relic_id in hosted_relic_ids:
			transferred_relic_ids.append(relic_id)
		if conqueror_state.fortresses.size() < int(STRUCTURE_LIMITS.get("fortress", 0)):
			loser_state.fortresses.erase(target_id)
			fortress.owner_player_id = conqueror_player_id
			conqueror_state.fortresses[target_id] = fortress
			captured_ids.append(target_id)
			captured_fortress_ids.append(target_id)
			_transfer_hosted_relics(conqueror_state, fortress, hosted_relic_ids)
			detail_lines.append("%s took control of fortress %s (%s)." % [conqueror_player_id, target_id, fortress.fortress_type])
		else:
			_remove_fortress(match_state, loser_state, fortress)
			destroyed_ids.append(target_id)
			destroyed_fortress_ids.append(target_id)
			for relic_id in hosted_relic_ids:
				if not conqueror_state.relic_state.inactive_relic_ids.has(relic_id):
					conqueror_state.relic_state.inactive_relic_ids.append(relic_id)
			detail_lines.append("Captured fortress %s was destroyed because %s is already at the fortress cap." % [target_id, conqueror_player_id])
	elif target_kind == "ruin" and allow_ruin_camp:
		var ruin: RuinState = match_state.board_state.get_ruin(target_id)
		if ruin != null and can_add_structure_of_type(conqueror_state, "camp"):
			var fortress := FortressState.new()
			fortress.fortress_id = "%s_fortress_%d" % [conqueror_player_id, conqueror_state.fortresses.size() + 1]
			fortress.owner_player_id = conqueror_player_id
			fortress.vertex_id = ruin.vertex_id
			fortress.fortress_type = "camp"
			fortress.defense_value = get_structure_defense("camp")
			MatchRulesHelper.configure_default_production_choices(match_state, fortress)
			conqueror_state.fortresses[fortress.fortress_id] = fortress
			var vertex: VertexState = match_state.board_state.get_vertex(ruin.vertex_id)
			vertex.occupant_building_id = fortress.fortress_id
			captured_ids.append(fortress.fortress_id)
			detail_lines.append("%s placed a free camp on ruin %s after takeover." % [conqueror_player_id, target_id])
	return {
		"captured_ids": captured_ids,
		"destroyed_ids": destroyed_ids,
		"captured_fortress_ids": captured_fortress_ids,
		"destroyed_fortress_ids": destroyed_fortress_ids,
		"transferred_relic_ids": transferred_relic_ids,
		"detail_lines": detail_lines,
		"toll_ou_gained": toll_ou_gained,
	}

static func _extract_hosted_relic_ids(player_state: PlayerState, fortress_id: String) -> Array[String]:
	var hosted_relic_ids: Array[String] = []
	for relic_id in player_state.relic_state.host_fortress_by_relic_id.keys():
		if String(player_state.relic_state.host_fortress_by_relic_id[relic_id]) == fortress_id:
			hosted_relic_ids.append(String(relic_id))
	for relic_id in hosted_relic_ids:
		player_state.relic_state.host_fortress_by_relic_id.erase(relic_id)
		player_state.relic_state.relic_ids.erase(relic_id)
	if player_state.relic_state.equipped_fortress_id == fortress_id:
		player_state.relic_state.equipped_fortress_id = ""
	return hosted_relic_ids

static func _transfer_hosted_relics(player_state: PlayerState, fortress: FortressState, relic_ids: Array[String]) -> void:
	if relic_ids.is_empty():
		fortress.has_relic = false
		return
	fortress.has_relic = true
	for relic_id in relic_ids:
		if not player_state.relic_state.relic_ids.has(relic_id):
			player_state.relic_state.relic_ids.append(relic_id)
		player_state.relic_state.host_fortress_by_relic_id[relic_id] = fortress.fortress_id
	player_state.relic_state.equipped_fortress_id = fortress.fortress_id

static func _remove_building(match_state: MatchState, owner_state: PlayerState, building: BuildingState) -> void:
	if building.vertex_id != "":
		var vertex: VertexState = match_state.board_state.get_vertex(building.vertex_id)
		if vertex != null and vertex.occupant_building_id == building.building_id:
			vertex.occupant_building_id = ""
	if building.edge_id != "":
		var edge: EdgeState = match_state.board_state.get_edge(building.edge_id)
		if edge != null and edge.occupant_building_id == building.building_id:
			edge.occupant_building_id = ""
	owner_state.buildings.erase(building.building_id)
	building.destroyed = true

static func _remove_fortress(match_state: MatchState, owner_state: PlayerState, fortress: FortressState) -> void:
	var vertex: VertexState = match_state.board_state.get_vertex(fortress.vertex_id)
	if vertex != null and vertex.occupant_building_id == fortress.fortress_id:
		vertex.occupant_building_id = ""
	owner_state.fortresses.erase(fortress.fortress_id)
	fortress.destroyed = true

static func _largest_siege_size_from_list(sieges: Array[Dictionary]) -> int:
	var best := 0
	for siege in sieges:
		best = max(best, int(siege.get("size", 0)))
	return best
