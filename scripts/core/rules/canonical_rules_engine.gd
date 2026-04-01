extends RefCounted
class_name CanonicalRulesEngine

var _card_catalog: CardCatalog
var _board_graph_builder := BoardGraphBuilder.new()
var _board_setup_generator := BoardSetupGenerator.new()
var _validator := CanonicalActionValidator.new()
var _resolver: CanonicalActionResolver
var _random_provider: RandomProvider

func _init(card_catalog: CardCatalog, random_provider: RandomProvider) -> void:
	_card_catalog = card_catalog
	_random_provider = random_provider
	_resolver = CanonicalActionResolver.new(random_provider, card_catalog)

func create_match(game_config: GameConfig) -> MatchState:
	var match_state := MatchState.new()
	match_state.match_id = "seed_%d" % game_config.match_seed
	match_state.game_config = game_config
	match_state.content_catalog = _card_catalog
	match_state.stage_state = StageState.new()
	match_state.round_state = RoundState.new()
	match_state.turn_state = TurnState.new()
	match_state.turn_state.timer_state.max_seconds = game_config.max_turn_duration_seconds
	match_state.turn_state.timer_state.remaining_seconds = game_config.max_turn_duration_seconds
	match_state.board_state = _board_graph_builder.build_large_hex_board(game_config.board_definition)
	_board_setup_generator.decorate_board(match_state.board_state, _random_provider, _card_catalog)
	match_state.setup_state = SetupState.new()
	match_state.setup_state.debug_seed = _random_provider.get_seed()
	match_state.setup_state.current_prompt = "Roll for kingdom assignment and setup order."
	match_state.common_decks = {
		"standard_draw_pile": [],
		"impulse_draw_pile": [],
		"relic_draw_pile": [],
		"sentinel_draw_pile": [],
		"chaos_draw_pile": [],
		"common_cemetery": [],
	}
	_seed_common_deck(match_state, "impulse_draw_pile", _card_catalog.get_common_deck_definition_ids("impulse"))
	_seed_common_deck(match_state, "relic_draw_pile", _card_catalog.get_common_deck_definition_ids("relic"))
	_seed_common_deck(match_state, "sentinel_draw_pile", _card_catalog.get_common_deck_definition_ids("sentinel"))
	_seed_common_deck(match_state, "chaos_draw_pile", _card_catalog.get_common_deck_definition_ids("chaos"))

	for player_index in range(game_config.player_count):
		var player_state := PlayerState.new()
		player_state.player_id = "player_%d" % (player_index + 1)
		player_state.display_name = "Player %d" % (player_index + 1)
		for resource_id in MatchRulesHelper.RESOURCE_VISIBILITY_ORDER:
			player_state.resource_state.amounts[resource_id] = 0
		player_state.setup_assets = {
			"fortresses_in_play": 0,
			"kingdom_pact": 1,
			"grimoire": 1,
			"cemetery": 1,
			"inventory_reserve_fortress_seals": 2,
			"dungeon": 1,
		}
		_seed_player_grimoire(match_state, player_state, _card_catalog.starting_grimoire_definition_ids)
		match_state.player_states[player_state.player_id] = player_state

	return match_state

func apply_action(match_state: MatchState, action: GameAction):
	var validation = _validator.validate(match_state, action)
	if validation != null:
		return validation
	return _resolver.resolve(match_state, action)

func _seed_player_deck(match_state: MatchState, player_state: PlayerState, definition_ids: Array[String]) -> void:
	var draw_pile: Array[String] = []
	for definition_id in definition_ids:
		if not _card_catalog.has_definition(String(definition_id)):
			continue
		var card_state := CardState.new()
		card_state.definition_id = String(definition_id)
		card_state.owner_player_id = player_state.player_id
		card_state.card_instance_id = "%s_%s_%d" % [
			player_state.player_id,
			card_state.definition_id,
			match_state.card_states.size() + 1,
		]
		match_state.card_states[card_state.card_instance_id] = card_state
		draw_pile.append(card_state.card_instance_id)
	player_state.deck_state.draw_pile = _random_provider.shuffle_array(draw_pile)

func _seed_player_hand(match_state: MatchState, player_state: PlayerState, definition_ids: Array[String]) -> void:
	for definition_id in definition_ids:
		if not _card_catalog.has_definition(String(definition_id)):
			continue
		var card_state := CardState.new()
		card_state.definition_id = String(definition_id)
		card_state.owner_player_id = player_state.player_id
		card_state.card_instance_id = "%s_%s_%d" % [
			player_state.player_id,
			card_state.definition_id,
			match_state.card_states.size() + 1,
		]
		card_state.zone = "hand"
		match_state.card_states[card_state.card_instance_id] = card_state
		player_state.deck_state.hand_card_ids.append(card_state.card_instance_id)

func _seed_player_grimoire(match_state: MatchState, player_state: PlayerState, definition_ids: Array[String]) -> void:
	for definition_id in definition_ids:
		if not _card_catalog.has_definition(String(definition_id)):
			continue
		var card_state := CardState.new()
		card_state.definition_id = String(definition_id)
		card_state.owner_player_id = player_state.player_id
		card_state.card_instance_id = "%s_%s_%d" % [
			player_state.player_id,
			card_state.definition_id,
			match_state.card_states.size() + 1,
		]
		card_state.zone = "grimoire"
		match_state.card_states[card_state.card_instance_id] = card_state
		player_state.deck_state.grimoire_card_ids.append(card_state.card_instance_id)

func _seed_common_deck(match_state: MatchState, zone_name: String, definition_ids: Array[String]) -> void:
	var card_ids: Array[String] = []
	for definition_id in definition_ids:
		if not _card_catalog.has_definition(String(definition_id)):
			continue
		var card_state := CardState.new()
		card_state.definition_id = String(definition_id)
		card_state.owner_player_id = ""
		card_state.card_instance_id = "common_%s_%d" % [
			card_state.definition_id,
			match_state.card_states.size() + 1,
		]
		card_state.zone = zone_name
		match_state.card_states[card_state.card_instance_id] = card_state
		card_ids.append(card_state.card_instance_id)
	match_state.common_decks[zone_name] = _random_provider.shuffle_array(card_ids)
