extends RefCounted
class_name ActionLogEntry

var sequence_id: int = 0
var stage_name: String = ""
var round_number: int = 0
var turn_number: int = 0
var acting_player_id: String = ""
var action_type: String = ""
var action_payload: Dictionary = {}
var summary: String = ""
var mutations: Array[Dictionary] = []
var detail_lines: Array[String] = []

func to_dictionary() -> Dictionary:
	return {
		"sequence_id": sequence_id,
		"stage_name": stage_name,
		"round_number": round_number,
		"turn_number": turn_number,
		"acting_player_id": acting_player_id,
		"action_type": action_type,
		"action_payload": action_payload.duplicate(true),
		"summary": summary,
		"mutations": mutations.duplicate(true),
		"detail_lines": detail_lines.duplicate(),
	}
