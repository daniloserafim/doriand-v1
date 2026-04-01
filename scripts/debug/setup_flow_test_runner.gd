extends SceneTree

const Log := preload("res://scripts/core/debug/logger.gd")

func _initialize() -> void:
	var failures: Array[String] = []
	_run_test("content_validation", Callable(self, "_test_content_validation"), failures)
	_run_test("board_generation", Callable(self, "_test_board_generation"), failures)
	_run_test("setup_order_tie_reroll", Callable(self, "_test_setup_order_tie_reroll"), failures)
	_run_test("full_setup_flow", Callable(self, "_test_full_setup_flow"), failures)
	_run_test("timer_auto_resolution", Callable(self, "_test_timer_auto_resolution"), failures)
	_run_test("stage_transition", Callable(self, "_test_stage_transition"), failures)
	if failures.is_empty():
		Log.log("setup_flow_test_runner: all tests passed", "debug_runner")
		quit(0)
		return
	for failure in failures:
		Log.error(failure, "debug_runner")
	quit(1)

func _run_test(label: String, callback: Callable, failures: Array[String]) -> void:
	var error := callback.call()
	if error != "":
		failures.append("%s failed: %s" % [label, error])

func _test_content_validation() -> String:
	var config := GameConfigLoader.new().load_from_file("res://data/game/game_config.json")
	var catalog := CardCatalog.new().load_from_file(config.content_manifest_path)
	if not catalog.is_valid():
		return "; ".join(catalog.validation_errors)
	if catalog.build_standard_stage_blueprint(1).size() != 100:
		return "stage_1 blueprint must contain 100 cards"
	return ""

func _test_board_generation() -> String:
	var controller := MatchController.new()
	controller.boot(104729)
	var match_state := controller.get_match_state()
	var terrain_counts: Dictionary = {}
	var marker_counts: Dictionary = {}
	var marker_back_ids := SetupRulesHelper.build_marker_back_ids()
	var spiral_order: Array = match_state.board_state.metadata.get("marker_spiral_tile_ids", [])
	if spiral_order.size() != 52:
		return "spiral should contain 52 tiles"
	var previous_radius := 4
	for tile_index in range(spiral_order.size()):
		var tile: TileState = match_state.board_state.get_tile(String(spiral_order[tile_index]))
		terrain_counts[tile.terrain_type] = int(terrain_counts.get(tile.terrain_type, 0)) + 1
		marker_counts[tile.marker_front_value] = int(marker_counts.get(tile.marker_front_value, 0)) + 1
		if tile.marker_back_id != marker_back_ids[tile_index]:
			return "marker back ids do not follow 1A..2Z order"
		if tile.spiral_index != tile_index:
			return "spiral indices are not sequential"
		var radius := SetupRulesHelper.get_tile_ring_radius(tile)
		if radius > previous_radius:
			return "spiral moved outward instead of inward"
		previous_radius = radius
	if terrain_counts.get("crystal_desert", 0) != 6:
		return "crystal desert count mismatch"
	if terrain_counts.get("forest", 0) != 10:
		return "forest count mismatch"
	if terrain_counts.get("snowy_mountain", 0) != 4:
		return "snowy mountain count mismatch"
	if terrain_counts.get("volcanic_mountain", 0) != 4:
		return "volcanic mountain count mismatch"
	if terrain_counts.get("prairie", 0) != 7:
		return "prairie count mismatch"
	if terrain_counts.get("water", 0) != 21:
		return "water count mismatch"
	if marker_counts.get(2, 0) != 6 or marker_counts.get(3, 0) != 6:
		return "low marker distribution mismatch"
	if marker_counts.get(4, 0) != 7 or marker_counts.get(5, 0) != 7:
		return "mid marker distribution mismatch"
	if marker_counts.get(9, 0) != 7 or marker_counts.get(10, 0) != 7:
		return "high marker distribution mismatch"
	if marker_counts.get(11, 0) != 6 or marker_counts.get(12, 0) != 6:
		return "late marker distribution mismatch"
	if marker_counts.get(6, 0) != 0 or marker_counts.get(7, 0) != 0 or marker_counts.get(8, 0) != 0:
		return "6/7/8 should not appear"
	return ""

func _test_setup_order_tie_reroll() -> String:
	var config := GameConfigLoader.new().load_from_file("res://data/game/game_config.json")
	var catalog := CardCatalog.new().load_from_file(config.content_manifest_path)
	var provider := FixedRandomProvider.new([10, 10, 15, 9])
	var engine := CanonicalRulesEngine.new(catalog, provider)
	var match_state := engine.create_match(config)
	var result = engine.apply_action(match_state, GameAction.new(ActionTypes.INITIAL_ROLL))
	if result is ValidationFailure:
		return "initial roll unexpectedly failed"
	if match_state.setup_state.turn_order != ["player_1", "player_2"]:
		return "tie reroll order mismatch"
	if match_state.setup_state.roll_history.size() < 2:
		return "tie reroll should record more than one roll batch"
	if match_state.setup_state.reverse_turn_order != ["player_2", "player_1"]:
		return "reverse order mismatch"
	return ""

func _test_full_setup_flow() -> String:
	var controller := MatchController.new()
	controller.boot(104729)
	var error := _complete_setup(controller)
	if error != "":
		return error
	var match_state := controller.get_match_state()
	if match_state.stage_state.stage_name != "stage_1":
		return "setup did not advance to stage_1"
	if match_state.turn_state.turn_phase != "initial_roll":
		return "stage_1 should start at initial_roll"
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.kingdom_id == "":
			return "missing kingdom for %s" % player_id
		if player_state.deck_state.hand_card_ids.size() != 7:
			return "stage starting hand size mismatch for %s" % player_id
		if player_state.deck_state.grimoire_card_ids.size() != 1:
			return "grimoire size mismatch for %s" % player_id
		if player_state.fortresses.size() != 2:
			return "starting fortress count mismatch for %s" % player_id
		if player_state.relic_state.relic_ids.size() != 1:
			return "missing selected relic for %s" % player_id
		if player_state.relic_state.equipped_fortress_id == "":
			return "missing equipped relic fortress for %s" % player_id
		var produced_resource_count := 0
		for resource_id in MatchRulesHelper.RESOURCE_VISIBILITY_ORDER:
			if int(player_state.resource_state.amounts.get(resource_id, 0)) > 0:
				produced_resource_count += 1
		if produced_resource_count == 0:
			return "tower starting resources missing for %s" % player_id
	return ""

func _test_timer_auto_resolution() -> String:
	var controller := MatchController.new()
	controller.boot(104729)
	var error := _complete_setup(controller)
	if error != "":
		return error
	var match_state := controller.get_match_state()
	var active_player_id := match_state.turn_state.active_player_id
	controller.apply_action(ActionTypes.TURN_INITIAL_ROLL, active_player_id)
	controller.apply_action(ActionTypes.STANDARD_DRAW, active_player_id)
	controller.apply_action(ActionTypes.EXPIRE_TURN_TIMER, active_player_id)
	var player_state: PlayerState = match_state.get_player_state(active_player_id)
	if match_state.turn_state.mandatory_cards_used_this_turn != 2:
		return "timer expiry should resolve two mandatory uses"
	if player_state.deck_state.hand_card_ids.size() != match_state.turn_state.hand_size_target_at_turn_end:
		return "timer expiry should reduce hand to target"
	if int(player_state.resource_state.amounts.get("OU", 0)) != 2:
		return "timer expiry should grant 2 OU from auto-sold cards"
	if Array(match_state.common_decks.get("common_cemetery", [])).size() < 2:
		return "timer expiry should move sold cards to common cemetery"
	return ""

func _test_stage_transition() -> String:
	var controller := MatchController.new()
	controller.boot(104729)
	var error := _complete_setup(controller)
	if error != "":
		return error
	var match_state := controller.get_match_state()
	var initial_order := match_state.stage_state.stage_turn_order.duplicate()
	while match_state.stage_state.stage_number == 1 and not match_state.stage_state.game_over:
		var active_player_id := match_state.turn_state.active_player_id
		controller.apply_action(ActionTypes.TURN_INITIAL_ROLL, active_player_id)
		controller.apply_action(ActionTypes.STANDARD_DRAW, active_player_id)
		var player_state: PlayerState = match_state.get_player_state(active_player_id)
		for _index in range(2):
			var card_id: String = player_state.deck_state.hand_card_ids[0]
			controller.apply_action(ActionTypes.MANDATORY_CARD_USE, active_player_id, {"card_instance_id": card_id})
		controller.apply_action(ActionTypes.END_TURN, active_player_id)
	if match_state.stage_state.stage_number != 2:
		return "stage should advance to stage_2"
	var reversed_order := initial_order.duplicate()
	reversed_order.reverse()
	if match_state.stage_state.stage_turn_order != reversed_order:
		return "stage_2 turn order should reverse"
	for player_id in match_state.get_player_ids():
		if match_state.get_player_state(player_id).deck_state.hand_card_ids.size() != 7:
			return "new stage should redraw 7 cards for %s" % player_id
	return ""

func _complete_setup(controller: MatchController) -> String:
	var roll_result := controller.apply_action(ActionTypes.INITIAL_ROLL)
	if roll_result.get("result_type", "") == "validation_failure":
		return "initial roll failed in full setup flow"
	var match_state := controller.get_match_state()
	while match_state.stage_state.stage_name == "setup":
		match match_state.setup_state.phase:
			"place_camp", "place_tower":
				var valid_vertices := SetupRulesHelper.get_valid_setup_vertices(match_state, match_state.setup_state.active_player_id)
				if valid_vertices.is_empty():
					return "no valid setup vertices available"
				var vertex_id: String = valid_vertices[0]
				var production_choices := _build_default_production_choices(match_state, vertex_id)
				var action_type := ActionTypes.PLACE_SETUP_CAMP if match_state.setup_state.phase == "place_camp" else ActionTypes.PLACE_SETUP_TOWER
				controller.apply_action(action_type, match_state.setup_state.active_player_id, {
					"vertex_id": vertex_id,
					"production_choices": production_choices,
				})
			"choose_relic":
				var relic_id := _first_available_relic(match_state)
				controller.apply_action(ActionTypes.CHOOSE_INITIAL_RELIC, match_state.setup_state.active_player_id, {"relic_id": relic_id})
			"assign_relic_fortress":
				var player_state: PlayerState = match_state.get_player_state(match_state.setup_state.active_player_id)
				var fortress_ids: Array = player_state.fortresses.keys()
				fortress_ids.sort()
				controller.apply_action(ActionTypes.ASSIGN_INITIAL_RELIC_FORTRESS, match_state.setup_state.active_player_id, {"fortress_id": fortress_ids[0]})
			_:
				return "unexpected setup phase %s" % match_state.setup_state.phase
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
