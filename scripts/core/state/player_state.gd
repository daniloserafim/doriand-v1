extends RefCounted
class_name PlayerState

var player_id: String = ""
var display_name: String = ""
var kingdom_id: String = ""
var initiative_roll: int = 0
var deck_state := DeckState.new()
var combat_state := CombatState.new()
var resource_state := ResourceState.new()
var relic_state := RelicState.new()
var banner_state := BannerState.new()
var buildings: Dictionary = {}
var fortresses: Dictionary = {}
var setup_assets: Dictionary = {}
var pending_draft_hand_card_ids: Array[String] = []
var victory_points: int = 0
var creature_records: Dictionary = {}

func to_dictionary() -> Dictionary:
	var serialized_buildings: Dictionary = {}
	for building_id in buildings.keys():
		var building: BuildingState = buildings[building_id]
		serialized_buildings[building_id] = building.to_dictionary()
	var serialized_fortresses: Dictionary = {}
	for fortress_id in fortresses.keys():
		var fortress: FortressState = fortresses[fortress_id]
		serialized_fortresses[fortress_id] = fortress.to_dictionary()
	return {
		"player_id": player_id,
		"display_name": display_name,
		"kingdom_id": kingdom_id,
		"initiative_roll": initiative_roll,
		"deck_state": deck_state.to_dictionary(),
		"combat_state": combat_state.to_dictionary(),
		"resource_state": resource_state.to_dictionary(),
		"relic_state": relic_state.to_dictionary(),
		"banner_state": banner_state.to_dictionary(),
		"buildings": serialized_buildings,
		"fortresses": serialized_fortresses,
		"setup_assets": setup_assets.duplicate(true),
		"pending_draft_hand_card_ids": pending_draft_hand_card_ids.duplicate(),
		"victory_points": victory_points,
		"creature_records": creature_records.duplicate(true),
	}
