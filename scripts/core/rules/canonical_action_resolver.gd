extends RefCounted
class_name CanonicalActionResolver

var _random_provider: RandomProvider
var _card_catalog: CardCatalog

func _init(random_provider: RandomProvider, card_catalog: CardCatalog) -> void:
	_random_provider = random_provider
	_card_catalog = card_catalog

func resolve(match_state: MatchState, action: GameAction) -> StateMutationResult:
	match action.action_type:
		ActionTypes.INITIAL_ROLL:
			return _resolve_initial_roll(match_state, action)
		ActionTypes.PLACE_SETUP_CAMP:
			return _resolve_place_setup_fortress(match_state, action, "camp")
		ActionTypes.CHOOSE_INITIAL_RELIC:
			return _resolve_choose_initial_relic(match_state, action)
		ActionTypes.PLACE_SETUP_TOWER:
			return _resolve_place_setup_fortress(match_state, action, "tower")
		ActionTypes.ASSIGN_INITIAL_RELIC_FORTRESS:
			return _resolve_assign_initial_relic_fortress(match_state, action)
		ActionTypes.TURN_INITIAL_ROLL:
			return _resolve_turn_initial_roll(match_state, action)
		ActionTypes.STANDARD_DRAW:
			return _resolve_standard_draw(match_state, action)
		ActionTypes.MANDATORY_CARD_USE:
			return _resolve_mandatory_card_use(match_state, action)
		ActionTypes.BUILD_STRUCTURE:
			return _resolve_build_structure(match_state, action)
		ActionTypes.UPGRADE_STRUCTURE:
			return _resolve_upgrade_structure(match_state, action)
		ActionTypes.EXPAND_DOMAIN:
			return _resolve_build_structure(match_state, action)
		ActionTypes.EXPEDITION:
			return _resolve_expedition(match_state, action)
		ActionTypes.EXPLORATORY_CAMPAIGN:
			return _resolve_exploratory_campaign(match_state, action)
		ActionTypes.CONQUEST_CAMPAIGN:
			return _resolve_conquest_campaign(match_state, action)
		ActionTypes.COMBAT_SELECT_PARTICIPANT:
			return _resolve_combat_select_participant(match_state, action)
		ActionTypes.COMBAT_CONFIRM_SIDE:
			return _resolve_combat_confirm_side(match_state, action)
		ActionTypes.COMBAT_ASSIGN_BRAVERY_MARKER:
			return _resolve_combat_assign_bravery_marker(match_state, action)
		ActionTypes.COMBAT_PLACE_BET:
			return _resolve_combat_place_bet(match_state, action)
		ActionTypes.COMBAT_PASS_BETTING:
			return _resolve_combat_pass_betting(match_state, action)
		ActionTypes.COMBAT_USE_VIRTUE:
			return _resolve_combat_use_virtue(match_state, action)
		ActionTypes.COMBAT_USE_ARTIFACT:
			return _resolve_combat_use_artifact(match_state, action)
		ActionTypes.COMBAT_TRANSFER_ARTIFACT:
			return _resolve_combat_transfer_artifact(match_state, action)
		ActionTypes.COMBAT_ACTIVATE_MAGIC:
			return _resolve_combat_activate_magic(match_state, action)
		ActionTypes.COMBAT_END_SUBTURN:
			return _resolve_combat_end_subturn(match_state, action)
		ActionTypes.RESOLVE_COMBAT_TIE:
			return _resolve_combat_tie(match_state, action)
		ActionTypes.ATTACK_ROLL:
			return _resolve_attack_roll(match_state, action)
		ActionTypes.TREASURE_ROLL:
			return _resolve_treasure_roll(match_state, action)
		ActionTypes.FLEE:
			return _resolve_flee(match_state, action)
		ActionTypes.FRAME_TAKEOVER:
			return _resolve_frame_takeover(match_state, action)
		ActionTypes.RESPOND_BRIDGE_PERMISSION:
			return _resolve_bridge_permission_response(match_state, action)
		ActionTypes.COLLECT_GUARD_POST_TOLLS:
			return _resolve_collect_guard_post_tolls(match_state, action)
		ActionTypes.EXPIRE_TURN_TIMER:
			return _resolve_expire_turn_timer(match_state, action)
		ActionTypes.END_TURN:
			return _resolve_end_turn(match_state, action)
		_:
			return _resolve_placeholder(match_state, action)

func _resolve_initial_roll(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var player_ids := match_state.get_player_ids()
	var shuffled_kingdoms := _random_provider.shuffle_array(SetupRulesHelper.KINGDOM_IDS)
	var mutation_lines: Array[Dictionary] = []
	var detail_lines: Array[String] = []
	for player_index in range(player_ids.size()):
		var player_id: String = player_ids[player_index]
		var player_state: PlayerState = match_state.get_player_state(player_id)
		player_state.kingdom_id = shuffled_kingdoms[player_index]
		match_state.setup_state.kingdom_assignments[player_id] = player_state.kingdom_id
		mutation_lines.append({"path": "player_states.%s.kingdom_id" % player_id, "value": player_state.kingdom_id})
		detail_lines.append("%s assigned kingdom %s." % [player_id, player_state.kingdom_id])
	var ordered_player_ids := _resolve_order_with_rerolls(match_state)
	for player_id in player_ids:
		mutation_lines.append({
			"path": "player_states.%s.initiative_roll" % player_id,
			"value": match_state.get_player_state(player_id).initiative_roll,
		})
		detail_lines.append("%s rolled %d for setup initiative." % [player_id, match_state.get_player_state(player_id).initiative_roll])
	var winning_player_id: String = ordered_player_ids[0]
	match_state.setup_state.turn_order = ordered_player_ids.duplicate()
	match_state.setup_state.reverse_turn_order = ordered_player_ids.duplicate()
	match_state.setup_state.reverse_turn_order.reverse()
	match_state.setup_state.phase = "place_camp"
	match_state.setup_state.active_player_id = winning_player_id
	match_state.setup_state.current_prompt = "Place the first camp in setup order."
	match_state.turn_state.active_player_id = winning_player_id
	match_state.stage_state.status = "active"
	var result := _build_result(
		match_state,
		action,
		"Setup order resolved. %s places the first camp." % winning_player_id,
		mutation_lines,
		detail_lines
	)
	result.mutations.append({"path": "setup_state.turn_order", "value": ordered_player_ids.duplicate()})
	result.mutations.append({"path": "setup_state.active_player_id", "value": winning_player_id})
	return result

func _resolve_place_setup_fortress(match_state: MatchState, action: GameAction, fortress_type: String) -> StateMutationResult:
	var fortress := FortressState.new()
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var fortress_index := player_state.fortresses.size() + 1
	fortress.fortress_id = "%s_fortress_%d" % [action.player_id, fortress_index]
	fortress.owner_player_id = action.player_id
	fortress.vertex_id = String(action.payload.get("vertex_id", ""))
	fortress.fortress_type = fortress_type
	fortress.defense_value = DomainRulesHelper.get_structure_defense(fortress_type)
	MatchRulesHelper.configure_default_production_choices(match_state, fortress)
	MatchRulesHelper.apply_fortress_production_choices(fortress, Dictionary(action.payload.get("production_choices", {})))
	player_state.fortresses[fortress.fortress_id] = fortress
	var vertex: VertexState = match_state.board_state.get_vertex(fortress.vertex_id)
	vertex.occupant_building_id = fortress.fortress_id
	player_state.setup_assets["fortresses_in_play"] = int(player_state.setup_assets.get("fortresses_in_play", 0)) + 1
	player_state.setup_assets["inventory_reserve_fortress_seals"] = max(0, int(player_state.setup_assets.get("inventory_reserve_fortress_seals", 0)) - 1)
	var detail_lines := [
		"%s placed a %s at %s." % [action.player_id, fortress_type, fortress.vertex_id],
		"Production choices: %s" % JSON.stringify(fortress.production_choice_by_tile_id),
	]
	if fortress_type == "camp":
		match_state.setup_state.first_fortress_by_player[action.player_id] = fortress.fortress_id
		advance_setup_phase_by_sequence(match_state, "place_camp")
	else:
		match_state.setup_state.second_fortress_by_player[action.player_id] = fortress.fortress_id
		_grant_starting_resources_for_tower(match_state, player_state, fortress)
		advance_setup_phase_by_sequence(match_state, "place_tower")
	var summary := "%s placed a %s at %s." % [action.player_id, fortress_type, fortress.vertex_id]
	return _build_result(
		match_state,
		action,
		summary,
		[
			{"path": "player_states.%s.fortresses.%s" % [action.player_id, fortress.fortress_id], "value": fortress.to_dictionary()},
			{"path": "board_state.vertices.%s.occupant_building_id" % fortress.vertex_id, "value": fortress.fortress_id},
			{"path": "setup_state.phase", "value": match_state.setup_state.phase},
			{"path": "setup_state.active_player_id", "value": match_state.setup_state.active_player_id},
		],
		detail_lines
	)

func _resolve_choose_initial_relic(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var relic_id: String = match_state.content_catalog.resolve_id(String(action.payload.get("relic_id", "")))
	player_state.relic_state.relic_ids = [relic_id]
	match_state.setup_state.selected_relic_by_player[action.player_id] = relic_id
	advance_setup_phase_by_sequence(match_state, "choose_relic")
	return _build_result(
		match_state,
		action,
		"%s chose the initial relic %s." % [action.player_id, relic_id],
		[
			{"path": "player_states.%s.relic_state.relic_ids" % action.player_id, "value": player_state.relic_state.relic_ids.duplicate()},
			{"path": "setup_state.phase", "value": match_state.setup_state.phase},
			{"path": "setup_state.active_player_id", "value": match_state.setup_state.active_player_id},
		],
		["Relic ownership changed: %s now holds %s." % [action.player_id, relic_id]]
	)

func _resolve_assign_initial_relic_fortress(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var fortress_id: String = String(action.payload.get("fortress_id", ""))
	var hosted_relic_ids := player_state.relic_state.relic_ids.duplicate()
	for existing_fortress_id in player_state.fortresses.keys():
		var fortress: FortressState = player_state.fortresses[existing_fortress_id]
		fortress.has_relic = existing_fortress_id == fortress_id
	player_state.relic_state.equipped_fortress_id = fortress_id
	player_state.relic_state.host_fortress_by_relic_id.clear()
	for relic_id in hosted_relic_ids:
		player_state.relic_state.host_fortress_by_relic_id[relic_id] = fortress_id
	match_state.setup_state.relic_host_fortress_by_player[action.player_id] = fortress_id
	advance_setup_phase_by_sequence(match_state, "assign_relic_fortress")
	var detail_lines := ["Relic host for %s is now %s." % [action.player_id, fortress_id]]
	if match_state.setup_state.phase == "complete":
		_begin_stage(match_state, 1, match_state.setup_state.turn_order.duplicate(), false, detail_lines)
	return _build_result(
		match_state,
		action,
		"%s assigned the relic to %s." % [action.player_id, fortress_id],
		[
			{"path": "player_states.%s.relic_state.equipped_fortress_id" % action.player_id, "value": fortress_id},
			{"path": "setup_state.phase", "value": match_state.setup_state.phase},
			{"path": "turn_state.active_player_id", "value": match_state.turn_state.active_player_id},
			{"path": "stage_state.stage_name", "value": match_state.stage_state.stage_name},
		],
		detail_lines
	)

func _resolve_turn_initial_roll(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var d4 := _random_provider.next_int(1, 4)
	var d8 := _random_provider.next_int(1, 8)
	var total := d4 + d8
	match_state.turn_state.initial_roll_d4 = d4
	match_state.turn_state.initial_roll_d8 = d8
	match_state.turn_state.initial_roll_total = total
	match_state.turn_state.turn_phase = "standard_draw"
	var detail_lines := ["Dice: 1D4=%d, 1D8=%d, total=%d." % [d4, d8, total]]
	match total:
		6:
			_move_totem(match_state, action.player_id, detail_lines, true)
		7:
			_resolve_chaos(match_state, action.player_id, detail_lines)
		8:
			_move_storm(match_state, action.player_id, detail_lines, true)
		_:
			_resolve_marker_production(match_state, total, action.player_id, detail_lines)
	return _build_result(
		match_state,
		action,
		"%s resolved the turn roll: %d." % [action.player_id, total],
		[
			{"path": "turn_state.initial_roll_total", "value": total},
			{"path": "turn_state.turn_phase", "value": match_state.turn_state.turn_phase},
		],
		detail_lines
	)

func _resolve_standard_draw(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var detail_lines: Array[String] = []
	var card_instance_id := ""
	if not Array(match_state.common_decks.get("standard_draw_pile", [])).is_empty():
		card_instance_id = String(match_state.common_decks["standard_draw_pile"].pop_front())
		player_state.deck_state.hand_card_ids.append(card_instance_id)
		var card_state: CardState = match_state.card_states.get(card_instance_id)
		if card_state:
			card_state.zone = "hand"
			card_state.owner_player_id = action.player_id
		detail_lines.append("Card move: %s -> %s hand." % [card_instance_id, action.player_id])
	else:
		detail_lines.append("Standard deck was empty. No card drawn.")
	if match_state.turn_state.timer_state.is_paused and match_state.turn_state.timer_state.decision_label == "chaos_pause":
		match_state.turn_state.timer_state.is_paused = false
		match_state.turn_state.timer_state.decision_label = ""
		detail_lines.append("Main turn timer resumed after the draw step.")
	match_state.turn_state.turn_phase = "strategy"
	return _build_result(
		match_state,
		action,
		"%s completed the standard draw." % action.player_id,
		[
			{"path": "player_states.%s.deck_state.hand_card_ids" % action.player_id, "value": player_state.deck_state.hand_card_ids.duplicate()},
			{"path": "common_decks.standard_draw_pile", "value": Array(match_state.common_decks.get("standard_draw_pile", [])).duplicate()},
			{"path": "turn_state.turn_phase", "value": match_state.turn_state.turn_phase},
		],
		detail_lines
	)

func _resolve_mandatory_card_use(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var card_instance_id: String = String(action.payload.get("card_instance_id", ""))
	player_state.deck_state.hand_card_ids.erase(card_instance_id)
	match_state.common_decks["common_cemetery"].append(card_instance_id)
	match_state.turn_state.mandatory_cards_used_this_turn += 1
	if match_state.turn_state.mandatory_cards_used_this_turn >= 2:
		match_state.turn_state.turn_phase = "end_turn_ready"
	else:
		match_state.turn_state.turn_phase = "mandatory_use"
	var card_state: CardState = match_state.card_states.get(card_instance_id)
	if card_state:
		card_state.zone = "common_cemetery"
		card_state.owner_player_id = action.player_id
	return _build_result(
		match_state,
		action,
		"%s used %s." % [action.player_id, card_instance_id],
		[
			{"path": "player_states.%s.deck_state.hand_card_ids" % action.player_id, "value": player_state.deck_state.hand_card_ids.duplicate()},
			{"path": "common_decks.common_cemetery", "value": Array(match_state.common_decks.get("common_cemetery", [])).duplicate()},
			{"path": "turn_state.mandatory_cards_used_this_turn", "value": match_state.turn_state.mandatory_cards_used_this_turn},
			{"path": "turn_state.turn_phase", "value": match_state.turn_state.turn_phase},
		],
		[
			"Card move: %s hand -> common cemetery." % card_instance_id,
			"Mandatory card uses resolved this turn: %d/2." % match_state.turn_state.mandatory_cards_used_this_turn,
		]
	)

func _resolve_build_structure(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var execution := _execute_structure_action(match_state, action, false)
	if bool(execution.get("pending_permission_request", false)):
		return _build_result(
			match_state,
			action,
			String(execution.get("summary", "Bridge permission requested.")),
			Array(execution.get("mutations", [])),
			Array(execution.get("detail_lines", []))
		)
	return _build_result(
		match_state,
		action,
		String(execution.get("summary", "Structure resolved.")),
		Array(execution.get("mutations", [])),
		Array(execution.get("detail_lines", []))
	)

func _resolve_upgrade_structure(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var execution := _execute_structure_action(match_state, action, false)
	if bool(execution.get("pending_permission_request", false)):
		return _build_result(
			match_state,
			action,
			String(execution.get("summary", "Bridge permission requested.")),
			Array(execution.get("mutations", [])),
			Array(execution.get("detail_lines", []))
		)
	return _build_result(
		match_state,
		action,
		String(execution.get("summary", "Upgrade resolved.")),
		Array(execution.get("mutations", [])),
		Array(execution.get("detail_lines", []))
	)

func _resolve_expedition(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var execution := _execute_expedition(match_state, action, false)
	return _build_result(
		match_state,
		action,
		String(execution.get("summary", "Expedition resolved.")),
		Array(execution.get("mutations", [])),
		Array(execution.get("detail_lines", []))
	)

func _resolve_exploratory_campaign(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var execution := _execute_exploratory_campaign(match_state, action, false)
	if bool(execution.get("pending_permission_request", false)):
		return _build_result(
			match_state,
			action,
			String(execution.get("summary", "Bridge permission requested.")),
			Array(execution.get("mutations", [])),
			Array(execution.get("detail_lines", []))
		)
	return _build_result(
		match_state,
		action,
		String(execution.get("summary", "Exploratory campaign launched.")),
		Array(execution.get("mutations", [])),
		Array(execution.get("detail_lines", []))
	)

func _resolve_conquest_campaign(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var execution := _execute_conquest_campaign(match_state, action, false)
	if bool(execution.get("pending_permission_request", false)):
		return _build_result(
			match_state,
			action,
			String(execution.get("summary", "Bridge permission requested.")),
			Array(execution.get("mutations", [])),
			Array(execution.get("detail_lines", []))
		)
	return _build_result(
		match_state,
		action,
		String(execution.get("summary", "Conquest campaign launched.")),
		Array(execution.get("mutations", [])),
		Array(execution.get("detail_lines", []))
	)

func _resolve_combat_select_participant(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var selections := Dictionary(combat.participation.get("selected_by_player", {}))
	var player_selection := Dictionary(selections.get(action.player_id, {
		"combatants": [],
		"squires": [],
		"confirmed": false,
	}))
	var card_instance_id := String(action.payload.get("card_instance_id", ""))
	var role := String(action.payload.get("role", ""))
	for role_key in ["combatants", "squires"]:
		var updated_ids: Array[String] = []
		for existing_id in Array(player_selection.get(role_key, [])):
			if String(existing_id) != card_instance_id:
				updated_ids.append(String(existing_id))
		player_selection[role_key] = updated_ids
	if role == "combatant":
		var combatants: Array[String] = Array(player_selection.get("combatants", [])).duplicate()
		combatants.append(card_instance_id)
		player_selection["combatants"] = combatants
	elif role == "squire":
		var squires: Array[String] = Array(player_selection.get("squires", [])).duplicate()
		squires.append(card_instance_id)
		player_selection["squires"] = squires
	player_selection["confirmed"] = false
	selections[action.player_id] = player_selection
	combat.participation["selected_by_player"] = selections
	return _build_result(
		match_state,
		action,
		"%s updated combat participants." % action.player_id,
		[{"path": "combat_state.participation", "value": combat.participation.duplicate(true)}],
		["Selected combatants: %s | squires: %s." % [JSON.stringify(player_selection.get("combatants", [])), JSON.stringify(player_selection.get("squires", []))]]
	)

func _resolve_combat_confirm_side(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var detail_lines: Array[String] = []
	if combat.phase == "participation":
		var validation_message := _validate_participation_selection(match_state, action.player_id)
		if validation_message != "":
			return _build_result(match_state, action, validation_message, [], [validation_message])
		var selections := Dictionary(combat.participation.get("selected_by_player", {}))
		var player_selection := Dictionary(selections.get(action.player_id, {}))
		player_selection["confirmed"] = true
		selections[action.player_id] = player_selection
		combat.participation["selected_by_player"] = selections
		detail_lines.append("%s confirmed combat participation." % action.player_id)
		if _advance_participation_prompt(match_state, detail_lines):
			return _build_result(
				match_state,
				action,
				"Combat participation advanced.",
				[{"path": "combat_state", "value": combat.to_dictionary()}],
				detail_lines
			)
		if _attacking_combatant_total(match_state.combat_state) < 2:
			combat.current_prompt_player_id = combat.initiator_player_id
			combat.participation["prompt_index"] = Array(combat.participation.get("prompt_player_ids", [])).find(combat.initiator_player_id)
			return _build_result(
				match_state,
				action,
				"Combat participation is incomplete.",
				[{"path": "combat_state", "value": combat.to_dictionary()}],
				detail_lines + ["At least 2 attacking combatants are required to start combat."]
			)
		_prepare_bravery_phase(match_state, detail_lines)
		return _build_result(
			match_state,
			action,
			"Combat participation locked.",
			[{"path": "combat_state", "value": combat.to_dictionary()}],
			detail_lines
		)
	if combat.phase == "bravery":
		detail_lines.append("%s finished assigning bravery markers." % action.player_id)
		if _advance_bravery_prompt(match_state):
			return _build_result(
				match_state,
				action,
				"Bravery assignment advanced.",
				[{"path": "combat_state", "value": combat.to_dictionary()}],
				detail_lines
			)
		_prepare_betting_or_begin_combat(match_state, detail_lines)
		return _build_result(
			match_state,
			action,
			"Combat setup advanced.",
			[{"path": "combat_state", "value": combat.to_dictionary()}],
			detail_lines
		)
	return _build_result(match_state, action, "Combat confirmation had no effect.", [], detail_lines)

func _resolve_combat_assign_bravery_marker(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var participant_id := String(action.payload.get("participant_id", ""))
	var marker_type := String(action.payload.get("marker_type", ""))
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	participant = CombatRulesHelper.apply_marker(participant, marker_type, 1)
	combat.participant_states[participant_id] = participant
	var remaining := Dictionary(combat.pending_context.get("bravery_remaining_by_participant", {}))
	remaining[participant_id] = max(0, int(remaining.get(participant_id, 0)) - 1)
	combat.pending_context["bravery_remaining_by_participant"] = remaining
	return _build_result(
		match_state,
		action,
		"%s converted bravery into %s." % [participant.get("name", participant_id), marker_type],
		[{"path": "combat_state", "value": combat.to_dictionary()}],
		["Bravery remaining: %d." % int(remaining.get(participant_id, 0))]
	)

func _resolve_combat_place_bet(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var side := String(action.payload.get("side", ""))
	var resource_id := String(action.payload.get("resource_id", ""))
	var amount := int(action.payload.get("amount", 0))
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	player_state.resource_state.amounts[resource_id] = int(player_state.resource_state.amounts.get(resource_id, 0)) - amount
	var bet := Dictionary(combat.bets_by_player.get(action.player_id, {"side": side, "resources": {}}))
	bet["side"] = side
	var resources := Dictionary(bet.get("resources", {}))
	resources[resource_id] = int(resources.get(resource_id, 0)) + amount
	bet["resources"] = resources
	combat.bets_by_player[action.player_id] = bet
	combat.bet_audit_log.append("%s bet %d %s on %s in round %d." % [action.player_id, amount, resource_id, side, combat.betting_round])
	_advance_betting_prompt(match_state)
	return _build_result(
		match_state,
		action,
		"%s placed a combat bet." % action.player_id,
		[{"path": "combat_state", "value": combat.to_dictionary()}],
		[combat.bet_audit_log.back()]
	)

func _resolve_combat_pass_betting(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var detail_lines := ["%s passed betting in round %d." % [action.player_id, match_state.combat_state.betting_round]]
	_advance_betting_prompt(match_state)
	return _build_result(
		match_state,
		action,
		"%s passed betting." % action.player_id,
		[{"path": "combat_state", "value": match_state.combat_state.to_dictionary()}],
		detail_lines
	)

func _resolve_combat_use_virtue(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var participant_id := combat.active_participant_id
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	var virtue_id := String(action.payload.get("virtue_id", ""))
	var target_participant_id := String(action.payload.get("target_participant_id", participant_id))
	var effect := Dictionary(CombatRulesHelper.VIRTUE_EFFECTS.get(virtue_id, {}))
	var updated_target := Dictionary(combat.participant_states.get(target_participant_id, {}))
	if effect.is_empty():
		return _build_result(match_state, action, "Virtue had no authored effect.", [], [])
	updated_target = CombatRulesHelper.apply_marker(updated_target, String(effect.get("marker_type", "")), int(effect.get("amount", 0)))
	combat.participant_states[target_participant_id] = updated_target
	var used_by_player := Dictionary(combat.used_virtues_by_player.get(action.player_id, {}))
	used_by_player[virtue_id] = true
	combat.used_virtues_by_player[action.player_id] = used_by_player
	_mark_subturn_action_used(combat, participant_id, "virtue")
	return _build_result(
		match_state,
		action,
		"%s invoked %s." % [participant.get("name", participant_id), virtue_id],
		[{"path": "combat_state", "value": combat.to_dictionary()}],
		["%s received %s." % [updated_target.get("name", target_participant_id), effect.get("marker_type", "")]]
	)

func _resolve_combat_use_artifact(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var participant_id := combat.active_participant_id
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	var artifact_id := String(action.payload.get("artifact_id", ""))
	var artifact_card_state: CardState = match_state.card_states.get(artifact_id)
	var effect := Dictionary(CombatRulesHelper.ARTIFACT_EFFECTS.get(artifact_card_state.definition_id if artifact_card_state != null else "", {}))
	var target_participant_id := String(action.payload.get("target_participant_id", participant_id))
	if effect.is_empty():
		return _build_result(match_state, action, "Artifact had no authored effect.", [], [])
	var updated_target := Dictionary(combat.participant_states.get(target_participant_id, {}))
	match String(effect.get("kind", "")):
		"self_marker", "ally_marker", "enemy_marker":
			updated_target = CombatRulesHelper.apply_marker(updated_target, String(effect.get("marker_type", "")), int(effect.get("amount", 0)))
		"structure_bonus":
			participant["pending_structure_bonus"] = int(participant.get("pending_structure_bonus", 0)) + int(effect.get("amount", 0))
			combat.participant_states[participant_id] = participant
	combat.participant_states[target_participant_id] = updated_target
	var used_artifacts: Array[String] = Array(participant.get("used_artifact_ids", [])).duplicate()
	used_artifacts.append(artifact_id)
	participant["used_artifact_ids"] = used_artifacts
	combat.participant_states[participant_id] = participant
	_mark_subturn_action_used(combat, participant_id, "artifact")
	return _build_result(
		match_state,
		action,
		"%s used artifact %s." % [participant.get("name", participant_id), artifact_id],
		[{"path": "combat_state", "value": combat.to_dictionary()}],
		["Artifact effect: %s." % JSON.stringify(effect)]
	)

func _resolve_combat_transfer_artifact(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var participant_id := combat.active_participant_id
	var target_participant_id := String(action.payload.get("target_participant_id", ""))
	var artifact_id := String(action.payload.get("artifact_id", ""))
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	var target := Dictionary(combat.participant_states.get(target_participant_id, {}))
	var artifacts: Array[String] = []
	for existing_id in Array(participant.get("equipped_artifact_ids", [])):
		if String(existing_id) != artifact_id:
			artifacts.append(String(existing_id))
	participant["equipped_artifact_ids"] = artifacts
	var target_artifacts: Array[String] = Array(target.get("equipped_artifact_ids", [])).duplicate()
	target_artifacts.append(artifact_id)
	target["equipped_artifact_ids"] = target_artifacts
	combat.participant_states[participant_id] = participant
	combat.participant_states[target_participant_id] = target
	_mark_subturn_action_used(combat, participant_id, "transfer")
	return _build_result(
		match_state,
		action,
		"%s transferred an artifact." % participant.get("name", participant_id),
		[{"path": "combat_state", "value": combat.to_dictionary()}],
		["Transferred %s to %s." % [artifact_id, target.get("name", target_participant_id)]]
	)

func _resolve_combat_activate_magic(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var participant_id := combat.active_participant_id
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	var card_instance_id := String(action.payload.get("card_instance_id", ""))
	var card_state: CardState = match_state.card_states.get(card_instance_id)
	var definition_id := card_state.definition_id if card_state != null else ""
	match String(definition_id):
		"charge":
			participant = CombatRulesHelper.apply_marker(participant, "attack", 2)
		"sack":
			combat.pending_context["sack_bonus_player_id"] = action.player_id
		_:
			participant = CombatRulesHelper.apply_marker(participant, "intelligence", 1)
	var used_magic_ids: Array[String] = Array(participant.get("used_magic_ids", [])).duplicate()
	used_magic_ids.append(card_instance_id)
	participant["used_magic_ids"] = used_magic_ids
	combat.participant_states[participant_id] = participant
	_mark_subturn_action_used(combat, participant_id, "magic")
	return _build_result(
		match_state,
		action,
		"%s activated %s." % [participant.get("name", participant_id), definition_id],
		[{"path": "combat_state", "value": combat.to_dictionary()}],
		["Combat magic resolved."]
	)

func _resolve_combat_end_subturn(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var detail_lines: Array[String] = []
	_finish_current_subturn(match_state, detail_lines)
	advance_combat_turn(match_state, detail_lines)
	return _build_result(
		match_state,
		action,
		"%s ended the combat sub-turn." % action.player_id,
		[{"path": "combat_state", "value": match_state.combat_state.to_dictionary()}],
		detail_lines
	)

func _resolve_combat_tie(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var detail_lines: Array[String] = []
	var chosen_option_id := String(action.payload.get("chosen_option_id", ""))
	_apply_tie_choice(match_state, chosen_option_id, detail_lines)
	return _build_result(
		match_state,
		action,
		"%s resolved a combat tie." % action.player_id,
		[{"path": "combat_state", "value": match_state.combat_state.to_dictionary()}],
		detail_lines
	)

func _resolve_attack_roll(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var detail_lines: Array[String] = []
	if combat.phase == "structure_attack":
		var attacker_participant_id := String(action.payload.get("attacker_participant_id", combat.active_participant_id))
		var attacker := Dictionary(combat.participant_states.get(attacker_participant_id, {}))
		var structure_ref := CombatRulesHelper.structure_reference(match_state, combat.target_kind, combat.target_id)
		var structure_defense := CombatRulesHelper.current_structure_defense(structure_ref)
		var total_attack := 0
		for _index in range(3):
			var roll := CombatRulesHelper.roll_attack_damage(_random_provider, attacker, {}, true)
			total_attack += int(roll.get("damage", 0))
			detail_lines.append("%s dealt %d in structure roll %d." % [attacker.get("name", attacker_participant_id), int(roll.get("damage", 0)), _index + 1])
		if total_attack > structure_defense:
			detail_lines.append("Structure defense %d was exceeded by %d." % [structure_defense, total_attack])
			_apply_structure_takeover_after_combat(match_state, detail_lines)
			_finalize_combat(match_state, "attackers", detail_lines)
		else:
			detail_lines.append("Structure defense held at %d against %d." % [structure_defense, total_attack])
			for collapse_line in CombatRulesHelper.apply_structure_collapse_if_needed(structure_ref, total_attack):
				detail_lines.append(collapse_line)
			_finalize_combat(match_state, "defenders", detail_lines)
		return _build_result(match_state, action, "Structure attack resolved.", [{"path": "combat_state", "value": combat.to_dictionary()}], detail_lines)
	var attacker_id := combat.active_participant_id
	var target_id := String(action.payload.get("target_participant_id", ""))
	var attacker := Dictionary(combat.participant_states.get(attacker_id, {}))
	var target := Dictionary(combat.participant_states.get(target_id, {}))
	var roll_result := CombatRulesHelper.roll_attack_damage(_random_provider, attacker, target, false)
	combat.attack_dice_results = Array(roll_result.get("rolls", [])).duplicate()
	target = CombatRulesHelper.apply_damage_to_participant(target, int(roll_result.get("damage", 0)))
	combat.participant_states[target_id] = target
	var attacker_markers := Dictionary(attacker.get("markers", {}))
	if int(attacker_markers.get("weakness", 0)) > 0:
		attacker_markers["weakness"] = 0
		attacker["markers"] = attacker_markers
	if String(target.get("role", "")) == "squire":
		attacker = CombatRulesHelper.apply_marker(attacker, "vulnerability", 1)
		detail_lines.append("%s attacked a squire and gains vulnerability at end of turn." % attacker.get("name", attacker_id))
	combat.participant_states[attacker_id] = attacker
	_mark_subturn_action_used(combat, attacker_id, "attack")
	detail_lines.append("%s dealt %d damage to %s." % [attacker.get("name", attacker_id), int(roll_result.get("damage", 0)), target.get("name", target_id)])
	if bool(roll_result.get("critical", false)):
		detail_lines.append("Critical hit: all attack dice rolled maximum values.")
	if _check_combat_victory(match_state, detail_lines):
		return _build_result(match_state, action, "Combat attack resolved.", [{"path": "combat_state", "value": combat.to_dictionary()}], detail_lines)
	return _build_result(match_state, action, "Combat attack resolved.", [{"path": "combat_state", "value": combat.to_dictionary()}], detail_lines)

func _resolve_treasure_roll(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var roll := _random_provider.next_int(1, 20)
	combat.treasure_dice_results = [roll]
	var reward_resource_id := "OU"
	if roll >= 19:
		reward_resource_id = "ES"
	elif roll >= 15:
		reward_resource_id = "RU"
	elif roll >= 9:
		reward_resource_id = "DM"
	var treasure_owner_id := String(combat.pending_spoils.get("treasure_owner_player_id", combat.initiator_player_id))
	match_state.get_player_state(treasure_owner_id).resource_state.amounts[reward_resource_id] = int(match_state.get_player_state(treasure_owner_id).resource_state.amounts.get(reward_resource_id, 0)) + 1
	var detail_lines := ["Treasure roll: 1D20=%d, reward=%s to %s." % [roll, reward_resource_id, treasure_owner_id]]
	_apply_structure_takeover_after_combat(match_state, detail_lines)
	_finalize_combat(match_state, "attackers", detail_lines)
	return _build_result(match_state, action, "Treasure resolved.", [{"path": "combat_state", "value": combat.to_dictionary()}], detail_lines)

func _resolve_flee(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var combat := match_state.combat_state
	var participant_id := combat.active_participant_id
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	var roll := _random_provider.next_int(1, 20)
	var agility := CombatRulesHelper.get_agility(participant)
	var detail_lines := ["Flee roll for %s: %d vs agility %d." % [participant.get("name", participant_id), roll, agility]]
	if roll >= agility:
		_mark_subturn_action_used(combat, participant_id, "flee")
		_finish_current_subturn(match_state, detail_lines)
		advance_combat_turn(match_state, detail_lines)
		return _build_result(match_state, action, "%s failed to flee." % participant.get("name", participant_id), [{"path": "combat_state", "value": combat.to_dictionary()}], detail_lines)
	var candidates := CombatRulesHelper.tie_candidates_by_distance(match_state, action.player_id, combat.target_vertex_id if combat.target_vertex_id != "" else combat.source_vertex_id)
	if candidates.size() > 1 and int(candidates[0].get("distance", 999)) == int(candidates[1].get("distance", 999)) and CombatRulesHelper.find_light_of_destiny_owner(match_state) != "":
		combat.phase = "tie_prompt"
		combat.current_prompt_player_id = CombatRulesHelper.find_light_of_destiny_owner(match_state)
		combat.tie_break_state = {
			"purpose": "flee_destination",
			"participant_id": participant_id,
			"candidate_ids": [String(candidates[0].get("fortress_id", "")), String(candidates[1].get("fortress_id", ""))],
		}
		return _build_result(match_state, action, "%s is fleeing." % participant.get("name", participant_id), [{"path": "combat_state", "value": combat.to_dictionary()}], detail_lines)
	_complete_flee(match_state, participant_id, String(candidates[0].get("fortress_id", "")) if not candidates.is_empty() else "", detail_lines)
	return _build_result(match_state, action, "%s fled combat." % participant.get("name", participant_id), [{"path": "combat_state", "value": combat.to_dictionary()}], detail_lines)

func _resolve_bridge_permission_response(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var pending: Dictionary = match_state.turn_state.pending_permission_request.duplicate(true)
	var decision_by_owner := Dictionary(pending.get("decision_by_owner", {}))
	var accepted := bool(action.payload.get("accepted", false))
	decision_by_owner[action.player_id] = accepted
	match_state.turn_state.pending_permission_request["decision_by_owner"] = decision_by_owner.duplicate(true)
	var mutations: Array[Dictionary] = [{
		"path": "turn_state.pending_permission_request",
		"value": match_state.turn_state.pending_permission_request.duplicate(true),
	}]
	var detail_lines := [
		"%s %s the bridge permission request." % [action.player_id, "accepted" if accepted else "refused"],
	]
	if not accepted:
		match_state.turn_state.pending_permission_request.clear()
		match_state.turn_state.timer_state.is_paused = false
		match_state.turn_state.timer_state.decision_label = ""
		mutations.append({"path": "turn_state.pending_permission_request", "value": {}})
		mutations.append({"path": "turn_state.timer_state.is_paused", "value": false})
		return _build_result(
			match_state,
			action,
			"Bridge permission request was refused.",
			mutations,
			detail_lines + ["The expedition was canceled without partial movement."]
		)
	var all_answered := true
	for owner_id in Array(pending.get("bridge_owner_ids", [])):
		if not decision_by_owner.has(owner_id):
			all_answered = false
			break
	if not all_answered:
		return _build_result(
			match_state,
			action,
			"Bridge permission response recorded.",
			mutations,
			detail_lines
		)
	var original_action_type := String(pending.get("requesting_action_type", ""))
	var original_player_id := String(pending.get("acting_player_id", ""))
	var original_payload := Dictionary(pending.get("payload", {})).duplicate(true)
	match_state.turn_state.pending_permission_request.clear()
	match_state.turn_state.timer_state.is_paused = false
	match_state.turn_state.timer_state.decision_label = ""
	var original_action := GameAction.new(original_action_type, original_player_id, original_payload)
	var execution: Dictionary = {}
	match original_action_type:
		ActionTypes.EXPEDITION:
			execution = _execute_expedition(match_state, original_action, true)
		ActionTypes.EXPLORATORY_CAMPAIGN:
			execution = _execute_exploratory_campaign(match_state, original_action, true)
		ActionTypes.CONQUEST_CAMPAIGN:
			execution = _execute_conquest_campaign(match_state, original_action, true)
		_:
			execution = _execute_structure_action(match_state, original_action, true)
	var combined_mutations := mutations + [
		{"path": "turn_state.pending_permission_request", "value": {}},
		{"path": "turn_state.timer_state.is_paused", "value": false},
		{"path": "turn_state.timer_state.decision_label", "value": ""},
	] + Array(execution.get("mutations", []))
	var combined_details := detail_lines + ["All required bridge owners accepted the route."] + Array(execution.get("detail_lines", []))
	return _build_result(
		match_state,
		action,
		String(execution.get("summary", "Bridge permission approved and resolved.")),
		combined_mutations,
		combined_details
	)

func _resolve_collect_guard_post_tolls(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var collection := DomainRulesHelper.collect_guard_post_tolls(match_state, action.player_id)
	var collected_ou := int(collection.get("collected_ou", 0))
	return _build_result(
		match_state,
		action,
		"%s collected %d OU from guard posts." % [action.player_id, collected_ou],
		[
			{"path": "player_states.%s.resource_state.amounts" % action.player_id, "value": match_state.get_player_state(action.player_id).resource_state.amounts.duplicate(true)},
		],
		["Collected tolls from guard posts: %s." % ", ".join(Array(collection.get("guard_post_ids", [])))]
	)

func _resolve_frame_takeover(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var target_kind := String(action.payload.get("target_kind", ""))
	var target_id := String(action.payload.get("target_id", ""))
	var loser_player_id := String(action.payload.get("loser_player_id", ""))
	var allow_ruin_camp := bool(action.payload.get("allow_ruin_camp", false))
	var outcome := DomainRulesHelper.apply_frame_takeover(match_state, action.player_id, loser_player_id, target_kind, target_id, allow_ruin_camp)
	var detail_lines: Array[String] = Array(outcome.get("detail_lines", [])).duplicate()
	var mutations: Array[Dictionary] = []
	var paladin_award := _award_paladin_for_relic_capture(match_state, action.player_id, Array(outcome.get("transferred_relic_ids", [])))
	detail_lines.append_array(Array(paladin_award.get("detail_lines", [])))
	mutations.append_array(Array(paladin_award.get("mutations", [])))
	return _build_result(
		match_state,
		action,
		"%s resolved frame takeover on %s." % [action.player_id, target_id],
		mutations,
		detail_lines
	)

func _execute_expedition(match_state: MatchState, action: GameAction, permission_granted: bool) -> Dictionary:
	var source_vertex_id := String(action.payload.get("source_vertex_id", ""))
	var route_vertex_ids: Array[String] = []
	for vertex_id in Array(action.payload.get("route_vertex_ids", [])):
		route_vertex_ids.append(String(vertex_id))
	var route_analysis := DomainRulesHelper.analyze_route(match_state, action.player_id, source_vertex_id, route_vertex_ids)
	if bool(route_analysis.get("permission_required", false)) and not permission_granted:
		return _create_pending_permission_request(match_state, action, route_analysis)
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var cost := Dictionary(route_analysis.get("costs", {}))
	DomainRulesHelper.pay_cost(player_state, cost)
	var detail_lines := [
		"Expedition route: %s." % " -> ".join(Array(route_analysis.get("route_vertex_ids", []))),
		"Expedition cost paid: %s." % JSON.stringify(cost),
	]
	for guard_post_id in Array(route_analysis.get("toll_guard_post_ids", [])):
		var owner_id := _find_building_owner(match_state, String(guard_post_id))
		if owner_id == "":
			continue
		var owner_state: PlayerState = match_state.get_player_state(owner_id)
		var building: BuildingState = owner_state.buildings[String(guard_post_id)]
		building.stored_toll_ou += 1
		detail_lines.append("Toll stored: %s now holds %d OU." % [guard_post_id, building.stored_toll_ou])
	return {
		"summary": "%s completed an expedition to %s." % [action.player_id, String(route_analysis.get("destination_vertex_id", ""))],
		"mutations": [
			{"path": "player_states.%s.resource_state.amounts" % action.player_id, "value": player_state.resource_state.amounts.duplicate(true)},
		],
		"detail_lines": detail_lines,
	}

func _execute_exploratory_campaign(match_state: MatchState, action: GameAction, permission_granted: bool) -> Dictionary:
	var execution := _execute_conquest_campaign(match_state, action, permission_granted)
	if bool(execution.get("pending_permission_request", false)):
		return execution
	var detail_lines: Array[String] = Array(execution.get("detail_lines", [])).duplicate()
	detail_lines.append("Exploratory campaigns are the ruin-only entry point into sentinel combat.")
	execution["summary"] = "%s launched an exploratory campaign." % action.player_id
	execution["detail_lines"] = detail_lines
	return execution

func _execute_conquest_campaign(match_state: MatchState, action: GameAction, permission_granted: bool) -> Dictionary:
	var source_vertex_id := String(action.payload.get("source_vertex_id", ""))
	var target_vertex_id := String(action.payload.get("target_vertex_id", ""))
	var route_vertex_ids: Array[String] = []
	for vertex_id in Array(action.payload.get("route_vertex_ids", [])):
		route_vertex_ids.append(String(vertex_id))
	var route_analysis := DomainRulesHelper.analyze_route(match_state, action.player_id, source_vertex_id, route_vertex_ids)
	if bool(route_analysis.get("permission_required", false)) and not permission_granted:
		return _create_pending_permission_request(match_state, action, route_analysis)
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var cost := Dictionary(route_analysis.get("costs", {}))
	if not cost.is_empty():
		DomainRulesHelper.pay_cost(player_state, cost)
	_pay_route_tolls(match_state, route_analysis)
	var target_resolution := _resolve_campaign_target(match_state, target_vertex_id)
	var target_kind := String(target_resolution.get("target_kind", ""))
	var target_id := String(target_resolution.get("target_id", ""))
	var target_player_id := String(target_resolution.get("target_player_id", ""))
	if target_kind == "ruin":
		for ruin_id in match_state.board_state.get_ruin_ids():
			var ruin: RuinState = match_state.board_state.get_ruin(ruin_id)
			if ruin != null and ruin.ruin_id == target_id:
				ruin.discovered = true
				break
	var combat := match_state.combat_state
	combat.clear_for_new_combat()
	combat.active = true
	combat.mode = "sentinel" if target_kind == "ruin" else "pvp"
	combat.phase = "participation"
	combat.initiator_player_id = action.player_id
	combat.attacker_player_ids = [action.player_id]
	combat.defender_player_ids = [] if target_kind == "ruin" else [target_player_id]
	combat.target_player_id = target_player_id
	combat.target_kind = target_kind
	combat.target_id = target_id
	combat.target_vertex_id = target_vertex_id
	combat.source_vertex_id = source_vertex_id
	combat.route_vertex_ids = route_vertex_ids.duplicate()
	combat.route_edge_ids = Array(route_analysis.get("route_edge_ids", [])).duplicate()
	combat.return_to_turn_phase = match_state.turn_state.turn_phase
	combat.participation = {
		"selected_by_player": {},
		"prompt_player_ids": [],
		"prompt_index": 0,
		"eligible_reinforcer_ids": _find_neighboring_reinforcers(match_state, action.player_id, target_player_id, source_vertex_id, target_vertex_id),
	}
	var prompt_player_ids: Array[String] = []
	for reinforcer_id in Array(combat.participation.get("eligible_reinforcer_ids", [])):
		prompt_player_ids.append(String(reinforcer_id))
	prompt_player_ids.append(action.player_id)
	if target_player_id != "":
		prompt_player_ids.append(target_player_id)
	combat.participation["prompt_player_ids"] = prompt_player_ids
	combat.current_prompt_player_id = prompt_player_ids[0] if not prompt_player_ids.is_empty() else action.player_id
	for player_id in prompt_player_ids:
		combat.participation["selected_by_player"][player_id] = {
			"combatants": [],
			"squires": [],
			"confirmed": false,
		}
		CombatRulesHelper.ensure_player_creature_records(match_state, String(player_id))
	var detail_lines := [
		"Conquest route: %s." % (" -> ".join(Array(route_analysis.get("route_vertex_ids", []))) if route_vertex_ids.size() > 1 else "%s -> %s" % [source_vertex_id, target_vertex_id]),
		"Conquest target: %s (%s)." % [target_id, target_kind],
	]
	if not cost.is_empty():
		detail_lines.append("Conquest cost paid: %s." % JSON.stringify(cost))
	if match_state.turn_state.combat_pauses_main_timer:
		match_state.turn_state.timer_state.is_paused = true
		match_state.turn_state.timer_state.decision_label = "combat"
	return {
		"summary": "%s launched a conquest campaign against %s." % [action.player_id, target_id],
		"mutations": [
			{"path": "combat_state", "value": combat.to_dictionary()},
			{"path": "turn_state.timer_state.is_paused", "value": match_state.turn_state.timer_state.is_paused},
			{"path": "player_states.%s.resource_state.amounts" % action.player_id, "value": player_state.resource_state.amounts.duplicate(true)},
		],
		"detail_lines": detail_lines,
	}

func _resolve_campaign_target(match_state: MatchState, target_vertex_id: String) -> Dictionary:
	var target_ref := DomainRulesHelper.get_structure_reference_at_vertex(match_state, target_vertex_id)
	if not target_ref.is_empty():
		var target_kind := String(target_ref.get("kind", ""))
		var target_player_id := String(target_ref.get("owner_player_id", ""))
		var target_data = target_ref.get("data")
		var target_id := ""
		if target_kind == "fortress":
			target_id = String(target_data.fortress_id)
		elif target_kind == "building":
			target_id = String(target_data.building_id)
		return {
			"target_kind": target_kind,
			"target_id": target_id,
			"target_player_id": target_player_id,
		}
	for ruin_id in match_state.board_state.get_ruin_ids():
		var ruin: RuinState = match_state.board_state.get_ruin(ruin_id)
		if ruin != null and ruin.vertex_id == target_vertex_id:
			return {
				"target_kind": "ruin",
				"target_id": ruin_id,
				"target_player_id": "",
			}
	return {}

func _execute_structure_action(match_state: MatchState, action: GameAction, permission_granted: bool) -> Dictionary:
	var structure_type := String(action.payload.get("structure_type", ""))
	var source_vertex_id := String(action.payload.get("source_vertex_id", ""))
	var route_vertex_ids: Array[String] = []
	for vertex_id in Array(action.payload.get("route_vertex_ids", [])):
		route_vertex_ids.append(String(vertex_id))
	var target_kind := "edge" if DomainRulesHelper.is_edge_structure_type(structure_type) else "vertex"
	var target_id := String(action.payload.get("target_%s_id" % target_kind, ""))
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var directly_connected := DomainRulesHelper.is_target_connected_through_owned_structures(match_state, action.player_id, source_vertex_id, target_kind, target_id)
	var route_analysis: Dictionary = {}
	var total_cost := DomainRulesHelper.get_structure_cost(structure_type)
	if not directly_connected:
		route_analysis = DomainRulesHelper.analyze_route(match_state, action.player_id, source_vertex_id, route_vertex_ids)
		if bool(route_analysis.get("permission_required", false)) and not permission_granted:
			return _create_pending_permission_request(match_state, action, route_analysis)
		total_cost = DomainRulesHelper.add_costs(total_cost, Dictionary(route_analysis.get("costs", {})))
	_pay_route_tolls(match_state, route_analysis)
	DomainRulesHelper.pay_cost(player_state, total_cost)
	var mutations: Array[Dictionary] = [
		{"path": "player_states.%s.resource_state.amounts" % action.player_id, "value": player_state.resource_state.amounts.duplicate(true)},
	]
	var detail_lines := [
		"%s paid %s." % [action.player_id, JSON.stringify(total_cost)],
	]
	if not route_analysis.is_empty():
		detail_lines.append("Expedition route: %s." % " -> ".join(Array(route_analysis.get("route_vertex_ids", []))))
	if action.action_type == ActionTypes.UPGRADE_STRUCTURE:
		var fortress_ref := DomainRulesHelper.get_structure_reference_at_vertex(match_state, target_id)
		var fortress = fortress_ref.get("data")
		fortress.fortress_type = structure_type
		fortress.defense_value = DomainRulesHelper.get_structure_defense(structure_type)
		if structure_type == "tower":
			_grant_starting_resources_for_tower(match_state, player_state, fortress)
		detail_lines.append("%s upgraded %s to %s." % [action.player_id, fortress.fortress_id, structure_type])
		mutations.append({"path": "player_states.%s.fortresses.%s" % [action.player_id, fortress.fortress_id], "value": fortress.to_dictionary()})
	else:
		match structure_type:
			"wall", "bridge", "guard_post":
				var building := BuildingState.new()
				building.building_id = "%s_%s_%d" % [action.player_id, structure_type, player_state.buildings.size() + 1]
				building.owner_player_id = action.player_id
				building.building_type = structure_type
				building.defense_value = DomainRulesHelper.get_structure_defense(structure_type)
				if target_kind == "edge":
					building.edge_id = target_id
					match_state.board_state.get_edge(target_id).occupant_building_id = building.building_id
					mutations.append({"path": "board_state.edges.%s.occupant_building_id" % target_id, "value": building.building_id})
				else:
					building.vertex_id = target_id
					match_state.board_state.get_vertex(target_id).occupant_building_id = building.building_id
					mutations.append({"path": "board_state.vertices.%s.occupant_building_id" % target_id, "value": building.building_id})
				player_state.buildings[building.building_id] = building
				mutations.append({"path": "player_states.%s.buildings.%s" % [action.player_id, building.building_id], "value": building.to_dictionary()})
				detail_lines.append("%s built %s at %s." % [action.player_id, structure_type, target_id])
			"camp":
				var fortress := FortressState.new()
				fortress.fortress_id = "%s_fortress_%d" % [action.player_id, player_state.fortresses.size() + 1]
				fortress.owner_player_id = action.player_id
				fortress.vertex_id = target_id
				fortress.fortress_type = "camp"
				fortress.defense_value = DomainRulesHelper.get_structure_defense("camp")
				MatchRulesHelper.configure_default_production_choices(match_state, fortress)
				MatchRulesHelper.apply_fortress_production_choices(fortress, Dictionary(action.payload.get("production_choices", {})))
				player_state.fortresses[fortress.fortress_id] = fortress
				match_state.board_state.get_vertex(target_id).occupant_building_id = fortress.fortress_id
				mutations.append({"path": "board_state.vertices.%s.occupant_building_id" % target_id, "value": fortress.fortress_id})
				mutations.append({"path": "player_states.%s.fortresses.%s" % [action.player_id, fortress.fortress_id], "value": fortress.to_dictionary()})
				detail_lines.append("%s built camp %s at %s." % [action.player_id, fortress.fortress_id, target_id])
	var suppression := {"detail_lines": [], "captured_ids": [], "destroyed_ids": [], "largest_siege_size": 0}
	if ["wall", "bridge"].has(structure_type):
		suppression = DomainRulesHelper.apply_tactical_suppression(match_state, action.player_id)
		player_state.setup_assets["largest_siege_size"] = max(int(player_state.setup_assets.get("largest_siege_size", 0)), int(suppression.get("largest_siege_size", 0)))
		for detail_line in Array(suppression.get("detail_lines", [])):
			detail_lines.append(String(detail_line))
		var paladin_award := _award_paladin_for_relic_capture(match_state, action.player_id, Array(suppression.get("transferred_relic_ids", [])))
		detail_lines.append_array(Array(paladin_award.get("detail_lines", [])))
		mutations.append_array(Array(paladin_award.get("mutations", [])))
		if not Array(suppression.get("captured_fortress_ids", [])).is_empty() or not Array(suppression.get("destroyed_fortress_ids", [])).is_empty():
			if MatchRulesHelper.claim_banner(player_state, "merciless"):
				detail_lines.append("%s claimed Merciless after a tactical suppression that involved an enemy fortress." % action.player_id)
				mutations.append({
					"path": "player_states.%s.banner_state.claimed_banner_ids" % action.player_id,
					"value": player_state.banner_state.claimed_banner_ids.duplicate(),
				})
	return {
		"summary": "%s resolved %s %s." % [action.player_id, action.action_type, structure_type],
		"mutations": mutations,
		"detail_lines": detail_lines,
	}

func _create_pending_permission_request(match_state: MatchState, action: GameAction, route_analysis: Dictionary) -> Dictionary:
	match_state.turn_state.pending_permission_request = {
		"acting_player_id": action.player_id,
		"requesting_action_type": action.action_type,
		"payload": action.payload.duplicate(true),
		"bridge_owner_ids": Array(route_analysis.get("permission_owner_ids", [])).duplicate(),
		"decision_by_owner": {},
		"route_vertex_ids": Array(route_analysis.get("route_vertex_ids", [])).duplicate(),
		"route_edge_ids": Array(route_analysis.get("route_edge_ids", [])).duplicate(),
	}
	match_state.turn_state.timer_state.is_paused = true
	match_state.turn_state.timer_state.decision_label = "bridge_permission"
	return {
		"summary": "Bridge permission requested for the expedition route.",
		"mutations": [
			{"path": "turn_state.pending_permission_request", "value": match_state.turn_state.pending_permission_request.duplicate(true)},
			{"path": "turn_state.timer_state.is_paused", "value": true},
			{"path": "turn_state.timer_state.decision_label", "value": "bridge_permission"},
		],
		"detail_lines": [
			"Permission required from: %s." % ", ".join(Array(route_analysis.get("permission_owner_ids", []))),
			"Requested route: %s." % " -> ".join(Array(route_analysis.get("route_vertex_ids", []))),
		],
		"pending_permission_request": true,
	}

func _pay_route_tolls(match_state: MatchState, route_analysis: Dictionary) -> void:
	for guard_post_id in Array(route_analysis.get("toll_guard_post_ids", [])):
		var owner_id := _find_building_owner(match_state, String(guard_post_id))
		if owner_id == "":
			continue
		var owner_state: PlayerState = match_state.get_player_state(owner_id)
		var building: BuildingState = owner_state.buildings[String(guard_post_id)]
		building.stored_toll_ou += 1

func _find_building_owner(match_state: MatchState, building_id: String) -> String:
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.buildings.has(building_id):
			return player_id
	return ""

func _find_neighboring_reinforcers(match_state: MatchState, initiator_player_id: String, defender_player_id: String, source_vertex_id: String, target_vertex_id: String) -> Array[String]:
	var candidates: Array[String] = []
	for player_id in match_state.get_player_ids():
		if player_id == initiator_player_id or player_id == defender_player_id:
			continue
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for fortress_id in player_state.fortresses.keys():
			var fortress: FortressState = player_state.fortresses[fortress_id]
			var source_distance := BoardGraphUtilities.distance_in_number_of_paths(match_state.board_state, source_vertex_id, fortress.vertex_id)
			var target_distance := BoardGraphUtilities.distance_in_number_of_paths(match_state.board_state, target_vertex_id, fortress.vertex_id)
			if (source_distance >= 0 and source_distance <= 2) or (target_distance >= 0 and target_distance <= 2):
				candidates.append(player_id)
				break
	candidates.sort()
	return candidates

func _validate_participation_selection(match_state: MatchState, player_id: String) -> String:
	var combat := match_state.combat_state
	var selection := Dictionary(Dictionary(combat.participation.get("selected_by_player", {})).get(player_id, {}))
	var combatants := Array(selection.get("combatants", []))
	var squires := Array(selection.get("squires", []))
	if combat.defender_player_ids.has(player_id):
		if combatants.size() > 1 or squires.size() > 1:
			return "Defenders may send at most 1 combatant and 1 squire."
		return ""
	var eligible_reinforcers: Array = Array(combat.participation.get("eligible_reinforcer_ids", []))
	var attacking_selection := Dictionary(Dictionary(combat.participation.get("selected_by_player", {})).get(combat.initiator_player_id, {}))
	var attack_combatants := Array(attacking_selection.get("combatants", []))
	var attack_squires := Array(attacking_selection.get("squires", []))
	var reinforcer_player_id := _selected_reinforcer_player_id(combat)
	if player_id != combat.initiator_player_id:
		if combatants.size() > 1 or squires.size() > 1:
			return "A reinforcing kingdom may send at most 1 combatant and 1 squire."
		return ""
	if reinforcer_player_id != "":
		if attack_combatants.size() > 1 or attack_squires.size() > 1:
			return "With reinforcement, the initiator may send at most 1 combatant and 1 squire."
		return ""
	if not eligible_reinforcers.is_empty() and combatants.size() < 2 and player_id == combat.initiator_player_id:
		return "The initiator may fight alone only after no neighboring kingdom reinforces."
	if combatants.size() < 2:
		return "A solo attack requires at least 2 combatants."
	if combatants.size() > 2 or squires.size() > 2:
		return "A solo attack may send at most 2 combatants and 2 squires."
	return ""

func _selected_reinforcer_player_id(combat: CombatState) -> String:
	for player_id in Array(Dictionary(combat.participation.get("selected_by_player", {})).keys()):
		if player_id == combat.initiator_player_id:
			continue
		if combat.defender_player_ids.has(String(player_id)):
			continue
		var selection := Dictionary(combat.participation["selected_by_player"][player_id])
		if not Array(selection.get("combatants", [])).is_empty() or not Array(selection.get("squires", [])).is_empty():
			return String(player_id)
	return ""

func _attacking_combatant_total(combat: CombatState) -> int:
	var total := 0
	for player_id in Dictionary(combat.participation.get("selected_by_player", {})).keys():
		if combat.defender_player_ids.has(String(player_id)):
			continue
		var selection := Dictionary(combat.participation["selected_by_player"][player_id])
		total += Array(selection.get("combatants", [])).size()
	return total

func _advance_participation_prompt(match_state: MatchState, detail_lines: Array[String]) -> bool:
	var combat := match_state.combat_state
	var prompt_player_ids: Array = Array(combat.participation.get("prompt_player_ids", []))
	var next_index := int(combat.participation.get("prompt_index", 0)) + 1
	combat.participation["prompt_index"] = next_index
	if next_index < prompt_player_ids.size():
		combat.current_prompt_player_id = String(prompt_player_ids[next_index])
		detail_lines.append("Prompt passed to %s for participation." % combat.current_prompt_player_id)
		return true
	return false

func _prepare_bravery_phase(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	_build_combat_participants(match_state)
	combat.phase = "bravery"
	var bravery_remaining_by_participant := {}
	var player_prompt_ids: Array[String] = []
	for participant_id in combat.participant_states.keys():
		var participant := Dictionary(combat.participant_states[participant_id])
		var owner_player_id := String(participant.get("owner_player_id", ""))
		if owner_player_id == "":
			continue
		bravery_remaining_by_participant[participant_id] = int(participant.get("bravery", 0))
		if not player_prompt_ids.has(owner_player_id):
			player_prompt_ids.append(owner_player_id)
	combat.pending_context["bravery_remaining_by_participant"] = bravery_remaining_by_participant
	combat.pending_context["bravery_prompt_player_ids"] = player_prompt_ids
	combat.pending_context["bravery_prompt_index"] = 0
	combat.current_prompt_player_id = player_prompt_ids[0] if not player_prompt_ids.is_empty() else combat.initiator_player_id
	detail_lines.append("Bravery allocation began.")

func _advance_bravery_prompt(match_state: MatchState) -> bool:
	var combat := match_state.combat_state
	var prompt_ids: Array = Array(combat.pending_context.get("bravery_prompt_player_ids", []))
	var next_index := int(combat.pending_context.get("bravery_prompt_index", 0)) + 1
	combat.pending_context["bravery_prompt_index"] = next_index
	if next_index < prompt_ids.size():
		combat.current_prompt_player_id = String(prompt_ids[next_index])
		return true
	return false

func _prepare_betting_or_begin_combat(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	var bettor_ids: Array[String] = []
	for player_id in match_state.get_player_ids():
		if combat.attacker_player_ids.has(player_id) or combat.defender_player_ids.has(player_id):
			continue
		bettor_ids.append(player_id)
	bettor_ids.sort()
	if bettor_ids.is_empty():
		_begin_combat_turn_order(match_state, detail_lines)
		return
	combat.phase = "betting_round_1"
	combat.betting_round = 1
	combat.betting_turn_player_ids = bettor_ids.duplicate()
	combat.betting_turn_index = 0
	combat.current_prompt_player_id = bettor_ids[0]
	detail_lines.append("PVP betting round 1 opened.")

func _advance_betting_prompt(match_state: MatchState) -> void:
	var combat := match_state.combat_state
	combat.betting_turn_index += 1
	if combat.betting_turn_index < combat.betting_turn_player_ids.size():
		combat.current_prompt_player_id = combat.betting_turn_player_ids[combat.betting_turn_index]
		return
	if combat.phase == "betting_round_1":
		var second_round_ids: Array[String] = []
		for player_id in combat.betting_turn_player_ids:
			if combat.bets_by_player.has(player_id):
				second_round_ids.append(String(player_id))
		if second_round_ids.is_empty():
			var detail_lines: Array[String] = []
			_begin_combat_turn_order(match_state, detail_lines)
			return
		combat.phase = "betting_round_2"
		combat.betting_round = 2
		combat.betting_turn_player_ids = second_round_ids
		combat.betting_turn_index = 0
		combat.current_prompt_player_id = second_round_ids[0]
		return
	var detail_lines: Array[String] = []
	_begin_combat_turn_order(match_state, detail_lines)

func _build_combat_participants(match_state: MatchState) -> void:
	var combat := match_state.combat_state
	combat.participant_states.clear()
	combat.participants_by_side = {"attackers": [], "defenders": []}
	var selections := Dictionary(combat.participation.get("selected_by_player", {}))
	var attacker_ids: Array[String] = []
	for player_id in selections.keys():
		var owner_id := String(player_id)
		var selection := Dictionary(selections[player_id])
		var is_defender := combat.defender_player_ids.has(owner_id)
		var side := "defenders" if is_defender else "attackers"
		var role := "guardian" if is_defender else "combatant"
		var selected_creatures: Array[String] = []
		selected_creatures.append_array(Array(selection.get("combatants", [])))
		selected_creatures.append_array(Array(selection.get("squires", [])))
		if not is_defender:
			CombatRulesHelper.auto_equip_artifacts(match_state, owner_id, selected_creatures)
			if not combat.attacker_player_ids.has(owner_id) and not selected_creatures.is_empty():
				combat.attacker_player_ids.append(owner_id)
		for creature_id in Array(selection.get("combatants", [])):
			var participant := CombatRulesHelper.build_participant_from_creature(match_state, owner_id, String(creature_id), side, role)
			combat.participant_states[participant["participant_id"]] = participant
			var side_ids: Array[String] = Array(combat.participants_by_side.get(side, [])).duplicate()
			side_ids.append(String(participant["participant_id"]))
			combat.participants_by_side[side] = side_ids
		for creature_id in Array(selection.get("squires", [])):
			var participant := CombatRulesHelper.build_participant_from_creature(match_state, owner_id, String(creature_id), side, "squire")
			combat.participant_states[participant["participant_id"]] = participant
			var squire_side_ids: Array[String] = Array(combat.participants_by_side.get(side, [])).duplicate()
			squire_side_ids.append(String(participant["participant_id"]))
			combat.participants_by_side[side] = squire_side_ids
	if combat.mode == "sentinel":
		var sentinel_definition_id := _draw_or_reuse_sentinel(match_state)
		var sentinel := CombatRulesHelper.build_sentinel_participant(match_state, sentinel_definition_id)
		combat.participant_states[sentinel["participant_id"]] = sentinel
		var defender_ids: Array[String] = Array(combat.participants_by_side.get("defenders", [])).duplicate()
		defender_ids.append(String(sentinel["participant_id"]))
		combat.participants_by_side["defenders"] = defender_ids

func _draw_or_reuse_sentinel(match_state: MatchState) -> String:
	var combat := match_state.combat_state
	if combat.pending_context.has("sentinel_definition_id"):
		return String(combat.pending_context["sentinel_definition_id"])
	var sentinel_card_instance_id := ""
	if not Array(match_state.common_decks.get("sentinel_draw_pile", [])).is_empty():
		sentinel_card_instance_id = String(match_state.common_decks["sentinel_draw_pile"].pop_front())
	var sentinel_definition_id := "sentinel_watch"
	if sentinel_card_instance_id != "":
		var card_state: CardState = match_state.card_states.get(sentinel_card_instance_id)
		if card_state != null:
			sentinel_definition_id = card_state.definition_id
			card_state.zone = "common_cemetery"
			match_state.common_decks["common_cemetery"].append(sentinel_card_instance_id)
	combat.pending_context["sentinel_definition_id"] = sentinel_definition_id
	return sentinel_definition_id

func _begin_combat_turn_order(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	if _living_participant_ids(combat, "defenders").is_empty() and combat.mode == "pvp" and combat.target_kind in ["fortress", "building"]:
		combat.phase = "structure_attack"
		combat.current_prompt_player_id = combat.initiator_player_id
		var living_attackers := _living_participant_ids(combat, "attackers")
		combat.active_participant_id = living_attackers[0] if not living_attackers.is_empty() else ""
		detail_lines.append("No defending creatures joined. Attackers proceed directly to structure combat.")
		return
	var initiative_groups: Dictionary = {}
	for participant_id in combat.participant_states.keys():
		var participant := Dictionary(combat.participant_states[participant_id])
		if bool(participant.get("defeated", false)):
			continue
		var agility := CombatRulesHelper.get_agility(participant)
		if not initiative_groups.has(agility):
			initiative_groups[agility] = []
		initiative_groups[agility].append(String(participant_id))
	var agility_values := initiative_groups.keys()
	agility_values.sort()
	agility_values.reverse()
	var pending_groups: Array[Dictionary] = []
	for agility in agility_values:
		var ids: Array[String] = Array(initiative_groups[agility]).duplicate()
		ids.sort()
		pending_groups.append({"agility": agility, "ids": ids})
	combat.pending_context["initiative_pending_groups"] = pending_groups
	combat.turn_order.clear()
	_continue_initiative_resolution(match_state, detail_lines)

func _continue_initiative_resolution(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	var pending_groups: Array = Array(combat.pending_context.get("initiative_pending_groups", []))
	while not pending_groups.is_empty():
		var group := Dictionary(pending_groups.pop_front())
		var ids: Array[String] = Array(group.get("ids", [])).duplicate()
		if ids.size() <= 1:
			if ids.size() == 1:
				combat.turn_order.append(String(ids[0]))
			continue
		var light_owner := CombatRulesHelper.find_light_of_destiny_owner(match_state)
		if light_owner != "":
			combat.phase = "tie_prompt"
			combat.current_prompt_player_id = light_owner
			combat.tie_break_state = {
				"purpose": "initiative_order",
				"candidate_ids": ids,
				"selected_prefix": combat.turn_order.duplicate(),
				"remaining_groups": pending_groups.duplicate(true),
			}
			detail_lines.append("Light of Destiny must resolve an initiative tie.")
			return
		var rolled_order := _resolve_ids_with_d20(ids, detail_lines)
		combat.turn_order.append_array(rolled_order)
	combat.pending_context.erase("initiative_pending_groups")
	if combat.turn_order.is_empty():
		_finalize_combat(match_state, "defenders", detail_lines)
		return
	combat.combat_round = 1
	combat.phase = "combat_round"
	_begin_participant_subturn(match_state, combat.turn_order[0], detail_lines)

func _resolve_ids_with_d20(candidate_ids: Array[String], detail_lines: Array[String]) -> Array[String]:
	var ordered: Array[String] = []
	var remaining: Array[String] = candidate_ids.duplicate()
	while not remaining.is_empty():
		var best_roll := -1
		var best_id := ""
		var tied_ids: Array[String] = []
		for candidate_id in remaining:
			var roll := _random_provider.next_int(1, 20)
			detail_lines.append("Tie-break 1D20: %s rolled %d." % [candidate_id, roll])
			if roll > best_roll:
				best_roll = roll
				best_id = candidate_id
				tied_ids = [candidate_id]
			elif roll == best_roll:
				tied_ids.append(candidate_id)
		if tied_ids.size() > 1:
			best_id = _resolve_ids_with_d20(tied_ids, detail_lines)[0]
		ordered.append(best_id)
		remaining.erase(best_id)
	return ordered

func _begin_participant_subturn(match_state: MatchState, participant_id: String, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	participant = CombatRulesHelper.reset_subturn_state(participant)
	combat.participant_states[participant_id] = participant
	combat.active_participant_id = participant_id
	combat.active_side = String(participant.get("side", ""))
	combat.current_prompt_player_id = String(participant.get("controller_player_id", ""))
	combat.phase = "combat_round"
	detail_lines.append("Combat turn: %s acts for %s." % [participant.get("name", participant_id), combat.current_prompt_player_id])

func _mark_subturn_action_used(combat: CombatState, participant_id: String, action_key: String) -> void:
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	var actions_taken: Array[String] = Array(participant.get("actions_taken_this_subturn", [])).duplicate()
	if not actions_taken.has(action_key):
		actions_taken.append(action_key)
	participant["actions_taken_this_subturn"] = actions_taken
	combat.participant_states[participant_id] = participant

func _check_combat_victory(match_state: MatchState, detail_lines: Array[String]) -> bool:
	var combat := match_state.combat_state
	var living_attackers := _living_participant_ids(combat, "attackers")
	var living_defenders := _living_participant_ids(combat, "defenders")
	if living_defenders.is_empty():
		if combat.mode == "pvp" and combat.target_kind in ["fortress", "building"]:
			combat.phase = "structure_attack"
			combat.current_prompt_player_id = combat.initiator_player_id
			combat.active_participant_id = living_attackers[0] if not living_attackers.is_empty() else ""
			detail_lines.append("Attackers won creature combat and now proceed to structure attack.")
			return true
		if combat.mode == "sentinel":
			_prepare_sentinel_spoils(match_state, detail_lines)
			return true
		_finalize_combat(match_state, "attackers", detail_lines)
		return true
	if living_attackers.is_empty():
		_finalize_combat(match_state, "defenders", detail_lines)
		return true
	return false

func _living_participant_ids(combat: CombatState, side: String) -> Array[String]:
	var living: Array[String] = []
	for participant_id in Array(combat.participants_by_side.get(side, [])):
		var participant := Dictionary(combat.participant_states.get(String(participant_id), {}))
		if not bool(participant.get("defeated", false)) and not bool(participant.get("fled", false)):
			living.append(String(participant_id))
	return living

func _finish_current_subturn(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	if combat.active_participant_id == "":
		return
	var participant := Dictionary(combat.participant_states.get(combat.active_participant_id, {}))
	participant = CombatRulesHelper.finish_subturn(participant)
	combat.participant_states[combat.active_participant_id] = participant
	detail_lines.append("End of %s's sub-turn." % participant.get("name", combat.active_participant_id))

func advance_combat_turn(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	if _check_combat_victory(match_state, detail_lines):
		return
	var living_turn_order: Array[String] = []
	for participant_id in combat.turn_order:
		var participant := Dictionary(combat.participant_states.get(String(participant_id), {}))
		if participant.is_empty() or bool(participant.get("defeated", false)) or bool(participant.get("fled", false)):
			continue
		living_turn_order.append(String(participant_id))
	if living_turn_order.is_empty():
		_finalize_combat(match_state, "defenders", detail_lines)
		return
	var current_index := living_turn_order.find(combat.active_participant_id)
	var next_index := (current_index + 1) % living_turn_order.size()
	if next_index == 0:
		combat.combat_round += 1
	_begin_participant_subturn(match_state, living_turn_order[next_index], detail_lines)

func _prepare_sentinel_spoils(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	combat.phase = "treasure_resolution"
	combat.current_prompt_player_id = combat.initiator_player_id
	var reinforcer_player_id := _selected_reinforcer_player_id(combat)
	var relic_owner_id := combat.initiator_player_id
	var treasure_owner_id := reinforcer_player_id if reinforcer_player_id != "" else combat.initiator_player_id
	combat.pending_spoils = {
		"relic_owner_player_id": relic_owner_id,
		"treasure_owner_player_id": treasure_owner_id,
	}
	if not Array(match_state.common_decks.get("relic_draw_pile", [])).is_empty():
		var relic_card_instance_id: String = match_state.common_decks["relic_draw_pile"].pop_front()
		var relic_card_state: CardState = match_state.card_states.get(relic_card_instance_id)
		if relic_card_state != null:
			match_state.get_player_state(relic_owner_id).relic_state.relic_ids.append(relic_card_state.definition_id)
			combat.pending_spoils["relic_definition_id"] = relic_card_state.definition_id
			detail_lines.append("Sentinel relic %s goes to %s." % [relic_card_state.definition_id, relic_owner_id])
			var paladin_award := _award_paladin_for_relic_capture(match_state, relic_owner_id, [relic_card_state.definition_id])
			detail_lines.append_array(Array(paladin_award.get("detail_lines", [])))
	detail_lines.append("Treasure owner: %s." % treasure_owner_id)

func _award_victory_bravery(match_state: MatchState, side: String) -> void:
	var combat := match_state.combat_state
	for participant_id in _living_participant_ids(combat, side):
		var participant := Dictionary(combat.participant_states.get(participant_id, {}))
		if bool(participant.get("is_sentinel", false)) or bool(participant.get("is_structure", false)):
			continue
		participant["bravery"] = int(participant.get("bravery", 0)) + 1
		combat.participant_states[participant_id] = participant

func _apply_structure_takeover_after_combat(match_state: MatchState, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	var loser_player_id := combat.target_player_id
	var outcome := {}
	if combat.target_kind == "fortress":
		outcome = DomainRulesHelper.apply_frame_takeover(match_state, combat.initiator_player_id, loser_player_id, "fortress", combat.target_id, false)
	elif combat.target_kind == "building":
		outcome = DomainRulesHelper.apply_frame_takeover(match_state, combat.initiator_player_id, loser_player_id, "building", combat.target_id, false)
	elif combat.target_kind == "ruin":
		outcome = DomainRulesHelper.apply_frame_takeover(match_state, combat.initiator_player_id, "", "ruin", combat.target_id, true)
	for line in Array(outcome.get("detail_lines", [])):
		detail_lines.append(String(line))
	var paladin_award := _award_paladin_for_relic_capture(match_state, combat.initiator_player_id, Array(outcome.get("transferred_relic_ids", [])))
	detail_lines.append_array(Array(paladin_award.get("detail_lines", [])))
	detail_lines.append("Takeover applied for %s." % combat.target_id)

func _finalize_combat(match_state: MatchState, winner_side: String, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	if winner_side == "attackers":
		_award_victory_bravery(match_state, "attackers")
	_resolve_betting_table(match_state, winner_side, detail_lines)
	for participant_id in combat.participant_states.keys():
		var participant := Dictionary(combat.participant_states[participant_id])
		if bool(participant.get("is_sentinel", false)):
			continue
		if bool(participant.get("defeated", false)):
			participant["collapsed"] = true
			participant["collapse_turns_remaining"] = 2 if int(participant.get("bravery", 0)) >= 3 else 3
		participant = CombatRulesHelper.reset_combat_markers(participant)
		combat.participant_states[participant_id] = participant
		CombatRulesHelper.restore_creature_record_from_participant(match_state, participant)
	match_state.turn_state.timer_state.is_paused = false
	match_state.turn_state.timer_state.decision_label = ""
	match_state.turn_state.turn_phase = combat.return_to_turn_phase
	combat.clear_for_new_combat()
	detail_lines.append("Combat ended. Control returned to %s phase." % match_state.turn_state.turn_phase)

func _resolve_betting_table(match_state: MatchState, winner_side: String, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	if combat.bets_by_player.is_empty():
		return
	var winner_gold := 0
	var loser_gold := 0
	for player_id in combat.bets_by_player.keys():
		var bet := Dictionary(combat.bets_by_player[player_id])
		var gold_value := CombatRulesHelper.compute_bet_gold_value(Dictionary(bet.get("resources", {})))
		if String(bet.get("side", "")) == winner_side:
			winner_gold += gold_value
		else:
			loser_gold += gold_value
	var distributable_gold: int = mini(winner_gold, loser_gold)
	for player_id in combat.bets_by_player.keys():
		var bet := Dictionary(combat.bets_by_player[player_id])
		var player_state: PlayerState = match_state.get_player_state(String(player_id))
		var resources := Dictionary(bet.get("resources", {}))
		if String(bet.get("side", "")) != winner_side:
			detail_lines.append("%s lost the combat bet." % player_id)
			continue
		for resource_id in resources.keys():
			player_state.resource_state.amounts[String(resource_id)] = int(player_state.resource_state.amounts.get(String(resource_id), 0)) + int(resources[resource_id])
		var own_gold := CombatRulesHelper.compute_bet_gold_value(resources)
		var bonus_gold := 0 if winner_gold <= 0 else int(floor(float(distributable_gold * own_gold) / float(winner_gold)))
		player_state.resource_state.amounts["OU"] = int(player_state.resource_state.amounts.get("OU", 0)) + bonus_gold
		detail_lines.append("%s recovered the stake and gained %d OU from the table." % [player_id, bonus_gold])

func _apply_tie_choice(match_state: MatchState, chosen_option_id: String, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	var tie_state := Dictionary(combat.tie_break_state)
	match String(tie_state.get("purpose", "")):
		"initiative_order":
			var candidate_ids: Array[String] = Array(tie_state.get("candidate_ids", [])).duplicate()
			var ordered_candidates: Array[String] = [chosen_option_id]
			for candidate_id in candidate_ids:
				if String(candidate_id) != chosen_option_id:
					ordered_candidates.append(String(candidate_id))
			combat.turn_order = Array(tie_state.get("selected_prefix", [])).duplicate()
			combat.turn_order.append_array(ordered_candidates)
			combat.pending_context["initiative_pending_groups"] = Array(tie_state.get("remaining_groups", [])).duplicate(true)
			combat.tie_break_state.clear()
			detail_lines.append("Initiative tie winner chosen: %s." % chosen_option_id)
			_continue_initiative_resolution(match_state, detail_lines)
		"flee_destination":
			var participant_id := String(tie_state.get("participant_id", ""))
			combat.tie_break_state.clear()
			_complete_flee(match_state, participant_id, chosen_option_id, detail_lines)

func _complete_flee(match_state: MatchState, participant_id: String, fortress_id: String, detail_lines: Array[String]) -> void:
	var combat := match_state.combat_state
	var participant := Dictionary(combat.participant_states.get(participant_id, {}))
	participant["fled"] = true
	participant["collapsed"] = true
	participant["collapse_turns_remaining"] = 2 if int(participant.get("bravery", 0)) >= 3 else 3
	combat.participant_states[participant_id] = participant
	var owner_player_id := String(participant.get("owner_player_id", ""))
	var player_state: PlayerState = match_state.get_player_state(owner_player_id)
	var record := Dictionary(player_state.creature_records.get(String(participant.get("card_instance_id", "")), {}))
	if fortress_id != "":
		record["location_kind"] = "fortress"
		record["location_id"] = fortress_id
		detail_lines.append("%s fled to fortress %s collapsed." % [participant.get("name", participant_id), fortress_id])
	elif CombatRulesHelper.has_dungeon_space(match_state, owner_player_id):
		record["location_kind"] = "dungeon"
		record["location_id"] = "dungeon"
		detail_lines.append("%s fled to the dungeon collapsed." % participant.get("name", participant_id))
	player_state.creature_records[String(participant.get("card_instance_id", ""))] = record
	_finish_current_subturn(match_state, detail_lines)
	advance_combat_turn(match_state, detail_lines)

func _resolve_expire_turn_timer(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var detail_lines := ["Turn timer expired for %s." % action.player_id]
	match_state.turn_state.timer_state.remaining_seconds = 0
	match_state.turn_state.timer_state.expired = true
	match_state.turn_state.timer_state.is_paused = false
	while (
		player_state.deck_state.hand_card_ids.size() > match_state.turn_state.hand_size_target_at_turn_end
		and match_state.turn_state.mandatory_cards_used_this_turn < 2
	):
		var random_index := _random_provider.next_int(0, player_state.deck_state.hand_card_ids.size() - 1)
		var sold_card_id: String = player_state.deck_state.hand_card_ids[random_index]
		player_state.deck_state.hand_card_ids.remove_at(random_index)
		match_state.common_decks["common_cemetery"].append(sold_card_id)
		player_state.resource_state.amounts["OU"] = int(player_state.resource_state.amounts.get("OU", 0)) + 1
		match_state.turn_state.mandatory_cards_used_this_turn += 1
		var sold_card_state: CardState = match_state.card_states.get(sold_card_id)
		if sold_card_state:
			sold_card_state.zone = "common_cemetery"
			sold_card_state.owner_player_id = action.player_id
		detail_lines.append(
			"Auto-resolution: sold %s to the common cemetery for 1 OU." % sold_card_id
		)
	if match_state.turn_state.mandatory_cards_used_this_turn >= 2:
		match_state.turn_state.turn_phase = "end_turn_ready"
	return _build_result(
		match_state,
		action,
		"Turn timer expired for %s." % action.player_id,
		[
			{"path": "player_states.%s.deck_state.hand_card_ids" % action.player_id, "value": player_state.deck_state.hand_card_ids.duplicate()},
			{"path": "player_states.%s.resource_state.amounts" % action.player_id, "value": player_state.resource_state.amounts.duplicate(true)},
			{"path": "turn_state.mandatory_cards_used_this_turn", "value": match_state.turn_state.mandatory_cards_used_this_turn},
			{"path": "turn_state.timer_state.expired", "value": true},
			{"path": "turn_state.turn_phase", "value": match_state.turn_state.turn_phase},
		],
		detail_lines
	)

func _resolve_end_turn(match_state: MatchState, action: GameAction) -> StateMutationResult:
	var player_ids: Array[String] = match_state.stage_state.stage_turn_order.duplicate()
	var current_index: int = player_ids.find(action.player_id)
	var next_index: int = (current_index + 1) % player_ids.size()
	var next_player_id: String = player_ids[next_index]
	var reverse_recipient_id: String = player_ids[(current_index - 1 + player_ids.size()) % player_ids.size()]
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	match_state.stage_state.pending_draft_hands_by_recipient[reverse_recipient_id] = player_state.deck_state.hand_card_ids.duplicate()
	match_state.turn_state.turn_number += 1
	var detail_lines := [
		"%s queued a draft pass of %d cards to %s." % [action.player_id, player_state.deck_state.hand_card_ids.size(), reverse_recipient_id],
	]
	if next_index == 0:
		_apply_pending_draft_exchange(match_state, detail_lines)
		if _check_relic_victory(match_state, detail_lines):
			_score_and_finish_match(match_state, detail_lines)
		elif _all_players_at_last_stage_card(match_state):
			if match_state.stage_state.stage_number >= match_state.game_config.stage_count:
				_cleanup_finished_stage(match_state, detail_lines)
				_score_and_finish_match(match_state, detail_lines)
			else:
				_transition_to_next_stage(match_state, detail_lines)
		else:
			match_state.round_state.round_number += 1
			_start_turn_for_player(match_state, player_ids[0], detail_lines)
	else:
		_start_turn_for_player(match_state, next_player_id, detail_lines)
	return _build_result(
		match_state,
		action,
		"%s ended the turn." % action.player_id,
		[
			{"path": "stage_state.pending_draft_hands_by_recipient", "value": match_state.stage_state.pending_draft_hands_by_recipient.duplicate(true)},
			{"path": "turn_state.turn_number", "value": match_state.turn_state.turn_number},
			{"path": "turn_state.active_player_id", "value": match_state.turn_state.active_player_id},
			{"path": "round_state.round_number", "value": match_state.round_state.round_number},
			{"path": "stage_state.stage_name", "value": match_state.stage_state.stage_name},
		],
		detail_lines
	)

func _resolve_order_with_rerolls(match_state: MatchState) -> Array[String]:
	return _resolve_player_order_group(match_state, match_state.get_player_ids())

func _resolve_player_order_group(match_state: MatchState, player_ids: Array[String]) -> Array[String]:
	var rolls_by_player: Dictionary = {}
	var grouped_players: Dictionary = {}
	for player_id in player_ids:
		var roll := _random_provider.next_int(1, 20)
		rolls_by_player[player_id] = roll
		var player_state: PlayerState = match_state.get_player_state(player_id)
		player_state.initiative_roll = roll
		if not grouped_players.has(roll):
			grouped_players[roll] = []
		grouped_players[roll].append(player_id)
	match_state.setup_state.roll_history.append(rolls_by_player.duplicate(true))
	var sorted_rolls: Array = grouped_players.keys()
	sorted_rolls.sort()
	sorted_rolls.reverse()
	var ordered_player_ids: Array[String] = []
	for roll_value in sorted_rolls:
		var group: Array[String] = grouped_players[roll_value]
		if group.size() == 1:
			ordered_player_ids.append(group[0])
		else:
			ordered_player_ids.append_array(_resolve_player_order_group(match_state, group))
	return ordered_player_ids

func advance_setup_phase_by_sequence(match_state: MatchState, completed_phase: String) -> void:
	var setup_state: SetupState = match_state.setup_state
	setup_state.hidden_info_revealed_for_player_id = ""
	match completed_phase:
		"place_camp":
			var placed_count := setup_state.first_fortress_by_player.size()
			if placed_count < setup_state.turn_order.size():
				setup_state.active_player_id = setup_state.turn_order[placed_count]
				setup_state.phase = "place_camp"
				setup_state.current_prompt = "Place the first camp in setup order."
			else:
				setup_state.phase = "choose_relic"
				setup_state.active_player_id = setup_state.turn_order[0]
				setup_state.current_prompt = "Choose one initial relic."
		"choose_relic":
			var chosen_count := setup_state.selected_relic_by_player.size()
			if chosen_count < setup_state.turn_order.size():
				setup_state.active_player_id = setup_state.turn_order[chosen_count]
				setup_state.phase = "choose_relic"
				setup_state.current_prompt = "Choose one initial relic."
			else:
				setup_state.phase = "place_tower"
				setup_state.active_player_id = setup_state.reverse_turn_order[0]
				setup_state.current_prompt = "Place the second fortress as a tower in reverse order."
		"place_tower":
			var tower_count := setup_state.second_fortress_by_player.size()
			if tower_count < setup_state.reverse_turn_order.size():
				setup_state.active_player_id = setup_state.reverse_turn_order[tower_count]
				setup_state.phase = "place_tower"
				setup_state.current_prompt = "Place the second fortress as a tower in reverse order."
			else:
				setup_state.phase = "assign_relic_fortress"
				setup_state.active_player_id = setup_state.turn_order[0]
				setup_state.current_prompt = "Choose which starting fortress holds the initial relic."
		"assign_relic_fortress":
			var assigned_count := setup_state.relic_host_fortress_by_player.size()
			if assigned_count < setup_state.turn_order.size():
				setup_state.active_player_id = setup_state.turn_order[assigned_count]
				setup_state.phase = "assign_relic_fortress"
				setup_state.current_prompt = "Choose which starting fortress holds the initial relic."
			else:
				setup_state.phase = "complete"
				setup_state.active_player_id = setup_state.turn_order[0]

func _grant_starting_resources_for_tower(match_state: MatchState, player_state: PlayerState, fortress: FortressState) -> void:
	for tile in MatchRulesHelper.get_adjacent_tiles_for_fortress(match_state, fortress):
		var resource_id := MatchRulesHelper.get_fortress_resource_for_tile(match_state, player_state, fortress, tile)
		if resource_id == "":
			continue
		player_state.resource_state.amounts[resource_id] = int(player_state.resource_state.amounts.get(resource_id, 0)) + 1

func _begin_stage(
	match_state: MatchState,
	stage_number: int,
	turn_order: Array[String],
	reversed_from_previous_stage: bool,
	detail_lines: Array[String]
) -> void:
	match_state.stage_state.stage_number = stage_number
	match_state.stage_state.stage_name = "stage_%d" % stage_number
	match_state.stage_state.status = "active"
	match_state.stage_state.stage_turn_order = turn_order.duplicate()
	match_state.stage_state.turn_order_reversed_from_previous_stage = reversed_from_previous_stage
	match_state.stage_state.pending_draft_hands_by_recipient.clear()
	match_state.round_state.current_stage_name = match_state.stage_state.stage_name
	match_state.round_state.round_number = 1
	_prepare_standard_deck(match_state, stage_number)
	if match_state.stage_state.totem_tile_id == "":
		match_state.stage_state.totem_tile_id = _choose_random_tile(match_state, "", "")
		detail_lines.append("Totem initialized at %s." % match_state.stage_state.totem_tile_id)
	if match_state.stage_state.storm_tile_id == "":
		match_state.stage_state.storm_tile_id = _choose_random_tile(match_state, match_state.stage_state.totem_tile_id, "")
		detail_lines.append("Storm initialized at %s." % match_state.stage_state.storm_tile_id)
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		player_state.pending_draft_hand_card_ids.clear()
		player_state.deck_state.hand_card_ids.clear()
		_draw_cards_to_player(match_state, player_state, match_state.game_config.initial_stage_hand_size, detail_lines)
	_start_turn_for_player(match_state, turn_order[0], detail_lines)
	match_state.setup_state.current_prompt = "Stage %d begins." % stage_number

func _prepare_standard_deck(match_state: MatchState, stage_number: int) -> void:
	var stage_key := "stage_%d" % stage_number
	match_state.stage_state.active_standard_deck_key = stage_key
	match_state.common_decks["standard_draw_pile"] = []
	var blueprint := match_state.content_catalog.build_standard_stage_blueprint(stage_number)
	for card_blueprint in blueprint:
		var card_state := CardState.new()
		card_state.definition_id = String(card_blueprint.get("definition_id", ""))
		card_state.card_instance_id = "standard_%s_%d" % [card_state.definition_id, match_state.card_states.size() + 1]
		card_state.zone = "standard_draw_pile"
		card_state.owner_player_id = ""
		card_state.stage_level = int(card_blueprint.get("stage_level", stage_number))
		match_state.card_states[card_state.card_instance_id] = card_state
		match_state.common_decks["standard_draw_pile"].append(card_state.card_instance_id)
	match_state.common_decks["standard_draw_pile"] = _random_provider.shuffle_array(match_state.common_decks["standard_draw_pile"])

func _draw_cards_to_player(match_state: MatchState, player_state: PlayerState, count: int, detail_lines: Array[String]) -> void:
	for _index in range(count):
		if Array(match_state.common_decks.get("standard_draw_pile", [])).is_empty():
			return
		var card_instance_id: String = match_state.common_decks["standard_draw_pile"].pop_front()
		player_state.deck_state.hand_card_ids.append(card_instance_id)
		var card_state: CardState = match_state.card_states.get(card_instance_id)
		if card_state:
			card_state.zone = "hand"
			card_state.owner_player_id = player_state.player_id
		detail_lines.append("Card move: %s -> %s hand." % [card_instance_id, player_state.player_id])

func _start_turn_for_player(match_state: MatchState, player_id: String, detail_lines: Array[String]) -> void:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	CombatRulesHelper.decrease_collapse_timers_for_player(match_state, player_id)
	match_state.turn_state.active_player_id = player_id
	match_state.turn_state.turn_phase = "initial_roll"
	match_state.turn_state.hand_size_at_turn_start = player_state.deck_state.hand_card_ids.size()
	match_state.turn_state.hand_size_target_at_turn_end = max(0, match_state.turn_state.hand_size_at_turn_start - 1)
	match_state.turn_state.mandatory_cards_used_this_turn = 0
	match_state.turn_state.initial_roll_total = 0
	match_state.turn_state.initial_roll_d4 = 0
	match_state.turn_state.initial_roll_d8 = 0
	match_state.turn_state.timer_state.started_at_turn_number = match_state.turn_state.turn_number
	match_state.turn_state.timer_state.remaining_seconds = match_state.turn_state.timer_state.max_seconds
	match_state.turn_state.timer_state.is_paused = false
	match_state.turn_state.timer_state.timer_kind = "turn"
	match_state.turn_state.timer_state.decision_label = ""
	match_state.turn_state.timer_state.expired = false
	detail_lines.append(
		"Turn start: %s begins with %d hand cards and must end with %d before the draft pass." % [
			player_id,
			match_state.turn_state.hand_size_at_turn_start,
			match_state.turn_state.hand_size_target_at_turn_end,
		]
	)

func _apply_pending_draft_exchange(match_state: MatchState, detail_lines: Array[String]) -> void:
	var pending: Dictionary = match_state.stage_state.pending_draft_hands_by_recipient.duplicate(true)
	for recipient_id in pending.keys():
		var recipient_state: PlayerState = match_state.get_player_state(String(recipient_id))
		var incoming: Array[String] = Array(pending[recipient_id]).duplicate()
		recipient_state.pending_draft_hand_card_ids = incoming.duplicate()
		recipient_state.deck_state.hand_card_ids = incoming.duplicate()
		for card_instance_id in incoming:
			var card_state: CardState = match_state.card_states.get(card_instance_id)
			if card_state:
				card_state.zone = "hand"
				card_state.owner_player_id = String(recipient_id)
		detail_lines.append("Draft pass delivered %d cards to %s." % [incoming.size(), recipient_id])
	match_state.stage_state.pending_draft_hands_by_recipient.clear()

func _all_players_at_last_stage_card(match_state: MatchState) -> bool:
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.deck_state.hand_card_ids.size() != 1:
			return false
	return true

func _transition_to_next_stage(match_state: MatchState, detail_lines: Array[String]) -> void:
	_cleanup_finished_stage(match_state, detail_lines)
	var next_turn_order: Array[String] = match_state.stage_state.stage_turn_order.duplicate()
	next_turn_order.reverse()
	detail_lines.append("Turn order reversed for the next stage: %s." % ", ".join(next_turn_order))
	_begin_stage(match_state, match_state.stage_state.stage_number + 1, next_turn_order, true, detail_lines)

func _cleanup_finished_stage(match_state: MatchState, detail_lines: Array[String]) -> void:
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for card_instance_id in player_state.deck_state.hand_card_ids:
			match_state.common_decks["common_cemetery"].append(card_instance_id)
			var card_state: CardState = match_state.card_states.get(card_instance_id)
			if card_state:
				card_state.zone = "common_cemetery"
		player_state.deck_state.hand_card_ids.clear()
		detail_lines.append("Stage end: %s discarded the last hand card to the common cemetery." % player_id)
	for card_instance_id in Array(match_state.common_decks.get("standard_draw_pile", [])).duplicate():
		match_state.removed_from_game_card_ids.append(card_instance_id)
		var card_state: CardState = match_state.card_states.get(String(card_instance_id))
		if card_state:
			card_state.zone = "removed_from_game"
	match_state.common_decks["standard_draw_pile"].clear()
	for card_instance_id in Array(match_state.common_decks.get("common_cemetery", [])).duplicate():
		match_state.removed_from_game_card_ids.append(card_instance_id)
		var cemetery_card_state: CardState = match_state.card_states.get(String(card_instance_id))
		if cemetery_card_state:
			cemetery_card_state.zone = "removed_from_game"
	match_state.common_decks["common_cemetery"].clear()

func _check_relic_victory(match_state: MatchState, detail_lines: Array[String]) -> bool:
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.relic_state.relic_ids.size() >= 3:
			detail_lines.append("Immediate victory condition met: %s has %d relics." % [player_id, player_state.relic_state.relic_ids.size()])
			return true
	return false

func _score_and_finish_match(match_state: MatchState, detail_lines: Array[String]) -> void:
	var banner_refresh := MatchRulesHelper.refresh_dynamic_banners(match_state)
	detail_lines.append_array(Array(banner_refresh.get("detail_lines", [])))
	match_state.stage_state.game_over = true
	match_state.stage_state.status = "complete"
	match_state.turn_state.turn_phase = "game_over"
	match_state.stage_state.victory_points_by_player.clear()
	match_state.stage_state.winner_player_ids.clear()
	var best_score := -1
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		player_state.victory_points = MatchRulesHelper.count_victory_points(match_state, player_id)
		match_state.stage_state.victory_points_by_player[player_id] = player_state.victory_points
		detail_lines.append("Victory points: %s scored %d." % [player_id, player_state.victory_points])
		if player_state.victory_points > best_score:
			best_score = player_state.victory_points
			match_state.stage_state.winner_player_ids = [player_id]
		elif player_state.victory_points == best_score:
			match_state.stage_state.winner_player_ids.append(player_id)
	detail_lines.append("Match complete. Winner(s): %s." % ", ".join(match_state.stage_state.winner_player_ids))

func _resolve_marker_production(match_state: MatchState, marker_value: int, active_player_id: String, detail_lines: Array[String]) -> void:
	for tile_id in match_state.board_state.get_tile_ids():
		var tile: TileState = match_state.board_state.get_tile(tile_id)
		if tile.marker_front_value != marker_value:
			continue
		if tile.tile_id == match_state.stage_state.storm_tile_id:
			detail_lines.append("Storm blocked production on %s." % tile.tile_id)
			_resolve_storm_steal(match_state, tile, active_player_id, detail_lines)
			continue
		for player_id in match_state.get_player_ids():
			var player_state: PlayerState = match_state.get_player_state(player_id)
			for fortress_id in player_state.fortresses.keys():
				var fortress: FortressState = player_state.fortresses[fortress_id]
				if not fortress.production_choice_by_tile_id.has(tile.tile_id):
					continue
				var resource_id := MatchRulesHelper.get_fortress_resource_for_tile(match_state, player_state, fortress, tile)
				if resource_id == "":
					continue
				var amount := MatchRulesHelper.fortress_output_amount(fortress)
				if tile.tile_id == match_state.stage_state.totem_tile_id:
					amount += 1
				player_state.resource_state.amounts[resource_id] = int(player_state.resource_state.amounts.get(resource_id, 0)) + amount
				detail_lines.append(
					"Production: %s gained %d %s from %s via %s." % [player_id, amount, resource_id, tile.tile_id, fortress_id]
				)

func _move_totem(match_state: MatchState, active_player_id: String, detail_lines: Array[String], resolve_immediate: bool) -> void:
	var previous_tile_id: String = match_state.stage_state.totem_tile_id
	var next_tile_id: String = _choose_random_tile(match_state, previous_tile_id, match_state.stage_state.storm_tile_id)
	match_state.stage_state.totem_tile_id = next_tile_id
	detail_lines.append("Totem moved from %s to %s." % [previous_tile_id, next_tile_id])
	if resolve_immediate:
		var tile: TileState = match_state.board_state.get_tile(next_tile_id)
		if tile != null:
			_resolve_marker_production_for_single_tile(match_state, tile, active_player_id, detail_lines, true)

func _move_storm(match_state: MatchState, active_player_id: String, detail_lines: Array[String], resolve_immediate: bool) -> void:
	var previous_tile_id: String = match_state.stage_state.storm_tile_id
	var next_tile_id: String = _choose_random_tile(match_state, previous_tile_id, match_state.stage_state.totem_tile_id)
	match_state.stage_state.storm_tile_id = next_tile_id
	detail_lines.append("Storm moved from %s to %s." % [previous_tile_id, next_tile_id])
	if resolve_immediate:
		var tile: TileState = match_state.board_state.get_tile(next_tile_id)
		if tile != null:
			detail_lines.append("Storm suppressed production on %s immediately." % next_tile_id)
			_resolve_storm_steal(match_state, tile, active_player_id, detail_lines)

func _resolve_marker_production_for_single_tile(
	match_state: MatchState,
	tile: TileState,
	active_player_id: String,
	detail_lines: Array[String],
	force_totem_bonus: bool
) -> void:
	if tile.tile_id == match_state.stage_state.storm_tile_id:
		detail_lines.append("Storm blocked production on %s." % tile.tile_id)
		_resolve_storm_steal(match_state, tile, active_player_id, detail_lines)
		return
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for fortress_id in player_state.fortresses.keys():
			var fortress: FortressState = player_state.fortresses[fortress_id]
			if not fortress.production_choice_by_tile_id.has(tile.tile_id):
				continue
			var resource_id := MatchRulesHelper.get_fortress_resource_for_tile(match_state, player_state, fortress, tile)
			if resource_id == "":
				continue
			var amount := MatchRulesHelper.fortress_output_amount(fortress)
			if force_totem_bonus or tile.tile_id == match_state.stage_state.totem_tile_id:
				amount += 1
			player_state.resource_state.amounts[resource_id] = int(player_state.resource_state.amounts.get(resource_id, 0)) + amount
			detail_lines.append(
				"Production: %s gained %d %s from %s via %s." % [player_id, amount, resource_id, tile.tile_id, fortress_id]
			)

func _resolve_storm_steal(match_state: MatchState, tile: TileState, active_player_id: String, detail_lines: Array[String]) -> void:
	var candidate_enemy_ids: Array[String] = []
	for player_id in match_state.get_player_ids():
		if player_id == active_player_id:
			continue
		var player_state: PlayerState = match_state.get_player_state(player_id)
		for fortress_id in player_state.fortresses.keys():
			var fortress: FortressState = player_state.fortresses[fortress_id]
			if fortress.production_choice_by_tile_id.has(tile.tile_id):
				candidate_enemy_ids.append(player_id)
				break
	candidate_enemy_ids.sort()
	if candidate_enemy_ids.is_empty():
		detail_lines.append("Storm steal found no adjacent enemy fortress owner.")
		return
	var victim_id: String = candidate_enemy_ids[0]
	var victim_state: PlayerState = match_state.get_player_state(victim_id)
	var active_state: PlayerState = match_state.get_player_state(active_player_id)
	for resource_id in MatchRulesHelper.get_basic_resource_ids(match_state.game_config):
		if int(victim_state.resource_state.amounts.get(resource_id, 0)) <= 0:
			continue
		victim_state.resource_state.amounts[resource_id] = int(victim_state.resource_state.amounts.get(resource_id, 0)) - 1
		active_state.resource_state.amounts[resource_id] = int(active_state.resource_state.amounts.get(resource_id, 0)) + 1
		detail_lines.append("Storm stole 1 %s from %s to %s." % [resource_id, victim_id, active_player_id])
		return
	detail_lines.append("Storm found %s adjacent, but no basic resource was available to steal." % victim_id)

func _resolve_chaos(match_state: MatchState, active_player_id: String, detail_lines: Array[String]) -> void:
	if Array(match_state.common_decks.get("chaos_draw_pile", [])).is_empty():
		detail_lines.append("Chaos deck was empty. No chaos card resolved.")
		return
	var card_instance_id: String = match_state.common_decks["chaos_draw_pile"].pop_front()
	var card_state: CardState = match_state.card_states.get(card_instance_id)
	if card_state != null:
		card_state.zone = "common_cemetery"
		match_state.common_decks["common_cemetery"].append(card_instance_id)
	var parsed_effect := String(_lookup_card_definition(card_state.definition_id).get("chaos_effect", "")) if card_state != null else ""
	detail_lines.append("Chaos card: %s (%s)." % [card_instance_id, parsed_effect])
	match parsed_effect:
		"gain_ou_active":
			match_state.get_player_state(active_player_id).resource_state.amounts["OU"] += 1
			detail_lines.append("%s gained 1 OU from chaos." % active_player_id)
		"all_gain_ou":
			for player_id in match_state.get_player_ids():
				match_state.get_player_state(player_id).resource_state.amounts["OU"] += 1
				detail_lines.append("%s gained 1 OU from chaos." % player_id)
		"gain_pd_active":
			match_state.get_player_state(active_player_id).resource_state.amounts["PD"] += 1
			detail_lines.append("%s gained 1 PD from chaos." % active_player_id)
		"move_totem":
			_move_totem(match_state, active_player_id, detail_lines, true)
		"move_storm":
			_move_storm(match_state, active_player_id, detail_lines, true)
		"pause_timer":
			match_state.turn_state.timer_state.is_paused = true
			match_state.turn_state.timer_state.decision_label = "chaos_pause"
			detail_lines.append("Chaos paused the main turn timer until the draw step.")
		_:
			detail_lines.append("Chaos resolved with no authored effect.")

func _choose_random_tile(match_state: MatchState, excluded_tile_id: String, blocked_tile_id: String) -> String:
	var tile_ids: Array[String] = []
	for tile_id in match_state.board_state.get_tile_ids():
		if tile_id == excluded_tile_id or tile_id == blocked_tile_id:
			continue
		tile_ids.append(tile_id)
	if tile_ids.is_empty():
		return excluded_tile_id
	var random_index := _random_provider.next_int(0, tile_ids.size() - 1)
	return tile_ids[random_index]

func _lookup_card_definition(definition_id: String) -> Dictionary:
	return _card_catalog.get_definition(definition_id)

func _award_paladin_for_relic_capture(match_state: MatchState, player_id: String, relic_ids: Array) -> Dictionary:
	if relic_ids.is_empty():
		return {"detail_lines": [], "mutations": []}
	for existing_player_id in match_state.get_player_ids():
		if MatchRulesHelper.has_banner(match_state.get_player_state(existing_player_id), "paladin"):
			return {"detail_lines": [], "mutations": []}
	var player_state: PlayerState = match_state.get_player_state(player_id)
	if player_state == null:
		return {"detail_lines": [], "mutations": []}
	if not MatchRulesHelper.claim_banner(player_state, "paladin"):
		return {"detail_lines": [], "mutations": []}
	return {
		"detail_lines": ["%s claimed Paladin by obtaining the first conquered relic." % player_id],
		"mutations": [{
			"path": "player_states.%s.banner_state.claimed_banner_ids" % player_id,
			"value": player_state.banner_state.claimed_banner_ids.duplicate(),
		}],
	}

func _resolve_placeholder(match_state: MatchState, action: GameAction) -> StateMutationResult:
	return _build_result(
		match_state,
		action,
		"%s is reserved in the canonical resolver." % action.action_type,
		[],
		[]
	)

func _build_result(
	match_state: MatchState,
	action: GameAction,
	summary: String,
	mutations: Array[Dictionary],
	detail_lines: Array[String]
) -> StateMutationResult:
	var banner_refresh := MatchRulesHelper.refresh_dynamic_banners(match_state)
	var final_mutations := mutations.duplicate(true)
	final_mutations.append_array(Array(banner_refresh.get("mutations", [])))
	var final_detail_lines := detail_lines.duplicate()
	final_detail_lines.append_array(Array(banner_refresh.get("detail_lines", [])))
	var log_entry := ActionLogEntry.new()
	log_entry.sequence_id = match_state.action_log.size() + 1
	log_entry.stage_name = match_state.stage_state.stage_name
	log_entry.round_number = match_state.round_state.round_number
	log_entry.turn_number = match_state.turn_state.turn_number
	log_entry.acting_player_id = action.player_id
	log_entry.action_type = action.action_type
	log_entry.action_payload = action.payload.duplicate(true)
	log_entry.summary = summary
	log_entry.mutations = final_mutations.duplicate(true)
	log_entry.detail_lines = final_detail_lines.duplicate()
	match_state.action_log.append(log_entry)

	var result := StateMutationResult.new(action.action_type, match_state, log_entry)
	result.mutations = final_mutations.duplicate(true)
	result.emitted_events = [action.action_type]
	return result
