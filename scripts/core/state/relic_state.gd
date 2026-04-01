extends RefCounted
class_name RelicState

var relic_ids: Array[String] = []
var equipped_fortress_id: String = ""
var host_fortress_by_relic_id: Dictionary = {}
var inactive_relic_ids: Array[String] = []

func to_dictionary() -> Dictionary:
	return {
		"relic_ids": relic_ids.duplicate(),
		"equipped_fortress_id": equipped_fortress_id,
		"host_fortress_by_relic_id": host_fortress_by_relic_id.duplicate(true),
		"inactive_relic_ids": inactive_relic_ids.duplicate(),
	}
