extends RefCounted
class_name TimerState

var started_at_turn_number: int = 1
var remaining_seconds: int = 0
var max_seconds: int = 60
var is_paused: bool = false
var timer_kind: String = "turn"
var decision_label: String = ""
var expired: bool = false

func to_dictionary() -> Dictionary:
	return {
		"started_at_turn_number": started_at_turn_number,
		"remaining_seconds": remaining_seconds,
		"max_seconds": max_seconds,
		"is_paused": is_paused,
		"timer_kind": timer_kind,
		"decision_label": decision_label,
		"expired": expired,
	}
