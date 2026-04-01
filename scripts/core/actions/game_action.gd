extends RefCounted
class_name GameAction

var action_type: String
var player_id: String
var payload: Dictionary

func _init(p_action_type: String = "", p_player_id: String = "", p_payload: Dictionary = {}) -> void:
	action_type = p_action_type
	player_id = p_player_id
	payload = p_payload.duplicate(true)

func to_dictionary() -> Dictionary:
	return {
		"action_type": action_type,
		"player_id": player_id,
		"payload": payload.duplicate(true),
	}
