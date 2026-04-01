extends RefCounted
class_name StageState

var stage_name: String = "setup"
var status: String = "pending"
var stage_number: int = 0
var stage_turn_order: Array[String] = []
var turn_order_reversed_from_previous_stage: bool = false
var pending_draft_hands_by_recipient: Dictionary = {}
var active_standard_deck_key: String = ""
var totem_tile_id: String = ""
var storm_tile_id: String = ""
var game_over: bool = false
var winner_player_ids: Array[String] = []
var victory_points_by_player: Dictionary = {}

func to_dictionary() -> Dictionary:
	return {
		"stage_name": stage_name,
		"status": status,
		"stage_number": stage_number,
		"stage_turn_order": stage_turn_order.duplicate(),
		"turn_order_reversed_from_previous_stage": turn_order_reversed_from_previous_stage,
		"pending_draft_hands_by_recipient": pending_draft_hands_by_recipient.duplicate(true),
		"active_standard_deck_key": active_standard_deck_key,
		"totem_tile_id": totem_tile_id,
		"storm_tile_id": storm_tile_id,
		"game_over": game_over,
		"winner_player_ids": winner_player_ids.duplicate(),
		"victory_points_by_player": victory_points_by_player.duplicate(true),
	}
