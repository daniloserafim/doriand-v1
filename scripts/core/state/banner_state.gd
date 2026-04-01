extends RefCounted
class_name BannerState

var controlled_edge_ids: Array[String] = []
var controlled_tile_ids: Array[String] = []
var claimed_banner_ids: Array[String] = []
var active_banner_ids: Array[String] = []
var tracked_creature_id_by_banner: Dictionary = {}
var metrics: Dictionary = {}

func to_dictionary() -> Dictionary:
	return {
		"controlled_edge_ids": controlled_edge_ids.duplicate(),
		"controlled_tile_ids": controlled_tile_ids.duplicate(),
		"claimed_banner_ids": claimed_banner_ids.duplicate(),
		"active_banner_ids": active_banner_ids.duplicate(),
		"tracked_creature_id_by_banner": tracked_creature_id_by_banner.duplicate(true),
		"metrics": metrics.duplicate(true),
	}
