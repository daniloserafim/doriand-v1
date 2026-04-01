extends RefCounted
class_name StateMutationResult

var action_type: String
var match_state
var log_entry
var mutations: Array[Dictionary] = []
var emitted_events: Array[String] = []

func _init(p_action_type: String = "", p_match_state = null, p_log_entry = null) -> void:
	action_type = p_action_type
	match_state = p_match_state
	log_entry = p_log_entry

func to_dictionary() -> Dictionary:
	return {
		"result_type": "state_mutation_result",
		"action_type": action_type,
		"mutations": mutations.duplicate(true),
		"emitted_events": emitted_events.duplicate(),
		"log_entry": log_entry.to_dictionary() if log_entry else {},
	}
