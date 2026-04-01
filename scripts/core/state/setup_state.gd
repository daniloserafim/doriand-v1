extends RefCounted
class_name SetupState

var phase: String = "roll_order"
var active_player_id: String = ""
var turn_order: Array[String] = []
var reverse_turn_order: Array[String] = []
var kingdom_assignments: Dictionary = {}
var selected_relic_by_player: Dictionary = {}
var first_fortress_by_player: Dictionary = {}
var second_fortress_by_player: Dictionary = {}
var relic_host_fortress_by_player: Dictionary = {}
var roll_history: Array[Dictionary] = []
var current_prompt: String = ""
var hidden_info_revealed_for_player_id: String = ""
var debug_seed: int = 0

func to_dictionary() -> Dictionary:
	return {
		"phase": phase,
		"active_player_id": active_player_id,
		"turn_order": turn_order.duplicate(),
		"reverse_turn_order": reverse_turn_order.duplicate(),
		"kingdom_assignments": kingdom_assignments.duplicate(true),
		"selected_relic_by_player": selected_relic_by_player.duplicate(true),
		"first_fortress_by_player": first_fortress_by_player.duplicate(true),
		"second_fortress_by_player": second_fortress_by_player.duplicate(true),
		"relic_host_fortress_by_player": relic_host_fortress_by_player.duplicate(true),
		"roll_history": roll_history.duplicate(true),
		"current_prompt": current_prompt,
		"hidden_info_revealed_for_player_id": hidden_info_revealed_for_player_id,
		"debug_seed": debug_seed,
	}
