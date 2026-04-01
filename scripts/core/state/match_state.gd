extends RefCounted
class_name MatchState

var match_id: String = ""
var game_config: GameConfig
var content_catalog: CardCatalog
var stage_state
var round_state
var turn_state
var board_state
var setup_state
var combat_state := CombatState.new()
var player_states: Dictionary = {}
var card_states: Dictionary = {}
var common_decks: Dictionary = {}
var removed_from_game_card_ids: Array[String] = []
var action_log: Array[ActionLogEntry] = []

func get_player_ids() -> Array[String]:
	var ids: Array[String] = []
	for player_id in player_states.keys():
		ids.append(String(player_id))
	ids.sort()
	return ids

func get_player_state(player_id: String):
	return player_states.get(player_id)
