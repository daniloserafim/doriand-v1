extends RefCounted
class_name MatchRulesHelper

const RESOURCE_VISIBILITY_ORDER := [
	"AL", "AG", "BA", "CR", "GA", "MA", "MI", "PE", "PX", "DM", "ES", "OU", "RU", "SR", "PD",
]

const DEFAULT_TERRAIN_RESOURCE_OPTIONS := {
	"crystal_desert": ["CR", "PX"],
	"forest": ["BA", "PE"],
	"snowy_mountain": ["MI", "RU"],
	"volcanic_mountain": ["AG", "ES"],
	"prairie": ["GA", "OU"],
	"water_lake": ["MA", "SR"],
	"water_sea": ["DM", "PD"],
}

const DEFAULT_FOOD_RESOURCE_IDS := ["AG", "BA"]
const ADVANCED_RESOURCE_VP_CONVERSION := {
	"OU": 5,
	"DM": 3,
	"RU": 2,
	"ES": 1,
}

static func get_resource_options_for_tile(content_catalog: CardCatalog, tile: TileState) -> Array[String]:
	if tile == null:
		return []
	var key := tile.terrain_type
	if tile.terrain_type == "water":
		key = "water_%s" % tile.water_classification
	var configured: Array = []
	if content_catalog != null:
		configured = Array(content_catalog.terrain_resource_options.get(key, DEFAULT_TERRAIN_RESOURCE_OPTIONS.get(key, [])))
	else:
		configured = Array(DEFAULT_TERRAIN_RESOURCE_OPTIONS.get(key, []))
	var options: Array[String] = []
	for resource_id in configured:
		options.append(String(resource_id))
	return options

static func get_default_resource_choice(content_catalog: CardCatalog, tile: TileState) -> String:
	var options := get_resource_options_for_tile(content_catalog, tile)
	return options[0] if not options.is_empty() else ""

static func get_adjacent_tiles_for_fortress(match_state: MatchState, fortress: FortressState) -> Array[TileState]:
	var tiles: Array[TileState] = []
	if fortress == null:
		return tiles
	var vertex: VertexState = match_state.board_state.get_vertex(fortress.vertex_id)
	if vertex == null:
		return tiles
	for tile_id in vertex.tile_ids:
		var tile: TileState = match_state.board_state.get_tile(tile_id)
		if tile != null:
			tiles.append(tile)
	return tiles

static func configure_default_production_choices(match_state: MatchState, fortress: FortressState) -> void:
	for tile in get_adjacent_tiles_for_fortress(match_state, fortress):
		var choice := get_default_resource_choice(match_state.content_catalog, tile)
		if choice != "":
			fortress.production_choice_by_tile_id[tile.tile_id] = choice

static func validate_fortress_production_choices(match_state: MatchState, fortress: FortressState, choices: Dictionary) -> bool:
	for tile in get_adjacent_tiles_for_fortress(match_state, fortress):
		var options := get_resource_options_for_tile(match_state.content_catalog, tile)
		if options.size() <= 1:
			continue
		var selected := String(choices.get(tile.tile_id, ""))
		if selected == "" or not options.has(selected):
			return false
	return true

static func apply_fortress_production_choices(fortress: FortressState, choices: Dictionary) -> void:
	for tile_id in choices.keys():
		fortress.production_choice_by_tile_id[String(tile_id)] = String(choices[tile_id])

static func fortress_output_amount(fortress: FortressState) -> int:
	match fortress.fortress_type:
		"camp":
			return 1
		"tower":
			return 2
		"castle":
			return 3
		_:
			return 1

static func player_has_blessing_of_flames(player_state: PlayerState) -> bool:
	return player_state != null and player_state.relic_state.relic_ids.has("blessing_of_flames")

static func get_fortress_resource_for_tile(match_state: MatchState, player_state: PlayerState, fortress: FortressState, tile: TileState) -> String:
	var options := get_resource_options_for_tile(match_state.content_catalog, tile)
	if options.is_empty():
		return ""
	var configured_choice := String(fortress.production_choice_by_tile_id.get(tile.tile_id, options[0]))
	if player_has_blessing_of_flames(player_state):
		return configured_choice if options.has(configured_choice) else options[0]
	return configured_choice

static func get_basic_resource_ids(game_config: GameConfig) -> Array[String]:
	var ids: Array[String] = []
	for resource_id in RESOURCE_VISIBILITY_ORDER:
		if resource_id != "OU":
			ids.append(resource_id)
	return ids

static func get_food_resource_ids(content_catalog: CardCatalog) -> Array[String]:
	var ids: Array[String] = []
	var configured := content_catalog.food_resource_ids if content_catalog != null else []
	if configured.is_empty():
		for resource_id in DEFAULT_FOOD_RESOURCE_IDS:
			ids.append(resource_id)
		return ids
	for resource_id in configured:
		ids.append(String(resource_id))
	return ids

static func can_pay_food_cost(player_state: PlayerState, content_catalog: CardCatalog, required_food: int) -> bool:
	var available := 0
	for resource_id in get_food_resource_ids(content_catalog):
		available += int(player_state.resource_state.amounts.get(resource_id, 0))
	return available >= required_food

static func claim_banner(player_state: PlayerState, banner_id: String) -> bool:
	if player_state == null or banner_id == "":
		return false
	if player_state.banner_state.claimed_banner_ids.has(banner_id):
		return false
	player_state.banner_state.claimed_banner_ids.append(banner_id)
	player_state.banner_state.claimed_banner_ids.sort()
	return true

static func has_banner(player_state: PlayerState, banner_id: String) -> bool:
	if player_state == null:
		return false
	return player_state.banner_state.claimed_banner_ids.has(banner_id) or player_state.banner_state.active_banner_ids.has(banner_id)

static func refresh_dynamic_banners(match_state: MatchState) -> Dictionary:
	var previous_active_by_player: Dictionary = {}
	var previous_creature_by_player: Dictionary = {}
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		previous_active_by_player[player_id] = player_state.banner_state.active_banner_ids.duplicate()
		previous_creature_by_player[player_id] = player_state.banner_state.tracked_creature_id_by_banner.duplicate(true)
		player_state.banner_state.active_banner_ids.clear()
		player_state.banner_state.tracked_creature_id_by_banner.clear()
		player_state.banner_state.metrics["largest_siege_size"] = DomainRulesHelper.get_largest_siege_size(match_state, player_id)
		player_state.banner_state.metrics["largest_bridge_chain_size"] = _largest_bridge_chain_size(match_state, player_id)
		player_state.banner_state.metrics["living_bravery_leader"] = _best_living_bravery_for_player(match_state, player_id)
	var detail_lines: Array[String] = []
	var mutations: Array[Dictionary] = []
	var expansionist_owner_id := _resolve_unique_max_owner(match_state, "largest_siege_size", 1)
	if expansionist_owner_id != "":
		_grant_active_banner(match_state.get_player_state(expansionist_owner_id), "expansionist")
	var unifier_owner_id := _resolve_unique_max_owner(match_state, "largest_bridge_chain_size", 2)
	if unifier_owner_id != "":
		_grant_active_banner(match_state.get_player_state(unifier_owner_id), "unifier")
	var glorious_result := _resolve_glorious_soldier(match_state)
	if not glorious_result.is_empty():
		var glorious_owner_id := String(glorious_result.get("owner_player_id", ""))
		var creature_id := String(glorious_result.get("card_instance_id", ""))
		if glorious_owner_id != "":
			var owner_state: PlayerState = match_state.get_player_state(glorious_owner_id)
			_grant_active_banner(owner_state, "glorious_soldier")
			owner_state.banner_state.tracked_creature_id_by_banner["glorious_soldier"] = creature_id
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		player_state.banner_state.active_banner_ids.sort()
		var previous_active: Array[String] = Array(previous_active_by_player.get(player_id, [])).duplicate()
		var current_active := player_state.banner_state.active_banner_ids.duplicate()
		if previous_active != current_active:
			detail_lines.append("Banner update: %s active banners -> %s." % [
				player_id,
				", ".join(current_active) if not current_active.is_empty() else "none",
			])
			mutations.append({
				"path": "player_states.%s.banner_state.active_banner_ids" % player_id,
				"value": current_active,
			})
		var previous_creatures := Dictionary(previous_creature_by_player.get(player_id, {})).duplicate(true)
		var current_creatures := player_state.banner_state.tracked_creature_id_by_banner.duplicate(true)
		if previous_creatures != current_creatures:
			var creature_text := String(current_creatures.get("glorious_soldier", ""))
			detail_lines.append("Banner update: %s glorious soldier holder -> %s." % [
				player_id,
				creature_text if creature_text != "" else "none",
			])
			mutations.append({
				"path": "player_states.%s.banner_state.tracked_creature_id_by_banner" % player_id,
				"value": current_creatures,
			})
	return {
		"detail_lines": detail_lines,
		"mutations": mutations,
	}

static func count_victory_points(match_state: MatchState, player_id: String) -> int:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	if player_state == null:
		return 0
	var points := 0
	var scored_banner_ids: Dictionary = {}
	for banner_id in player_state.banner_state.claimed_banner_ids:
		var normalized_banner_id := String(banner_id)
		if not scored_banner_ids.has(normalized_banner_id):
			scored_banner_ids[normalized_banner_id] = true
			points += _get_content_vp_value(match_state.content_catalog, normalized_banner_id, 0)
	for banner_id in player_state.banner_state.active_banner_ids:
		var normalized_banner_id := String(banner_id)
		if not scored_banner_ids.has(normalized_banner_id):
			scored_banner_ids[normalized_banner_id] = true
			points += _get_content_vp_value(match_state.content_catalog, normalized_banner_id, 0)
	for relic_id in player_state.relic_state.relic_ids:
		points += _get_content_vp_value(match_state.content_catalog, String(relic_id), 0)
	for resource_id in ADVANCED_RESOURCE_VP_CONVERSION.keys():
		points += int(player_state.resource_state.amounts.get(resource_id, 0)) / int(ADVANCED_RESOURCE_VP_CONVERSION[resource_id])
	points += int(player_state.resource_state.amounts.get("PD", 0)) / 3
	for fortress_id in player_state.fortresses.keys():
		var fortress: FortressState = player_state.fortresses[fortress_id]
		match fortress.fortress_type:
			"tower":
				points += 2
			"castle":
				points += 3
	return points

static func _grant_active_banner(player_state: PlayerState, banner_id: String) -> void:
	if player_state == null or player_state.banner_state.active_banner_ids.has(banner_id):
		return
	player_state.banner_state.active_banner_ids.append(banner_id)

static func _resolve_unique_max_owner(match_state: MatchState, metric_key: String, minimum_value: int) -> String:
	var best_value := minimum_value - 1
	var best_owner_id := ""
	var tie := false
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		var metric_value := int(player_state.banner_state.metrics.get(metric_key, 0))
		if metric_value < minimum_value:
			continue
		if metric_value > best_value:
			best_value = metric_value
			best_owner_id = player_id
			tie = false
		elif metric_value == best_value:
			tie = true
	if tie:
		return ""
	return best_owner_id

static func _largest_bridge_chain_size(match_state: MatchState, player_id: String) -> int:
	var bridge_edge_ids: Array[String] = []
	var player_state: PlayerState = match_state.get_player_state(player_id)
	for building_id in player_state.buildings.keys():
		var building: BuildingState = player_state.buildings[building_id]
		if building.building_type == "bridge" and building.edge_id != "":
			bridge_edge_ids.append(building.edge_id)
	if bridge_edge_ids.is_empty():
		return 0
	var bridge_lookup: Dictionary = {}
	for edge_id in bridge_edge_ids:
		bridge_lookup[edge_id] = true
	var visited: Dictionary = {}
	var best := 0
	for edge_id in bridge_edge_ids:
		if visited.has(edge_id):
			continue
		var size := 0
		var frontier: Array[String] = [edge_id]
		visited[edge_id] = true
		while not frontier.is_empty():
			var current_edge_id: String = frontier.pop_front()
			size += 1
			var current_edge: EdgeState = match_state.board_state.get_edge(current_edge_id)
			if current_edge == null:
				continue
			for adjacent_edge_id in current_edge.adjacent_edge_ids:
				if bridge_lookup.has(adjacent_edge_id) and not visited.has(adjacent_edge_id):
					visited[adjacent_edge_id] = true
					frontier.append(adjacent_edge_id)
		best = max(best, size)
	return best

static func _best_living_bravery_for_player(match_state: MatchState, player_id: String) -> Dictionary:
	CombatRulesHelper.ensure_player_creature_records(match_state, player_id)
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var best := {}
	for creature_id in CombatRulesHelper.available_creature_ids(match_state, player_id, false):
		var record := Dictionary(player_state.creature_records.get(creature_id, {}))
		var bravery := int(record.get("bravery", 0))
		if best.is_empty() or bravery > int(best.get("bravery", -1)) or (bravery == int(best.get("bravery", -1)) and String(creature_id) < String(best.get("card_instance_id", ""))):
			best = {
				"owner_player_id": player_id,
				"card_instance_id": creature_id,
				"bravery": bravery,
			}
	return best

static func _resolve_glorious_soldier(match_state: MatchState) -> Dictionary:
	var best := {}
	var tie := false
	for player_id in match_state.get_player_ids():
		var candidate := _best_living_bravery_for_player(match_state, player_id)
		if candidate.is_empty():
			continue
		if best.is_empty() or int(candidate.get("bravery", -1)) > int(best.get("bravery", -1)):
			best = candidate
			tie = false
		elif int(candidate.get("bravery", -1)) == int(best.get("bravery", -1)):
			tie = true
	if tie:
		return {}
	return best if int(best.get("bravery", 0)) > 0 else {}

static func _get_content_vp_value(content_catalog: CardCatalog, definition_id: String, fallback_value: int) -> int:
	if content_catalog == null:
		return fallback_value
	var definition := content_catalog.get_definition(definition_id)
	return int(definition.get("vp_value", fallback_value))
