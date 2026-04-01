extends RefCounted
class_name TurnState

var turn_number: int = 1
var active_player_id: String = ""
var passed_player_ids: Array[String] = []
var timer_state := TimerState.new()
var turn_phase: String = "setup"
var hand_size_at_turn_start: int = 0
var hand_size_target_at_turn_end: int = 0
var mandatory_cards_used_this_turn: int = 0
var initial_roll_total: int = 0
var initial_roll_d4: int = 0
var initial_roll_d8: int = 0
var combat_pauses_main_timer: bool = true
var pending_permission_request: Dictionary = {}

func to_dictionary() -> Dictionary:
	return {
		"turn_number": turn_number,
		"active_player_id": active_player_id,
		"passed_player_ids": passed_player_ids.duplicate(),
		"timer_state": timer_state.to_dictionary(),
		"turn_phase": turn_phase,
		"hand_size_at_turn_start": hand_size_at_turn_start,
		"hand_size_target_at_turn_end": hand_size_target_at_turn_end,
		"mandatory_cards_used_this_turn": mandatory_cards_used_this_turn,
		"initial_roll_total": initial_roll_total,
		"initial_roll_d4": initial_roll_d4,
		"initial_roll_d8": initial_roll_d8,
		"combat_pauses_main_timer": combat_pauses_main_timer,
		"pending_permission_request": pending_permission_request.duplicate(true),
	}
