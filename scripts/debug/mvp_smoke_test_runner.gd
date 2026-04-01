extends SceneTree

const Log := preload("res://scripts/core/debug/logger.gd")

func _initialize() -> void:
	var failures: Array[String] = []
	_run_test("setup_correctness", Callable(self, "_test_setup_correctness"), failures)
	_run_test("full_turn_with_production", Callable(self, "_test_full_turn_with_production"), failures)
	_run_test("expedition_with_toll_and_bridge_permission", Callable(self, "_test_expedition_with_toll_and_bridge_permission"), failures)
	_run_test("pvp_conquest_takeover", Callable(self, "_test_pvp_conquest_takeover"), failures)
	_run_test("ruin_exploration_and_sentinel_fight", Callable(self, "_test_ruin_exploration_and_sentinel_fight"), failures)
	_run_test("stage_transition", Callable(self, "_test_stage_transition"), failures)
	_run_test("endgame_score_calculation", Callable(self, "_test_endgame_score_calculation"), failures)
	if failures.is_empty():
		Log.log("mvp_smoke_test_runner: all tests passed", "debug_runner")
		quit(0)
		return
	for failure in failures:
		Log.error(failure, "debug_runner")
	quit(1)

func _run_test(label: String, callback: Callable, failures: Array[String]) -> void:
	var error := String(callback.call())
	if error != "":
		failures.append("%s failed: %s" % [label, error])

func _test_setup_correctness() -> String:
	var fixture := _build_match([14, 9])
	var engine: CanonicalRulesEngine = fixture["engine"]
	var match_state: MatchState = fixture["match_state"]
	var error := _complete_setup(engine, match_state)
	if error != "":
		return error
	if match_state.stage_state.stage_name != "stage_1":
		return "setup did not advance to stage_1"
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.fortresses.size() != 2:
			return "expected 2 starting fortresses for %s" % player_id
		if player_state.relic_state.relic_ids.size() != 1:
			return "expected 1 starting relic for %s" % player_id
		if player_state.deck_state.hand_card_ids.size() != 7:
			return "expected 7 cards in stage hand for %s" % player_id
	return ""

func _test_full_turn_with_production() -> String:
	var fixture := _build_match([14, 9])
	var engine: CanonicalRulesEngine = fixture["engine"]
	var match_state: MatchState = fixture["match_state"]
	var error := _complete_setup(engine, match_state)
	if error != "":
		return error
	var active_player_id := match_state.turn_state.active_player_id
	var total_before := _sum_resources(match_state)
	error = _apply_expect_ok(engine, match_state, ActionTypes.TURN_INITIAL_ROLL, active_player_id)
	if error != "":
		return error
	if _sum_resources(match_state) <= total_before:
		return "turn roll should produce at least one resource on the board"
	error = _apply_expect_ok(engine, match_state, ActionTypes.STANDARD_DRAW, active_player_id)
	if error != "":
		return error
	var player_state: PlayerState = match_state.get_player_state(active_player_id)
	for _index in range(2):
		error = _apply_expect_ok(
			engine,
			match_state,
			ActionTypes.MANDATORY_CARD_USE,
			active_player_id,
			{"card_instance_id": player_state.deck_state.hand_card_ids[0]}
		)
		if error != "":
			return error
	error = _apply_expect_ok(engine, match_state, ActionTypes.END_TURN, active_player_id)
	if error != "":
		return error
	if match_state.turn_state.active_player_id == active_player_id:
		return "turn should pass to the other player"
	return ""

func _test_expedition_with_toll_and_bridge_permission() -> String:
	var fixture := _build_match([14, 9])
	var engine: CanonicalRulesEngine = fixture["engine"]
	var match_state: MatchState = fixture["match_state"]
	var error := _complete_setup(engine, match_state)
	if error != "":
		return error
	var active_player_id := match_state.turn_state.active_player_id
	error = _apply_expect_ok(engine, match_state, ActionTypes.TURN_INITIAL_ROLL, active_player_id)
	if error != "":
		return error
	error = _apply_expect_ok(engine, match_state, ActionTypes.STANDARD_DRAW, active_player_id)
	if error != "":
		return error
	var route := _find_open_water_bridge_route(match_state)
	if route.is_empty():
		return "no open water bridge route found"
	var enemy_player_id := "player_2" if active_player_id == "player_1" else "player_1"
	_spawn_fortress(match_state, active_player_id, String(route.get("source_vertex_id", "")), "camp")
	var guard_post_id := _spawn_building(match_state, enemy_player_id, "guard_post", String(route.get("destination_vertex_id", "")), "")
	_spawn_building(match_state, enemy_player_id, "bridge", "", String(route.get("edge_id", "")))
	match_state.get_player_state(active_player_id).resource_state.amounts["OU"] = 2
	var response = engine.apply_action(match_state, GameAction.new(
		ActionTypes.EXPEDITION,
		active_player_id,
		{
			"source_vertex_id": String(route.get("source_vertex_id", "")),
			"route_vertex_ids": [
				String(route.get("source_vertex_id", "")),
				String(route.get("destination_vertex_id", "")),
			],
		}
	))
	if response is ValidationFailure:
		return "expedition should request bridge permission instead of failing"
	if match_state.turn_state.pending_permission_request.is_empty():
		return "bridge permission request was not created"
	error = _apply_expect_ok(engine, match_state, ActionTypes.RESPOND_BRIDGE_PERMISSION, enemy_player_id, {"accepted": true})
	if error != "":
		return error
	var enemy_state: PlayerState = match_state.get_player_state(enemy_player_id)
	var guard_post: BuildingState = enemy_state.buildings[guard_post_id]
	if int(guard_post.stored_toll_ou) != 1:
		return "guard post should hold 1 OU after the expedition toll"
	if int(match_state.get_player_state(active_player_id).resource_state.amounts.get("OU", 0)) != 1:
		return "active player should spend 1 OU on the toll"
	return ""

func _test_pvp_conquest_takeover() -> String:
	var fixture := _build_match([14, 9])
	var engine: CanonicalRulesEngine = fixture["engine"]
	var match_state: MatchState = fixture["match_state"]
	var error := _complete_setup(engine, match_state)
	if error != "":
		return error
	var active_player_id := match_state.turn_state.active_player_id
	var defender_player_id := "player_2" if active_player_id == "player_1" else "player_1"
	error = _apply_expect_ok(engine, match_state, ActionTypes.TURN_INITIAL_ROLL, active_player_id)
	if error != "":
		return error
	error = _apply_expect_ok(engine, match_state, ActionTypes.STANDARD_DRAW, active_player_id)
	if error != "":
		return error
	var pair := _find_open_adjacent_vertex_pair(match_state)
	if pair.is_empty():
		return "no open adjacent vertices found"
	var source_vertex_id := String(pair.get("source_vertex_id", ""))
	var target_vertex_id := String(pair.get("target_vertex_id", ""))
	_spawn_fortress(match_state, active_player_id, source_vertex_id, "camp")
	var target_fortress_id := _spawn_fortress(match_state, defender_player_id, target_vertex_id, "camp")
	error = _apply_expect_ok(engine, match_state, ActionTypes.CONQUEST_CAMPAIGN, active_player_id, {
		"source_vertex_id": source_vertex_id,
		"target_vertex_id": target_vertex_id,
		"route_vertex_ids": [],
	})
	if error != "":
		return error
	var attacker_card_id := _spawn_creature(match_state, active_player_id, "rootmaw_hulker", "fortress", source_vertex_id)
	var attacker := CombatRulesHelper.build_participant_from_creature(match_state, active_player_id, attacker_card_id, "attackers", "combatant")
	attacker["attack_dice_count"] = 10
	attacker["attack_die_sides"] = 6
	var attacker_participant_id := String(attacker.get("participant_id", ""))
	match_state.combat_state.phase = "structure_attack"
	match_state.combat_state.current_prompt_player_id = active_player_id
	match_state.combat_state.active_participant_id = attacker_participant_id
	match_state.combat_state.participants_by_side = {"attackers": [attacker_participant_id], "defenders": []}
	match_state.combat_state.participant_states = {attacker_participant_id: attacker}
	error = _apply_expect_ok(engine, match_state, ActionTypes.ATTACK_ROLL, active_player_id, {
		"attacker_participant_id": attacker_participant_id,
	})
	if error != "":
		return error
	if not match_state.get_player_state(active_player_id).fortresses.has(target_fortress_id):
		return "takeover should transfer the conquered fortress"
	return ""

func _test_ruin_exploration_and_sentinel_fight() -> String:
	var fixture := _build_match([14, 9])
	var engine: CanonicalRulesEngine = fixture["engine"]
	var match_state: MatchState = fixture["match_state"]
	var error := _complete_setup(engine, match_state)
	if error != "":
		return error
	var active_player_id := match_state.turn_state.active_player_id
	error = _apply_expect_ok(engine, match_state, ActionTypes.TURN_INITIAL_ROLL, active_player_id)
	if error != "":
		return error
	error = _apply_expect_ok(engine, match_state, ActionTypes.STANDARD_DRAW, active_player_id)
	if error != "":
		return error
	var ruin_route := _find_ruin_with_open_neighbor(match_state)
	if ruin_route.is_empty():
		return "no ruin with an open neighboring vertex found"
	var source_vertex_id := String(ruin_route.get("source_vertex_id", ""))
	var ruin_vertex_id := String(ruin_route.get("ruin_vertex_id", ""))
	_spawn_fortress(match_state, active_player_id, source_vertex_id, "camp")
	var relics_before := match_state.get_player_state(active_player_id).relic_state.relic_ids.size()
	error = _apply_expect_ok(engine, match_state, ActionTypes.EXPLORATORY_CAMPAIGN, active_player_id, {
		"source_vertex_id": source_vertex_id,
		"target_vertex_id": ruin_vertex_id,
		"route_vertex_ids": [],
	})
	if error != "":
		return error
	var attacker_card_id := _spawn_creature(match_state, active_player_id, "brineforged_sentinel", "fortress", source_vertex_id)
	var attacker := CombatRulesHelper.build_participant_from_creature(match_state, active_player_id, attacker_card_id, "attackers", "combatant")
	attacker["attack_dice_count"] = 4
	attacker["attack_die_sides"] = 6
	var attacker_participant_id := String(attacker.get("participant_id", ""))
	var sentinel := CombatRulesHelper.build_sentinel_participant(match_state, "sentinel_watch")
	sentinel["life_current"] = 1
	sentinel["defense_current"] = 0
	var sentinel_participant_id := String(sentinel.get("participant_id", ""))
	match_state.combat_state.phase = "combat_round"
	match_state.combat_state.current_prompt_player_id = active_player_id
	match_state.combat_state.active_participant_id = attacker_participant_id
	match_state.combat_state.participants_by_side = {
		"attackers": [attacker_participant_id],
		"defenders": [sentinel_participant_id],
	}
	match_state.combat_state.participant_states = {
		attacker_participant_id: attacker,
		sentinel_participant_id: sentinel,
	}
	error = _apply_expect_ok(engine, match_state, ActionTypes.ATTACK_ROLL, active_player_id, {
		"target_participant_id": sentinel_participant_id,
	})
	if error != "":
		return error
	if match_state.combat_state.phase != "treasure_resolution":
		return "sentinel victory should advance to treasure resolution"
	error = _apply_expect_ok(engine, match_state, ActionTypes.TREASURE_ROLL, active_player_id)
	if error != "":
		return error
	if match_state.get_player_state(active_player_id).relic_state.relic_ids.size() <= relics_before:
		return "sentinel victory should award a relic"
	if not _player_has_fortress_at_vertex(match_state, active_player_id, ruin_vertex_id):
		return "ruin takeover should place a free camp"
	return ""

func _test_stage_transition() -> String:
	var fixture := _build_match([14, 9])
	var engine: CanonicalRulesEngine = fixture["engine"]
	var match_state: MatchState = fixture["match_state"]
	var error := _complete_setup(engine, match_state)
	if error != "":
		return error
	var initial_order := match_state.stage_state.stage_turn_order.duplicate()
	while match_state.stage_state.stage_number == 1 and not match_state.stage_state.game_over:
		var active_player_id := match_state.turn_state.active_player_id
		error = _apply_expect_ok(engine, match_state, ActionTypes.TURN_INITIAL_ROLL, active_player_id)
		if error != "":
			return error
		error = _apply_expect_ok(engine, match_state, ActionTypes.STANDARD_DRAW, active_player_id)
		if error != "":
			return error
		var player_state: PlayerState = match_state.get_player_state(active_player_id)
		for _index in range(2):
			error = _apply_expect_ok(
				engine,
				match_state,
				ActionTypes.MANDATORY_CARD_USE,
				active_player_id,
				{"card_instance_id": player_state.deck_state.hand_card_ids[0]}
			)
			if error != "":
				return error
		error = _apply_expect_ok(engine, match_state, ActionTypes.END_TURN, active_player_id)
		if error != "":
			return error
	if match_state.stage_state.stage_number != 2:
		return "stage 1 should advance to stage 2"
	initial_order.reverse()
	if match_state.stage_state.stage_turn_order != initial_order:
		return "stage 2 should reverse turn order"
	return ""

func _test_endgame_score_calculation() -> String:
	var fixture := _build_match([14, 9])
	var engine: CanonicalRulesEngine = fixture["engine"]
	var match_state: MatchState = fixture["match_state"]
	var error := _complete_setup(engine, match_state)
	if error != "":
		return error
	var player_state: PlayerState = match_state.get_player_state("player_1")
	player_state.banner_state.claimed_banner_ids = ["merciless", "paladin"]
	player_state.banner_state.active_banner_ids = ["expansionist", "glorious_soldier", "unifier"]
	player_state.relic_state.relic_ids = ["sun_shard", "moon_key"]
	player_state.resource_state.amounts["OU"] = 10
	player_state.resource_state.amounts["DM"] = 6
	player_state.resource_state.amounts["RU"] = 4
	player_state.resource_state.amounts["ES"] = 3
	player_state.resource_state.amounts["PD"] = 3
	player_state.fortresses.clear()
	var pair := _find_open_adjacent_vertex_pair(match_state)
	if pair.is_empty():
		return "no open vertices available for scoring fixtures"
	_spawn_fortress(match_state, "player_1", String(pair.get("source_vertex_id", "")), "camp")
	_spawn_fortress(match_state, "player_1", String(pair.get("target_vertex_id", "")), "tower")
	var castle_vertex_id := ""
	for candidate_vertex_id in match_state.board_state.get_vertex_ids():
		var vertex: VertexState = match_state.board_state.get_vertex(candidate_vertex_id)
		if vertex.occupant_building_id == "" and vertex.landmark_type != "ruin":
			castle_vertex_id = candidate_vertex_id
			break
	if castle_vertex_id == "":
		return "no open vertex available for castle scoring fixture"
	_spawn_fortress(match_state, "player_1", castle_vertex_id, "castle")
	var score := MatchRulesHelper.count_victory_points(match_state, "player_1")
	if score != 36:
		return "expected score 36, got %d" % score
	return ""

func _build_match(d20_rolls: Array[int]) -> Dictionary:
	var config := GameConfigLoader.new().load_from_file("res://data/game/game_config.json")
	var catalog := CardCatalog.new().load_from_file(config.content_manifest_path)
	var engine := CanonicalRulesEngine.new(catalog, FixedRandomProvider.new(d20_rolls))
	return {
		"config": config,
		"catalog": catalog,
		"engine": engine,
		"match_state": engine.create_match(config),
	}

func _apply_expect_ok(engine: CanonicalRulesEngine, match_state: MatchState, action_type: String, player_id: String = "", payload: Dictionary = {}) -> String:
	var result = engine.apply_action(match_state, GameAction.new(action_type, player_id, payload))
	if result is ValidationFailure:
		return "%s rejected: %s" % [action_type, result.message]
	return ""

func _complete_setup(engine: CanonicalRulesEngine, match_state: MatchState) -> String:
	var error := _apply_expect_ok(engine, match_state, ActionTypes.INITIAL_ROLL)
	if error != "":
		return error
	while match_state.stage_state.stage_name == "setup":
		match match_state.setup_state.phase:
			"place_camp", "place_tower":
				var valid_vertices := SetupRulesHelper.get_valid_setup_vertices(match_state, match_state.setup_state.active_player_id)
				if valid_vertices.is_empty():
					return "no valid setup vertices available"
				var vertex_id: String = valid_vertices[0]
				var production_choices := _build_default_production_choices(match_state, vertex_id)
				var action_type := ActionTypes.PLACE_SETUP_CAMP if match_state.setup_state.phase == "place_camp" else ActionTypes.PLACE_SETUP_TOWER
				error = _apply_expect_ok(engine, match_state, action_type, match_state.setup_state.active_player_id, {
					"vertex_id": vertex_id,
					"production_choices": production_choices,
				})
			"choose_relic":
				error = _apply_expect_ok(engine, match_state, ActionTypes.CHOOSE_INITIAL_RELIC, match_state.setup_state.active_player_id, {
					"relic_id": _first_available_relic(match_state),
				})
			"assign_relic_fortress":
				var player_state: PlayerState = match_state.get_player_state(match_state.setup_state.active_player_id)
				var fortress_ids: Array = player_state.fortresses.keys()
				fortress_ids.sort()
				error = _apply_expect_ok(engine, match_state, ActionTypes.ASSIGN_INITIAL_RELIC_FORTRESS, match_state.setup_state.active_player_id, {
					"fortress_id": String(fortress_ids[0]),
				})
			_:
				return "unexpected setup phase %s" % match_state.setup_state.phase
		if error != "":
			return error
	return ""

func _build_default_production_choices(match_state: MatchState, vertex_id: String) -> Dictionary:
	var pending_fortress := FortressState.new()
	pending_fortress.vertex_id = vertex_id
	var choices := {}
	for tile in MatchRulesHelper.get_adjacent_tiles_for_fortress(match_state, pending_fortress):
		var options := MatchRulesHelper.get_resource_options_for_tile(match_state.content_catalog, tile)
		if options.size() > 1:
			choices[tile.tile_id] = options[0]
	return choices

func _first_available_relic(match_state: MatchState) -> String:
	var taken: Dictionary = {}
	for player_id in match_state.setup_state.selected_relic_by_player.keys():
		taken[String(match_state.setup_state.selected_relic_by_player[player_id])] = true
	for relic_id in match_state.content_catalog.setup_relic_ids:
		if not taken.has(relic_id):
			return relic_id
	return ""

func _sum_resources(match_state: MatchState) -> int:
	var total := 0
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for resource_id in MatchRulesHelper.RESOURCE_VISIBILITY_ORDER:
			total += int(player_state.resource_state.amounts.get(resource_id, 0))
	return total

func _spawn_fortress(match_state: MatchState, player_id: String, vertex_id: String, fortress_type: String) -> String:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var fortress := FortressState.new()
	fortress.fortress_id = "%s_manual_fortress_%d" % [player_id, player_state.fortresses.size() + 1]
	fortress.owner_player_id = player_id
	fortress.vertex_id = vertex_id
	fortress.fortress_type = fortress_type
	fortress.defense_value = DomainRulesHelper.get_structure_defense(fortress_type)
	MatchRulesHelper.configure_default_production_choices(match_state, fortress)
	player_state.fortresses[fortress.fortress_id] = fortress
	match_state.board_state.get_vertex(vertex_id).occupant_building_id = fortress.fortress_id
	return fortress.fortress_id

func _spawn_building(match_state: MatchState, player_id: String, building_type: String, vertex_id: String, edge_id: String) -> String:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var building := BuildingState.new()
	building.building_id = "%s_manual_%s_%d" % [player_id, building_type, player_state.buildings.size() + 1]
	building.owner_player_id = player_id
	building.building_type = building_type
	building.vertex_id = vertex_id
	building.edge_id = edge_id
	building.defense_value = DomainRulesHelper.get_structure_defense(building_type)
	player_state.buildings[building.building_id] = building
	if vertex_id != "":
		match_state.board_state.get_vertex(vertex_id).occupant_building_id = building.building_id
	if edge_id != "":
		match_state.board_state.get_edge(edge_id).occupant_building_id = building.building_id
	return building.building_id

func _spawn_creature(match_state: MatchState, player_id: String, definition_id: String, location_kind: String, location_id: String) -> String:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var card_state := CardState.new()
	card_state.definition_id = definition_id
	card_state.owner_player_id = player_id
	card_state.zone = "inventory"
	card_state.card_instance_id = "%s_manual_%s_%d" % [player_id, definition_id, match_state.card_states.size() + 1]
	match_state.card_states[card_state.card_instance_id] = card_state
	player_state.creature_records[card_state.card_instance_id] = {
		"card_instance_id": card_state.card_instance_id,
		"bravery": 0,
		"collapsed": false,
		"collapse_turns_remaining": 0,
		"location_kind": location_kind,
		"location_id": location_id,
		"equipped_artifact_ids": [],
	}
	return card_state.card_instance_id

func _find_open_water_bridge_route(match_state: MatchState) -> Dictionary:
	for edge_id in match_state.board_state.get_edge_ids():
		if not DomainRulesHelper.is_water_water_edge(match_state, edge_id):
			continue
		var edge: EdgeState = match_state.board_state.get_edge(edge_id)
		var vertex_ids := edge.get_vertex_ids()
		var source_vertex: VertexState = match_state.board_state.get_vertex(String(vertex_ids[0]))
		var destination_vertex: VertexState = match_state.board_state.get_vertex(String(vertex_ids[1]))
		if source_vertex.landmark_type == "ruin" or destination_vertex.landmark_type == "ruin":
			continue
		if source_vertex.occupant_building_id != "" or destination_vertex.occupant_building_id != "":
			continue
		return {
			"edge_id": edge_id,
			"source_vertex_id": String(vertex_ids[0]),
			"destination_vertex_id": String(vertex_ids[1]),
		}
	return {}

func _find_open_adjacent_vertex_pair(match_state: MatchState) -> Dictionary:
	for vertex_id in match_state.board_state.get_vertex_ids():
		var vertex: VertexState = match_state.board_state.get_vertex(vertex_id)
		if vertex.landmark_type == "ruin" or vertex.occupant_building_id != "":
			continue
		for neighbor_id in vertex.adjacent_vertex_ids:
			var neighbor: VertexState = match_state.board_state.get_vertex(neighbor_id)
			if neighbor.landmark_type == "ruin" or neighbor.occupant_building_id != "":
				continue
			return {
				"source_vertex_id": vertex_id,
				"target_vertex_id": neighbor_id,
			}
	return {}

func _find_ruin_with_open_neighbor(match_state: MatchState) -> Dictionary:
	for ruin_id in match_state.board_state.get_ruin_ids():
		var ruin: RuinState = match_state.board_state.get_ruin(ruin_id)
		var ruin_vertex: VertexState = match_state.board_state.get_vertex(ruin.vertex_id)
		for neighbor_id in ruin_vertex.adjacent_vertex_ids:
			var neighbor: VertexState = match_state.board_state.get_vertex(neighbor_id)
			if neighbor.landmark_type == "ruin" or neighbor.occupant_building_id != "":
				continue
			return {
				"ruin_vertex_id": ruin.vertex_id,
				"source_vertex_id": neighbor_id,
			}
	return {}

func _player_has_fortress_at_vertex(match_state: MatchState, player_id: String, vertex_id: String) -> bool:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	for fortress_id in player_state.fortresses.keys():
		var fortress: FortressState = player_state.fortresses[fortress_id]
		if fortress.vertex_id == vertex_id:
			return true
	return false
