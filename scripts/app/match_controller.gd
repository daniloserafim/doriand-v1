extends RefCounted
class_name MatchController

const Log := preload("res://scripts/core/debug/logger.gd")

var _card_catalog := CardCatalog.new()
var _game_config_loader := GameConfigLoader.new()
var _rules_engine: CanonicalRulesEngine
var _match_state: MatchState
var _boot_errors: Array[String] = []

func boot(debug_seed_override: int = -1) -> void:
	Log.log("Match controller boot started.", "match_boot", {"debug_seed_override": debug_seed_override})
	var game_config := _game_config_loader.load_from_file("res://data/game/game_config.json")
	_card_catalog.load_from_file(game_config.content_manifest_path)
	_boot_errors = _card_catalog.validation_errors.duplicate()
	if not _card_catalog.is_valid():
		_match_state = null
		Log.error("Match controller boot failed because content validation did not pass.", "match_boot", {
			"errors": _boot_errors.duplicate(),
		})
		return
	if debug_seed_override >= 0:
		game_config.match_seed = debug_seed_override
	var random_provider := SeededRandomProvider.new(game_config.match_seed)
	_rules_engine = CanonicalRulesEngine.new(_card_catalog, random_provider)
	_match_state = _rules_engine.create_match(game_config)
	if _match_state == null:
		Log.error("Match controller boot failed because rules engine did not return a match state.", "match_boot")
		return
	Log.log("Match controller boot completed.", "match_boot", {
		"match_id": _match_state.match_id,
		"seed": game_config.match_seed,
		"players": game_config.player_count,
	})

func rebuild_with_seed(debug_seed_override: int = -1) -> void:
	boot(debug_seed_override)

func get_match_state() -> MatchState:
	return _match_state

func get_card_catalog() -> CardCatalog:
	return _card_catalog

func get_boot_errors() -> Array[String]:
	return _boot_errors.duplicate()

func apply_action(action_type: String, player_id: String = "", payload: Dictionary = {}) -> Dictionary:
	if _match_state == null:
		Log.error("Rejected action because match boot failed.", "action", {
			"action_type": action_type,
			"player_id": player_id,
			"payload": payload,
			"boot_errors": _boot_errors.duplicate(),
		})
		return {
			"result_type": "validation_failure",
			"reason_code": "boot_failed",
			"message": "Match boot failed because content validation did not pass.",
			"details": _boot_errors.duplicate(),
		}
	var action := GameAction.new(action_type, player_id, payload)
	Log.log("Applying action.", "action", {
		"action_type": action_type,
		"player_id": player_id,
		"payload": payload,
	})
	var response = _rules_engine.apply_action(_match_state, action)
	if response is ValidationFailure:
		var validation_dictionary: Dictionary = response.to_dictionary()
		Log.warn("Action validation failed.", "action_validation", validation_dictionary)
		return validation_dictionary
	if response is StateMutationResult:
		var mutation_dictionary: Dictionary = response.to_dictionary()
		Log.log("Action resolved.", "action_result", mutation_dictionary)
		return mutation_dictionary
	Log.error("Rules engine returned an unknown response type.", "action", {
		"action_type": action_type,
		"response_type": typeof(response),
	})
	return {
		"result_type": "unknown",
	}
