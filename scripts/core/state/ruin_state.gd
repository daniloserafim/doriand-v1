extends RefCounted
class_name RuinState

var ruin_id: String = ""
var vertex_id: String = ""
var discovered: bool = false
var is_public: bool = true

func to_dictionary() -> Dictionary:
	return {
		"ruin_id": ruin_id,
		"vertex_id": vertex_id,
		"discovered": discovered,
		"is_public": is_public,
	}
