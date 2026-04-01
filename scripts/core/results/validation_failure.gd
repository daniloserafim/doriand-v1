extends RefCounted
class_name ValidationFailure

var action_type: String
var code: String
var message: String
var field_errors: Dictionary
var details: Dictionary

func _init(
	p_action_type: String = "",
	p_code: String = "",
	p_message: String = "",
	p_field_errors: Dictionary = {},
	p_details: Dictionary = {}
) -> void:
	action_type = p_action_type
	code = p_code
	message = p_message
	field_errors = p_field_errors.duplicate(true)
	details = p_details.duplicate(true)

func to_dictionary() -> Dictionary:
	return {
		"result_type": "validation_failure",
		"action_type": action_type,
		"code": code,
		"message": message,
		"field_errors": field_errors.duplicate(true),
		"details": details.duplicate(true),
	}
