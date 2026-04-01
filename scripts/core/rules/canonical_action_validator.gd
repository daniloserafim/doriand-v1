extends RefCounted
class_name CanonicalActionValidator

func validate(match_state: MatchState, action: GameAction):
	match action.action_type:
		ActionTypes.INITIAL_ROLL:
			return validate_initial_roll(match_state, action)
		ActionTypes.PLACE_SETUP_CAMP:
			return validate_place_setup_camp(match_state, action)
		ActionTypes.CHOOSE_INITIAL_RELIC:
			return validate_choose_initial_relic(match_state, action)
		ActionTypes.PLACE_SETUP_TOWER:
			return validate_place_setup_tower(match_state, action)
		ActionTypes.ASSIGN_INITIAL_RELIC_FORTRESS:
			return validate_assign_initial_relic_fortress(match_state, action)
		ActionTypes.TURN_INITIAL_ROLL:
			return validate_turn_initial_roll(match_state, action)
		ActionTypes.STANDARD_DRAW:
			return validate_standard_draw(match_state, action)
		ActionTypes.MANDATORY_CARD_USE:
			return validate_mandatory_card_use(match_state, action)
		ActionTypes.OPTIONAL_DISCARD:
			return validate_optional_discard(match_state, action)
		ActionTypes.BUY_IMPULSE_CARD:
			return validate_buy_impulse_card(match_state, action)
		ActionTypes.ACTIVATE_CARD:
			return validate_activate_card(match_state, action)
		ActionTypes.NEGOTIATE:
			return validate_negotiate(match_state, action)
		ActionTypes.BUILD_STRUCTURE:
			return validate_build_structure(match_state, action)
		ActionTypes.UPGRADE_STRUCTURE:
			return validate_upgrade_structure(match_state, action)
		ActionTypes.EXPAND_DOMAIN:
			return validate_expand_domain(match_state, action)
		ActionTypes.EXPEDITION:
			return validate_expedition(match_state, action)
		ActionTypes.EXPLORATORY_CAMPAIGN:
			return validate_exploratory_campaign(match_state, action)
		ActionTypes.CONQUEST_CAMPAIGN:
			return validate_conquest_campaign(match_state, action)
		ActionTypes.COMBAT_SELECT_PARTICIPANT:
			return validate_combat_select_participant(match_state, action)
		ActionTypes.COMBAT_CONFIRM_SIDE:
			return validate_combat_confirm_side(match_state, action)
		ActionTypes.COMBAT_ASSIGN_BRAVERY_MARKER:
			return validate_combat_assign_bravery_marker(match_state, action)
		ActionTypes.COMBAT_PLACE_BET:
			return validate_combat_place_bet(match_state, action)
		ActionTypes.COMBAT_PASS_BETTING:
			return validate_combat_pass_betting(match_state, action)
		ActionTypes.COMBAT_USE_VIRTUE:
			return validate_combat_use_virtue(match_state, action)
		ActionTypes.COMBAT_USE_ARTIFACT:
			return validate_combat_use_artifact(match_state, action)
		ActionTypes.COMBAT_TRANSFER_ARTIFACT:
			return validate_combat_transfer_artifact(match_state, action)
		ActionTypes.COMBAT_ACTIVATE_MAGIC:
			return validate_combat_activate_magic(match_state, action)
		ActionTypes.COMBAT_END_SUBTURN:
			return validate_combat_end_subturn(match_state, action)
		ActionTypes.RESOLVE_COMBAT_TIE:
			return validate_resolve_combat_tie(match_state, action)
		ActionTypes.ATTACK_ROLL:
			return validate_attack_roll(match_state, action)
		ActionTypes.TREASURE_ROLL:
			return validate_treasure_roll(match_state, action)
		ActionTypes.FLEE:
			return validate_flee(match_state, action)
		ActionTypes.FRAME_TAKEOVER:
			return validate_frame_takeover(match_state, action)
		ActionTypes.RESPOND_BRIDGE_PERMISSION:
			return validate_respond_bridge_permission(match_state, action)
		ActionTypes.COLLECT_GUARD_POST_TOLLS:
			return validate_collect_guard_post_tolls(match_state, action)
		ActionTypes.EXPIRE_TURN_TIMER:
			return validate_expire_turn_timer(match_state, action)
		ActionTypes.END_TURN:
			return validate_end_turn(match_state, action)
		_:
			return _failure(action, "unknown_action", "Unknown action type.")

func validate_initial_roll(match_state: MatchState, action: GameAction):
	if match_state.stage_state.stage_name != "setup":
		return _failure(action, "invalid_stage", "Initial roll is only valid during setup.")
	if action.player_id != "":
		return _failure(action, "player_not_expected", "Initial roll is resolved at match scope.")
	if match_state.setup_state.phase != "roll_order":
		return _failure(action, "invalid_setup_phase", "Roll order is already resolved.")
	return null

func validate_place_setup_camp(match_state: MatchState, action: GameAction):
	return _validate_setup_fortress_placement(match_state, action, "place_camp", ActionTypes.PLACE_SETUP_CAMP)

func validate_choose_initial_relic(match_state: MatchState, action: GameAction):
	if match_state.setup_state.phase != "choose_relic":
		return _failure(action, "invalid_setup_phase", "It is not time to choose a relic.")
	if action.player_id != match_state.setup_state.active_player_id:
		return _failure(action, "not_active_setup_player", "Only the active setup player may choose a relic.")
	var relic_id: String = String(action.payload.get("relic_id", ""))
	if relic_id == "":
		return _failure(action, "missing_relic_id", "A relic choice is required.")
	if not match_state.content_catalog.setup_relic_ids.has(match_state.content_catalog.resolve_id(relic_id)):
		return _failure(action, "unknown_relic", "That relic is not available in this setup.")
	for existing_player_id in match_state.setup_state.selected_relic_by_player.keys():
		if String(match_state.setup_state.selected_relic_by_player[existing_player_id]) == match_state.content_catalog.resolve_id(relic_id):
			return _failure(action, "relic_taken", "That relic has already been claimed.")
	return null

func validate_place_setup_tower(match_state: MatchState, action: GameAction):
	return _validate_setup_fortress_placement(match_state, action, "place_tower", ActionTypes.PLACE_SETUP_TOWER)

func validate_assign_initial_relic_fortress(match_state: MatchState, action: GameAction):
	if match_state.setup_state.phase != "assign_relic_fortress":
		return _failure(action, "invalid_setup_phase", "It is not time to assign the relic fortress.")
	if action.player_id != match_state.setup_state.active_player_id:
		return _failure(action, "not_active_setup_player", "Only the active setup player may assign the relic.")
	var fortress_id: String = String(action.payload.get("fortress_id", ""))
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	if fortress_id == "" or not player_state.fortresses.has(fortress_id):
		return _failure(action, "unknown_fortress", "Choose one of the player's starting fortresses.")
	return null

func validate_standard_draw(match_state: MatchState, action: GameAction):
	if match_state.stage_state.stage_name == "setup":
		return _failure(action, "invalid_stage", "Drawing is not available until setup is complete.")
	var player_failure = _validate_active_turn_player(match_state, action)
	if player_failure != null:
		return player_failure
	if match_state.turn_state.turn_phase != "standard_draw":
		return _failure(action, "invalid_turn_phase", "Standard draw is only valid in the draw step.")
	return null

func validate_mandatory_card_use(match_state: MatchState, action: GameAction):
	var player_failure = _validate_active_turn_player(match_state, action)
	if player_failure != null:
		return player_failure
	if not ["strategy", "mandatory_use"].has(match_state.turn_state.turn_phase):
		return _failure(action, "invalid_turn_phase", "Cards may only be used during the strategy phase.")
	if match_state.turn_state.mandatory_cards_used_this_turn >= 2:
		return _failure(action, "mandatory_use_complete", "Exactly two hand cards may be used each turn.")
	var card_instance_id: String = String(action.payload.get("card_instance_id", ""))
	if card_instance_id == "":
		return _failure(action, "missing_card_instance_id", "Choose a hand card to use.")
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	if not player_state.deck_state.hand_card_ids.has(card_instance_id):
		return _failure(action, "card_not_in_hand", "That card is not in the active hand.")
	return null

func validate_optional_discard(match_state: MatchState, action: GameAction):
	return _validate_not_implemented(match_state, action, "optional discard")

func validate_buy_impulse_card(match_state: MatchState, action: GameAction):
	return _validate_not_implemented(match_state, action, "buy impulse card")

func validate_activate_card(match_state: MatchState, action: GameAction):
	return _validate_not_implemented(match_state, action, "activate card")

func validate_negotiate(match_state: MatchState, action: GameAction):
	return _validate_not_implemented(match_state, action, "negotiate")

func validate_build_structure(match_state: MatchState, action: GameAction):
	return _validate_structure_action(match_state, action, false)

func validate_upgrade_structure(match_state: MatchState, action: GameAction):
	return _validate_structure_action(match_state, action, true)

func validate_expand_domain(match_state: MatchState, action: GameAction):
	return validate_build_structure(match_state, action)

func validate_expedition(match_state: MatchState, action: GameAction):
	var phase_failure = _validate_strategy_phase_action(match_state, action)
	if phase_failure != null:
		return phase_failure
	var source_vertex_id := String(action.payload.get("source_vertex_id", ""))
	if source_vertex_id == "":
		return _failure(action, "missing_source_vertex_id", "An expedition source vertex is required.")
	var route_vertex_ids: Array[String] = []
	for vertex_id in Array(action.payload.get("route_vertex_ids", [])):
		route_vertex_ids.append(String(vertex_id))
	var route_analysis := DomainRulesHelper.analyze_route(match_state, action.player_id, source_vertex_id, route_vertex_ids)
	if not bool(route_analysis.get("ok", false)):
		return _failure(action, String(route_analysis.get("code", "invalid_route")), String(route_analysis.get("message", "Invalid expedition route.")))
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	if not DomainRulesHelper.can_pay_cost(player_state, Dictionary(route_analysis.get("costs", {}))):
		return _failure(action, "cannot_pay_expedition_cost", "The active player cannot pay the expedition cost.")
	return null

func validate_exploratory_campaign(match_state: MatchState, action: GameAction):
	var conquest_failure = validate_conquest_campaign(match_state, action)
	if conquest_failure != null:
		return conquest_failure
	var target_vertex_id := String(action.payload.get("target_vertex_id", ""))
	for ruin_id in match_state.board_state.get_ruin_ids():
		var ruin: RuinState = match_state.board_state.get_ruin(ruin_id)
		if ruin != null and ruin.vertex_id == target_vertex_id:
			return null
	return _failure(action, "exploratory_requires_ruin", "Exploratory campaigns must target a ruin.")

func validate_conquest_campaign(match_state: MatchState, action: GameAction):
	var phase_failure = _validate_strategy_phase_action(match_state, action)
	if phase_failure != null:
		return phase_failure
	if match_state.combat_state.active:
		return _failure(action, "combat_active", "Resolve the active combat before starting another conquest.")
	var source_vertex_id := String(action.payload.get("source_vertex_id", ""))
	var target_vertex_id := String(action.payload.get("target_vertex_id", ""))
	if source_vertex_id == "" or target_vertex_id == "":
		return _failure(action, "missing_conquest_vertices", "Conquest requires both a source vertex and a target vertex.")
	var source_ref := DomainRulesHelper.get_structure_reference_at_vertex(match_state, source_vertex_id)
	if source_ref.is_empty() or String(source_ref.get("owner_player_id", "")) != action.player_id:
		return _failure(action, "invalid_conquest_source", "Choose one of the active player's own source structures.")
	var target_ref := DomainRulesHelper.get_structure_reference_at_vertex(match_state, target_vertex_id)
	var target_kind := ""
	var target_id := ""
	if not target_ref.is_empty():
		target_kind = String(target_ref.get("kind", ""))
		var target_data = target_ref.get("data")
		if target_kind == "fortress":
			target_id = String(target_data.fortress_id)
		elif target_kind == "building":
			target_id = String(target_data.building_id)
	if target_kind == "":
		for ruin_id in match_state.board_state.get_ruin_ids():
			var ruin: RuinState = match_state.board_state.get_ruin(ruin_id)
			if ruin != null and ruin.vertex_id == target_vertex_id:
				target_kind = "ruin"
				target_id = ruin_id
				break
	if target_kind == "":
		return _failure(action, "invalid_conquest_target", "Conquest currently targets an enemy structure or a ruin.")
	if target_kind != "ruin" and String(target_ref.get("owner_player_id", "")) == action.player_id:
		return _failure(action, "own_target", "Conquest cannot target one of the active player's own structures.")
	var route_vertex_ids: Array[String] = []
	for vertex_id in Array(action.payload.get("route_vertex_ids", [])):
		route_vertex_ids.append(String(vertex_id))
	var route_analysis := DomainRulesHelper.analyze_route(match_state, action.player_id, source_vertex_id, route_vertex_ids)
	if not route_vertex_ids.is_empty() and not bool(route_analysis.get("ok", false)):
		return _failure(action, String(route_analysis.get("code", "invalid_route")), String(route_analysis.get("message", "Invalid conquest route.")))
	if route_vertex_ids.size() > 1 and String(route_analysis.get("destination_vertex_id", "")) != target_vertex_id:
		return _failure(action, "route_does_not_reach_target", "The conquest route must end at the target vertex.")
	if route_vertex_ids.is_empty():
		var source_distance := BoardGraphUtilities.distance_in_number_of_paths(match_state.board_state, source_vertex_id, target_vertex_id)
		if source_distance != 1:
			return _failure(action, "route_required_for_distant_target", "Non-adjacent conquest targets require an explicit route.")
	if not route_analysis.is_empty() and not DomainRulesHelper.can_pay_cost(match_state.get_player_state(action.player_id), Dictionary(route_analysis.get("costs", {}))):
		return _failure(action, "cannot_pay_conquest_cost", "The active player cannot pay the conquest route cost.")
	return null

func validate_combat_select_participant(match_state: MatchState, action: GameAction):
	var combat := match_state.combat_state
	if not combat.active or combat.phase != "participation":
		return _failure(action, "invalid_combat_phase", "Combat participation is not open.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the prompted player may choose combat participants.")
	var side := String(action.payload.get("side", ""))
	var creature_id := String(action.payload.get("card_instance_id", ""))
	var role := String(action.payload.get("role", ""))
	if not ["attackers", "defenders"].has(side) or creature_id == "" or not ["combatant", "squire", "none"].has(role):
		return _failure(action, "invalid_participation_choice", "Choose a valid side, creature, and role.")
	if role != "none":
		var allow_collapsed := match_state.combat_state.defender_player_ids.has(action.player_id)
		if not CombatRulesHelper.available_creature_ids(match_state, action.player_id, allow_collapsed).has(creature_id):
			return _failure(action, "unavailable_creature", "That creature is not available to enter combat.")
	return null

func validate_combat_confirm_side(match_state: MatchState, action: GameAction):
	var combat := match_state.combat_state
	if not combat.active or not ["participation", "bravery"].has(combat.phase):
		return _failure(action, "invalid_combat_phase", "The current combat phase cannot be confirmed.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the prompted player may confirm this combat step.")
	return null

func validate_combat_assign_bravery_marker(match_state: MatchState, action: GameAction):
	var combat := match_state.combat_state
	if not combat.active or combat.phase != "bravery":
		return _failure(action, "invalid_combat_phase", "Bravery markers may only be assigned during bravery setup.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the prompted player may assign bravery markers.")
	var participant_id := String(action.payload.get("participant_id", ""))
	var marker_type := String(action.payload.get("marker_type", ""))
	if participant_id == "" or not combat.participant_states.has(participant_id):
		return _failure(action, "unknown_participant", "Choose one of the prompted side's participants.")
	if not CombatRulesHelper.MARKER_TYPES.has(marker_type):
		return _failure(action, "unknown_marker_type", "That marker type is not supported.")
	var participant := Dictionary(combat.participant_states[participant_id])
	if String(participant.get("owner_player_id", "")) != action.player_id:
		return _failure(action, "wrong_participant_owner", "Bravery markers can only be assigned to your own participants.")
	var remaining := int(Dictionary(combat.pending_context.get("bravery_remaining_by_participant", {})).get(participant_id, 0))
	if remaining <= 0:
		return _failure(action, "no_bravery_remaining", "That participant has no bravery markers left to convert.")
	return null

func validate_combat_place_bet(match_state: MatchState, action: GameAction):
	var combat := match_state.combat_state
	if not combat.active or not ["betting_round_1", "betting_round_2"].has(combat.phase):
		return _failure(action, "invalid_combat_phase", "Betting is not open.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the prompted bettor may place a bet.")
	var side := String(action.payload.get("side", ""))
	var resource_id := String(action.payload.get("resource_id", ""))
	var amount := int(action.payload.get("amount", 0))
	if not ["attackers", "defenders"].has(side) or not CombatRulesHelper.ADVANCED_RESOURCE_VALUES.has(resource_id) or amount <= 0:
		return _failure(action, "invalid_bet", "Choose a valid side, advanced resource, and positive amount.")
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	if int(player_state.resource_state.amounts.get(resource_id, 0)) < amount:
		return _failure(action, "insufficient_bet_resources", "The bettor does not have enough resources.")
	if combat.phase == "betting_round_2":
		var existing := Dictionary(combat.bets_by_player.get(action.player_id, {}))
		if existing.is_empty() or String(existing.get("side", "")) != side:
			return _failure(action, "must_raise_existing_bet", "Round two only allows increases to an existing bet on the same side.")
	return null

func validate_combat_pass_betting(match_state: MatchState, action: GameAction):
	var combat := match_state.combat_state
	if not combat.active or not ["betting_round_1", "betting_round_2"].has(combat.phase):
		return _failure(action, "invalid_combat_phase", "Bet passing is not open.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the prompted bettor may pass.")
	return null

func validate_combat_use_virtue(match_state: MatchState, action: GameAction):
	var failure = _validate_combat_subturn_action(match_state, action, true)
	if failure != null:
		return failure
	var virtue_id := String(action.payload.get("virtue_id", ""))
	if virtue_id == "":
		return _failure(action, "missing_virtue_id", "Choose a virtue to invoke.")
	if Dictionary(match_state.combat_state.used_virtues_by_player.get(action.player_id, {})).has(virtue_id):
		return _failure(action, "virtue_already_used", "That virtue has already been used in this combat.")
	return null

func validate_combat_use_artifact(match_state: MatchState, action: GameAction):
	var failure = _validate_combat_subturn_action(match_state, action, true)
	if failure != null:
		return failure
	var artifact_id := String(action.payload.get("artifact_id", ""))
	if artifact_id == "":
		return _failure(action, "missing_artifact_id", "Choose an equipped artifact to use.")
	var participant := Dictionary(match_state.combat_state.participant_states.get(match_state.combat_state.active_participant_id, {}))
	if not Array(participant.get("equipped_artifact_ids", [])).has(artifact_id):
		return _failure(action, "artifact_not_equipped", "That artifact is not equipped by the active creature.")
	if Array(participant.get("used_artifact_ids", [])).has(artifact_id):
		return _failure(action, "artifact_already_used", "That artifact has already been used in this combat.")
	return null

func validate_combat_transfer_artifact(match_state: MatchState, action: GameAction):
	var failure = _validate_combat_subturn_action(match_state, action, true)
	if failure != null:
		return failure
	var artifact_id := String(action.payload.get("artifact_id", ""))
	var target_participant_id := String(action.payload.get("target_participant_id", ""))
	if artifact_id == "" or target_participant_id == "":
		return _failure(action, "missing_transfer_target", "Artifact transfer requires both an artifact and an allied target.")
	var participant := Dictionary(match_state.combat_state.participant_states.get(match_state.combat_state.active_participant_id, {}))
	if not Array(participant.get("equipped_artifact_ids", [])).has(artifact_id):
		return _failure(action, "artifact_not_equipped", "That artifact is not equipped by the active creature.")
	var target := Dictionary(match_state.combat_state.participant_states.get(target_participant_id, {}))
	if String(target.get("side", "")) != String(participant.get("side", "")):
		return _failure(action, "artifact_transfer_enemy", "Artifacts may only be transferred to allied creatures.")
	return null

func validate_combat_activate_magic(match_state: MatchState, action: GameAction):
	var failure = _validate_combat_subturn_action(match_state, action, true)
	if failure != null:
		return failure
	var magic_id := String(action.payload.get("card_instance_id", ""))
	if magic_id == "":
		return _failure(action, "missing_magic_id", "Choose a grimoire magic to activate.")
	var participant := Dictionary(match_state.combat_state.participant_states.get(match_state.combat_state.active_participant_id, {}))
	if not CombatRulesHelper.get_owned_combat_magic_ids(match_state, action.player_id).has(magic_id):
		return _failure(action, "magic_not_available", "That combat magic is not available in the current grimoire.")
	if not Array(participant.get("used_magic_ids", [])).is_empty():
		return _failure(action, "magic_already_used", "Only one grimoire magic may be activated in a sub-turn.")
	return null

func validate_combat_end_subturn(match_state: MatchState, action: GameAction):
	return _validate_combat_subturn_action(match_state, action, false)

func validate_resolve_combat_tie(match_state: MatchState, action: GameAction):
	var combat := match_state.combat_state
	if not combat.active or combat.phase != "tie_prompt":
		return _failure(action, "invalid_combat_phase", "There is no combat tie waiting for resolution.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the tie-breaking player may resolve this tie.")
	var chosen_option_id := String(action.payload.get("chosen_option_id", ""))
	if chosen_option_id == "":
		return _failure(action, "missing_tie_choice", "Choose one of the tied options.")
	return null

func validate_attack_roll(match_state: MatchState, action: GameAction):
	var failure = _validate_combat_subturn_action(match_state, action, true)
	if failure != null:
		return failure
	var participant := Dictionary(match_state.combat_state.participant_states.get(match_state.combat_state.active_participant_id, {}))
	if Array(participant.get("actions_taken_this_subturn", [])).has("attack"):
		return _failure(action, "attack_already_used", "The active creature has already attacked this sub-turn.")
	var target_participant_id := String(action.payload.get("target_participant_id", ""))
	var combat := match_state.combat_state
	if combat.phase == "structure_attack":
		if target_participant_id == "":
			return null
	if target_participant_id == "":
		return _failure(action, "missing_attack_target", "Choose an attack target.")
	if not combat.participant_states.has(target_participant_id):
		return _failure(action, "unknown_attack_target", "That combat target does not exist.")
	var target := Dictionary(combat.participant_states[target_participant_id])
	if String(target.get("side", "")) == String(participant.get("side", "")):
		return _failure(action, "friendly_fire_forbidden", "Attack rolls must target an enemy participant.")
	return null

func validate_treasure_roll(match_state: MatchState, action: GameAction):
	var combat := match_state.combat_state
	if not combat.active or combat.phase != "treasure_resolution":
		return _failure(action, "invalid_combat_phase", "Treasure rolling is not pending.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the prompted player may resolve treasure.")
	return null

func validate_flee(match_state: MatchState, action: GameAction):
	var failure = _validate_combat_subturn_action(match_state, action, true)
	if failure != null:
		return failure
	var combat := match_state.combat_state
	var participant := Dictionary(combat.participant_states.get(combat.active_participant_id, {}))
	if not Array(participant.get("actions_taken_this_subturn", [])).is_empty():
		return _failure(action, "flee_after_action_forbidden", "A creature that already acted this sub-turn cannot flee.")
	var fortress_candidates := CombatRulesHelper.tie_candidates_by_distance(match_state, action.player_id, combat.target_vertex_id if combat.target_vertex_id != "" else combat.source_vertex_id)
	if fortress_candidates.is_empty() and not CombatRulesHelper.has_dungeon_space(match_state, action.player_id):
		return _failure(action, "no_flee_destination", "Flee is unavailable because no fortress slot or dungeon slot exists.")
	return null

func validate_frame_takeover(match_state: MatchState, action: GameAction):
	var phase_failure = _validate_strategy_phase_action(match_state, action)
	if phase_failure != null:
		return phase_failure
	var target_kind := String(action.payload.get("target_kind", ""))
	var target_id := String(action.payload.get("target_id", ""))
	if target_kind == "" or target_id == "":
		return _failure(action, "missing_takeover_target", "A frame takeover target is required.")
	return null

func validate_respond_bridge_permission(match_state: MatchState, action: GameAction):
	var pending: Dictionary = match_state.turn_state.pending_permission_request
	if pending.is_empty():
		return _failure(action, "no_pending_permission_request", "There is no bridge permission request to answer.")
	var owner_ids: Array = Array(pending.get("bridge_owner_ids", []))
	if not owner_ids.has(action.player_id):
		return _failure(action, "not_requested_owner", "Only a requested bridge owner may answer this permission request.")
	if Dictionary(pending.get("decision_by_owner", {})).has(action.player_id):
		return _failure(action, "permission_already_answered", "That bridge owner has already answered.")
	if not action.payload.has("accepted"):
		return _failure(action, "missing_permission_decision", "The bridge owner must accept or refuse the route.")
	return null

func validate_collect_guard_post_tolls(match_state: MatchState, action: GameAction):
	var phase_failure = _validate_strategy_phase_action(match_state, action)
	if phase_failure != null:
		return phase_failure
	if match_state.turn_state.turn_phase != "strategy":
		return _failure(action, "invalid_turn_phase", "Guard-post tolls may only be collected during the strategy phase.")
	return null

func validate_end_turn(match_state: MatchState, action: GameAction):
	if match_state.stage_state.stage_name == "setup":
		return _failure(action, "invalid_stage", "Standard turn flow is locked during setup.")
	if not match_state.turn_state.pending_permission_request.is_empty():
		return _failure(action, "bridge_permission_pending", "Resolve the pending bridge permission request before ending the turn.")
	var player_failure = _validate_active_turn_player(match_state, action)
	if player_failure != null:
		return player_failure
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	if match_state.turn_state.mandatory_cards_used_this_turn != 2:
		return _failure(action, "mandatory_cards_unresolved", "Exactly two hand cards must be used before ending the turn.")
	if player_state.deck_state.hand_card_ids.size() != match_state.turn_state.hand_size_target_at_turn_end:
		return _failure(
			action,
			"hand_size_rule",
			"The active player must end the turn with exactly one fewer hand card than they started with."
		)
	return null

func _validate_setup_fortress_placement(match_state: MatchState, action: GameAction, expected_phase: String, _action_label: String):
	if match_state.setup_state.phase != expected_phase:
		return _failure(action, "invalid_setup_phase", "This placement is not available right now.")
	if action.player_id != match_state.setup_state.active_player_id:
		return _failure(action, "not_active_setup_player", "Only the active setup player may place a fortress.")
	var vertex_id: String = String(action.payload.get("vertex_id", ""))
	if vertex_id == "":
		return _failure(action, "missing_vertex_id", "A board vertex is required.")
	if not SetupRulesHelper.is_vertex_open(match_state.board_state, vertex_id):
		return _failure(action, "occupied_vertex", "That vertex is not available.")
	if not SetupRulesHelper.is_vertex_spacing_valid(match_state, vertex_id):
		return _failure(action, "spacing_violation", "Ruins and fortresses must remain at least two path edges apart.")
	var pending_fortress := FortressState.new()
	pending_fortress.vertex_id = vertex_id
	if not MatchRulesHelper.validate_fortress_production_choices(match_state, pending_fortress, Dictionary(action.payload.get("production_choices", {}))):
		return _failure(action, "invalid_production_choices", "Every adjacent multi-option terrain needs a valid production choice.")
	return null

func _validate_not_implemented(_match_state: MatchState, action: GameAction, label: String):
	return _failure(
		action,
		"not_implemented",
		"%s validation is reserved in the rules layer but not authored yet." % label.capitalize()
	)

func _failure(action: GameAction, code: String, message: String) -> ValidationFailure:
	return ValidationFailure.new(action.action_type, code, message, {}, action.payload)

func _validate_combat_subturn_action(match_state: MatchState, action: GameAction, require_participant_owner: bool):
	var combat := match_state.combat_state
	if not combat.active or not ["combat_round", "structure_attack"].has(combat.phase):
		return _failure(action, "invalid_combat_phase", "This action is only available during an active combat sub-turn.")
	if combat.current_prompt_player_id != action.player_id:
		return _failure(action, "not_prompted_player", "Only the active sub-turn controller may act.")
	if combat.active_participant_id == "" or not combat.participant_states.has(combat.active_participant_id):
		return _failure(action, "no_active_participant", "There is no active combat participant.")
	if require_participant_owner:
		var participant := Dictionary(combat.participant_states[combat.active_participant_id])
		if String(participant.get("controller_player_id", "")) != action.player_id:
			return _failure(action, "not_participant_controller", "Only the active participant's controller may use that action.")
	return null

func validate_turn_initial_roll(match_state: MatchState, action: GameAction):
	var player_failure = _validate_active_turn_player(match_state, action)
	if player_failure != null:
		return player_failure
	if match_state.turn_state.turn_phase != "initial_roll":
		return _failure(action, "invalid_turn_phase", "The turn roll has already been resolved.")
	return null

func validate_expire_turn_timer(match_state: MatchState, action: GameAction):
	var player_failure = _validate_active_turn_player(match_state, action)
	if player_failure != null:
		return player_failure
	if match_state.turn_state.timer_state.expired:
		return _failure(action, "timer_already_expired", "The turn timer has already expired.")
	return null

func _validate_active_turn_player(match_state: MatchState, action: GameAction):
	if match_state.stage_state.game_over:
		return _failure(action, "game_over", "The match is complete.")
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	if player_state == null:
		return _failure(action, "unknown_player", "Player does not exist.")
	if match_state.turn_state.active_player_id != action.player_id:
		return _failure(action, "not_active_player", "Only the active player may perform that action.")
	return null

func _validate_strategy_phase_action(match_state: MatchState, action: GameAction):
	if not match_state.turn_state.pending_permission_request.is_empty():
		return _failure(action, "bridge_permission_pending", "Resolve the pending bridge permission request first.")
	if match_state.combat_state.active:
		return _failure(action, "combat_active", "Resolve the active combat before taking another map action.")
	var player_failure = _validate_active_turn_player(match_state, action)
	if player_failure != null:
		return player_failure
	if not ["strategy", "mandatory_use", "end_turn_ready"].has(match_state.turn_state.turn_phase):
		return _failure(action, "invalid_turn_phase", "This action is only available during the strategy phase.")
	return null

func _validate_structure_action(match_state: MatchState, action: GameAction, is_upgrade: bool):
	var phase_failure = _validate_strategy_phase_action(match_state, action)
	if phase_failure != null:
		return phase_failure
	var structure_type := String(action.payload.get("structure_type", ""))
	if structure_type == "":
		return _failure(action, "missing_structure_type", "Choose a structure to build or upgrade.")
	if is_upgrade and not ["tower", "castle"].has(structure_type):
		return _failure(action, "invalid_upgrade_type", "Only tower and castle are upgrade actions.")
	if not is_upgrade and not ["wall", "bridge", "guard_post", "camp"].has(structure_type):
		return _failure(action, "invalid_build_type", "Only wall, bridge, guard post, and camp are build actions.")
	var player_state: PlayerState = match_state.get_player_state(action.player_id)
	var source_vertex_id := String(action.payload.get("source_vertex_id", ""))
	if source_vertex_id == "":
		return _failure(action, "missing_source_vertex_id", "Choose one of the player's connected source vertices.")
	var route_vertex_ids: Array[String] = []
	for vertex_id in Array(action.payload.get("route_vertex_ids", [])):
		route_vertex_ids.append(String(vertex_id))
	var target_kind := "edge" if DomainRulesHelper.is_edge_structure_type(structure_type) else "vertex"
	var target_id := String(action.payload.get("target_%s_id" % target_kind, ""))
	if target_id == "":
		return _failure(action, "missing_target", "Choose a legal target for the selected structure.")
	if target_kind == "edge":
		var target_edge: EdgeState = match_state.board_state.get_edge(target_id)
		if target_edge == null:
			return _failure(action, "unknown_edge", "The chosen edge does not exist.")
		if target_edge.occupant_building_id != "":
			return _failure(action, "occupied_edge", "That edge already contains a structure.")
		if structure_type == "bridge" and not DomainRulesHelper.is_water_water_edge(match_state, target_id):
			return _failure(action, "bridge_requires_water_edge", "Bridges may only be built on water-to-water edges.")
		if structure_type == "wall" and DomainRulesHelper.is_water_water_edge(match_state, target_id):
			return _failure(action, "wall_cannot_replace_bridge_edge", "Water-to-water edges are reserved for bridges.")
		if not DomainRulesHelper.can_add_structure_of_type(player_state, structure_type):
			return _failure(action, "structure_limit", "The player is already at the %s limit." % structure_type)
	else:
		var target_vertex: VertexState = match_state.board_state.get_vertex(target_id)
		if target_vertex == null:
			return _failure(action, "unknown_vertex", "The chosen vertex does not exist.")
		if is_upgrade:
			var target_structure := DomainRulesHelper.get_structure_reference_at_vertex(match_state, target_id)
			if target_structure.is_empty() or String(target_structure.get("owner_player_id", "")) != action.player_id:
				return _failure(action, "upgrade_requires_owned_fortress", "Upgrades require one of the player's own fortresses.")
			var expected_previous := "camp" if structure_type == "tower" else "tower"
			if String(target_structure.get("kind", "")) != "fortress" or String(target_structure.get("type", "")) != expected_previous:
				return _failure(action, "invalid_upgrade_chain", "%s upgrades %s only." % [structure_type.capitalize(), expected_previous])
		else:
			if target_vertex.occupant_building_id != "" or target_vertex.landmark_type == "ruin":
				return _failure(action, "occupied_vertex", "That vertex is not open for a new structure.")
			if not DomainRulesHelper.is_vertex_spacing_valid(match_state, target_id):
				return _failure(action, "spacing_violation", "Fortresses, guard posts, and ruins must remain at least two path edges apart.")
			if not DomainRulesHelper.can_add_structure_of_type(player_state, structure_type):
				return _failure(action, "structure_limit", "The player is already at the %s limit." % DomainRulesHelper.get_structure_limit_key(structure_type))
			if structure_type == "camp":
				var pending_fortress := FortressState.new()
				pending_fortress.vertex_id = target_id
				if not MatchRulesHelper.validate_fortress_production_choices(match_state, pending_fortress, Dictionary(action.payload.get("production_choices", {}))):
					return _failure(action, "invalid_production_choices", "Every adjacent multi-option terrain needs a valid production choice.")
	var directly_connected := DomainRulesHelper.is_target_connected_through_owned_structures(match_state, action.player_id, source_vertex_id, target_kind, target_id)
	if directly_connected and route_vertex_ids.size() > 1:
		var own_route_analysis := DomainRulesHelper.analyze_route(match_state, action.player_id, source_vertex_id, route_vertex_ids)
		if not bool(own_route_analysis.get("ok", false)):
			return _failure(action, String(own_route_analysis.get("code", "invalid_route")), String(own_route_analysis.get("message", "Invalid route.")))
		var own_route_costs := Dictionary(own_route_analysis.get("costs", {}))
		if int(own_route_costs.get("AL", 0)) > 0 or int(own_route_costs.get("OU", 0)) > 0 or bool(own_route_analysis.get("permission_required", false)):
			return _failure(action, "route_not_owned_connectivity", "Direct connectivity routes may only use the player's own connected structures.")
	if not directly_connected:
		var route_analysis := DomainRulesHelper.analyze_route(match_state, action.player_id, source_vertex_id, route_vertex_ids)
		if not bool(route_analysis.get("ok", false)):
			return _failure(action, String(route_analysis.get("code", "invalid_route")), String(route_analysis.get("message", "Invalid expedition route.")))
		if not DomainRulesHelper.get_target_access_vertices(match_state, target_kind, target_id).has(String(route_analysis.get("destination_vertex_id", ""))):
			return _failure(action, "route_does_not_reach_target", "The expedition route must end at the target site.")
		var total_cost := DomainRulesHelper.add_costs(DomainRulesHelper.get_structure_cost(structure_type), Dictionary(route_analysis.get("costs", {})))
		if not DomainRulesHelper.can_pay_cost(player_state, total_cost):
			return _failure(action, "cannot_pay_total_cost", "The active player cannot pay the construction plus expedition cost.")
	else:
		if not DomainRulesHelper.can_pay_cost(player_state, DomainRulesHelper.get_structure_cost(structure_type)):
			return _failure(action, "cannot_pay_structure_cost", "The active player cannot pay the construction cost.")
	return null
