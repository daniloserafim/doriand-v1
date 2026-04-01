extends RefCounted
class_name RoundState

var round_number: int = 1
var current_stage_name: String = "setup"

func to_dictionary() -> Dictionary:
	return {
		"round_number": round_number,
		"current_stage_name": current_stage_name,
	}
