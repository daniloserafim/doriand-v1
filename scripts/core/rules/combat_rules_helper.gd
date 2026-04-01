extends RefCounted
class_name CombatRulesHelper

const ADVANCED_RESOURCE_VALUES := {
	"OU": 1,
	"DM": 2,
	"RU": 3,
	"ES": 6,
}

const MARKER_TYPES := [
	"life",
	"cure",
	"defense",
	"attack",
	"agility",
	"intelligence",
	"vulnerability",
	"weakness",
	"bleeding",
]

const VIRTUE_EFFECTS := {
	"virtue_resolve": {"kind": "ally_marker", "marker_type": "defense", "amount": 2},
	"virtue_mercy": {"kind": "ally_marker", "marker_type": "cure", "amount": 2},
	"virtue_cunning": {"kind": "enemy_marker", "marker_type": "vulnerability", "amount": 1},
	"virtue_stewardship": {"kind": "ally_marker", "marker_type": "life", "amount": 1},
	"virtue_glory": {"kind": "self_marker", "marker_type": "attack", "amount": 2},
	"virtue_patience": {"kind": "self_marker", "marker_type": "agility", "amount": 2},
	"virtue_craft": {"kind": "ally_marker", "marker_type": "defense", "amount": 1},
	"virtue_faith": {"kind": "self_marker", "marker_type": "intelligence", "amount": 2},
	"virtue_ambition": {"kind": "self_marker", "marker_type": "attack", "amount": 1},
}

const ARTIFACT_EFFECTS := {
	"sunsteel_halberd": {"kind": "self_marker", "marker_type": "attack", "amount": 2},
	"moon_key_focus": {"kind": "self_marker", "marker_type": "intelligence", "amount": 2},
	"verdant_buckler": {"kind": "self_marker", "marker_type": "defense", "amount": 2},
	"tide_compass_rig": {"kind": "self_marker", "marker_type": "agility", "amount": 2},
	"ember_crown_mail": {"kind": "self_marker", "marker_type": "defense", "amount": 1},
	"frost_lantern_focus": {"kind": "enemy_marker", "marker_type": "weakness", "amount": 1},
	"obsidian_claw": {"kind": "enemy_marker", "marker_type": "bleeding", "amount": 1},
	"gilded_seal_matrix": {"kind": "ally_marker", "marker_type": "cure", "amount": 1},
	"aurora_choir_bell": {"kind": "ally_marker", "marker_type": "life", "amount": 1},
	"reefknife_harness": {"kind": "self_marker", "marker_type": "attack", "amount": 1},
	"rootplate_yoke": {"kind": "self_marker", "marker_type": "defense", "amount": 2},
	"cinder_ram": {"kind": "structure_bonus", "amount": 4},
	"shadowglass_shroud": {"kind": "self_marker", "marker_type": "agility", "amount": 1},
	"wayfinder_torque": {"kind": "self_marker", "marker_type": "intelligence", "amount": 1},
	"stormwake_anchor": {"kind": "self_marker", "marker_type": "defense", "amount": 1},
}

static func ensure_player_creature_records(match_state: MatchState, player_id: String) -> void:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	if player_state == null:
		return
	for card_instance_id in match_state.card_states.keys():
		var card_state: CardState = match_state.card_states[card_instance_id]
		if card_state.owner_player_id != player_id:
			continue
		var definition := match_state.content_catalog.get_definition(card_state.definition_id)
		if String(definition.get("family", "")) != "creature":
			continue
		if not player_state.creature_records.has(card_instance_id):
			player_state.creature_records[card_instance_id] = {
				"card_instance_id": card_instance_id,
				"bravery": 0,
				"collapsed": false,
				"collapse_turns_remaining": 0,
				"location_kind": "reserve",
				"location_id": "",
				"equipped_artifact_ids": [],
			}
		var record := Dictionary(player_state.creature_records[card_instance_id])
		var filtered_artifacts: Array[String] = []
		for artifact_id in Array(record.get("equipped_artifact_ids", [])):
			var artifact_card_state: CardState = match_state.card_states.get(String(artifact_id))
			if artifact_card_state != null and artifact_card_state.owner_player_id == player_id:
				filtered_artifacts.append(String(artifact_id))
		record["equipped_artifact_ids"] = filtered_artifacts
		player_state.creature_records[card_instance_id] = record

static func available_creature_ids(match_state: MatchState, player_id: String, allow_collapsed: bool = false) -> Array[String]:
	ensure_player_creature_records(match_state, player_id)
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var ids: Array[String] = []
	for card_instance_id in player_state.creature_records.keys():
		var record := Dictionary(player_state.creature_records[card_instance_id])
		var card_state: CardState = match_state.card_states.get(String(card_instance_id))
		if card_state == null or card_state.owner_player_id != player_id:
			continue
		if not allow_collapsed and bool(record.get("collapsed", false)):
			continue
		if String(card_state.zone) == "common_cemetery" or String(card_state.zone) == "removed_from_game":
			continue
		ids.append(String(card_instance_id))
	ids.sort()
	return ids

static func get_owned_artifact_ids(match_state: MatchState, player_id: String) -> Array[String]:
	var artifact_ids: Array[String] = []
	for card_instance_id in match_state.card_states.keys():
		var card_state: CardState = match_state.card_states[card_instance_id]
		if card_state.owner_player_id != player_id:
			continue
		var definition := match_state.content_catalog.get_definition(card_state.definition_id)
		if String(definition.get("family", "")) != "artifact":
			continue
		if ["common_cemetery", "removed_from_game"].has(String(card_state.zone)):
			continue
		artifact_ids.append(String(card_instance_id))
	artifact_ids.sort()
	return artifact_ids

static func get_owned_combat_magic_ids(match_state: MatchState, player_id: String) -> Array[String]:
	var magic_ids: Array[String] = []
	var player_state: PlayerState = match_state.get_player_state(player_id)
	if player_state == null:
		return magic_ids
	for card_instance_id in player_state.deck_state.grimoire_card_ids:
		var card_state: CardState = match_state.card_states.get(String(card_instance_id))
		if card_state == null:
			continue
		var definition := match_state.content_catalog.get_definition(card_state.definition_id)
		if String(definition.get("family", "")) == "magic" and String(definition.get("timing", "")) == "combat":
			magic_ids.append(String(card_instance_id))
	return magic_ids

static func get_kingdom_virtue_ids(match_state: MatchState, player_id: String) -> Array[String]:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	if player_state == null:
		return []
	var kingdom := match_state.content_catalog.get_definition(player_state.kingdom_id)
	var virtue_ids: Array[String] = []
	for virtue_id in Array(kingdom.get("virtues", [])):
		virtue_ids.append(String(virtue_id))
	return virtue_ids

static func build_participant_from_creature(match_state: MatchState, player_id: String, card_instance_id: String, side: String, role: String) -> Dictionary:
	ensure_player_creature_records(match_state, player_id)
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var record := Dictionary(player_state.creature_records.get(card_instance_id, {}))
	var card_state: CardState = match_state.card_states.get(card_instance_id)
	var definition := match_state.content_catalog.get_definition(card_state.definition_id)
	var size := String(definition.get("size", "medium"))
	var morphology := Dictionary(definition.get("morphology", {}))
	var slots := Dictionary(morphology.get("slots", {}))
	var features: Array = Array(morphology.get("features", []))
	var base_life := 4
	var base_defense := 1
	var attack_dice := 1
	var attack_sides := 6
	var base_agility := 4
	var base_intelligence := 2
	match size:
		"small":
			base_life = 3
			base_defense = 1
			base_agility = 6
		"medium":
			base_life = 4
			base_defense = 2
			base_agility = 5
		"large":
			base_life = 6
			base_defense = 3
			base_agility = 4
			attack_dice = 2
		"colossal":
			base_life = 8
			base_defense = 4
			base_agility = 3
			attack_dice = 3
	if features.has("fast") or features.has("nimble") or features.has("flying"):
		base_agility += 1
	if features.has("heavy") or features.has("massive"):
		base_agility = max(2, base_agility - 1)
	base_defense += int(slots.get("armor", 0))
	base_intelligence += int(slots.get("focus", 0))
	if Array(definition.get("class_emblems", [])).has("mystic"):
		base_intelligence += 1
	var collapsed := bool(record.get("collapsed", false))
	var starting_life := int(floor(float(base_life) / 2.0)) if collapsed and role == "guardian" else base_life
	var participant_id := "participant_%s_%s_%s" % [side, player_id, card_instance_id]
	return {
		"participant_id": participant_id,
		"card_instance_id": card_instance_id,
		"definition_id": card_state.definition_id,
		"name": String(definition.get("name", card_instance_id)),
		"owner_player_id": player_id,
		"controller_player_id": player_id,
		"side": side,
		"role": role,
		"is_sentinel": false,
		"is_structure": false,
		"base_life": base_life,
		"life_current": starting_life,
		"base_defense": base_defense,
		"defense_current": base_defense,
		"attack_dice_count": attack_dice,
		"attack_die_sides": attack_sides,
		"base_agility": base_agility,
		"base_intelligence": base_intelligence,
		"bravery": int(record.get("bravery", 0)),
		"collapsed": collapsed,
		"collapse_turns_remaining": int(record.get("collapse_turns_remaining", 0)),
		"equipped_artifact_ids": Array(record.get("equipped_artifact_ids", [])).duplicate(),
		"markers": empty_marker_set(),
		"used_artifact_ids": [],
		"used_magic_ids": [],
		"actions_taken_this_subturn": [],
		"pending_structure_bonus": 0,
		"fled": false,
		"defeated": false,
	}

static func build_sentinel_participant(match_state: MatchState, sentinel_definition_id: String) -> Dictionary:
	var stage_number: int = maxi(1, match_state.stage_state.stage_number)
	var definition := match_state.content_catalog.get_definition(sentinel_definition_id)
	return {
		"participant_id": "participant_defenders_sentinel_%s" % sentinel_definition_id,
		"card_instance_id": "",
		"definition_id": sentinel_definition_id,
		"name": String(definition.get("name", sentinel_definition_id)),
		"owner_player_id": "",
		"controller_player_id": "",
		"side": "defenders",
		"role": "sentinel",
		"is_sentinel": true,
		"is_structure": false,
		"base_life": 4 + stage_number,
		"life_current": 4 + stage_number,
		"base_defense": 2 + int(stage_number / 2),
		"defense_current": 2 + int(stage_number / 2),
		"attack_dice_count": 1 + int(stage_number / 3),
		"attack_die_sides": 6,
		"base_agility": 4 + int(stage_number / 2),
		"base_intelligence": 2 + int(stage_number / 2),
		"bravery": 0,
		"collapsed": false,
		"collapse_turns_remaining": 0,
		"equipped_artifact_ids": [],
		"markers": empty_marker_set(),
		"used_artifact_ids": [],
		"used_magic_ids": [],
		"actions_taken_this_subturn": [],
		"pending_structure_bonus": 0,
		"fled": false,
		"defeated": false,
	}

static func empty_marker_set() -> Dictionary:
	var markers := {}
	for marker_type in MARKER_TYPES:
		markers[marker_type] = 0
	return markers

static func get_total_life(participant: Dictionary) -> int:
	return max(1, int(participant.get("base_life", 1)) + int(Dictionary(participant.get("markers", {})).get("life", 0)))

static func get_total_defense(participant: Dictionary) -> int:
	return max(0, int(participant.get("base_defense", 0)) + int(Dictionary(participant.get("markers", {})).get("defense", 0)))

static func get_agility(participant: Dictionary) -> int:
	return max(1, int(participant.get("base_agility", 1)) + int(Dictionary(participant.get("markers", {})).get("agility", 0)))

static func get_intelligence(participant: Dictionary) -> int:
	return max(0, int(participant.get("base_intelligence", 0)) + int(Dictionary(participant.get("markers", {})).get("intelligence", 0)))

static func get_attack_bonus(participant: Dictionary) -> int:
	return int(Dictionary(participant.get("markers", {})).get("attack", 0))

static func apply_marker(participant: Dictionary, marker_type: String, amount: int) -> Dictionary:
	var updated := participant.duplicate(true)
	var markers := Dictionary(updated.get("markers", {}))
	if marker_type == "vulnerability" or marker_type == "weakness":
		markers[marker_type] = 1 if amount > 0 else 0
	else:
		markers[marker_type] = max(0, int(markers.get(marker_type, 0)) + amount)
	updated["markers"] = markers
	if marker_type == "cure" and amount > 0:
		updated["life_current"] = min(get_total_life(updated), int(updated.get("life_current", 0)) + amount)
		markers["cure"] = max(0, int(markers.get("cure", 0)) - amount)
	if marker_type == "life" and amount > 0:
		updated["life_current"] = min(get_total_life(updated), int(updated.get("life_current", 0)) + amount)
	if marker_type == "defense" and amount > 0:
		updated["defense_current"] = min(get_total_defense(updated), int(updated.get("defense_current", 0)) + amount)
	return updated

static func preview_damage_range(attacker: Dictionary, target: Dictionary, structure_attack: bool = false) -> Dictionary:
	var dice_count := int(attacker.get("attack_dice_count", 1))
	var die_sides := int(attacker.get("attack_die_sides", 6))
	var bonus := get_attack_bonus(attacker)
	var weakness := int(Dictionary(attacker.get("markers", {})).get("weakness", 0)) > 0
	var vulnerability := int(Dictionary(target.get("markers", {})).get("vulnerability", 0)) > 0
	var min_damage := dice_count + bonus
	var max_damage := (dice_count * die_sides) + bonus
	if structure_attack:
		min_damage += int(attacker.get("pending_structure_bonus", 0))
		max_damage += int(attacker.get("pending_structure_bonus", 0))
	if weakness:
		min_damage = int(floor(float(min_damage) / 2.0))
		max_damage = int(floor(float(max_damage) / 2.0))
	if vulnerability:
		min_damage *= 2
		max_damage *= 2
	return {"min_damage": max(0, min_damage), "max_damage": max(0, max_damage)}

static func roll_attack_damage(random_provider: RandomProvider, attacker: Dictionary, target: Dictionary, structure_attack: bool = false) -> Dictionary:
	var dice_count := int(attacker.get("attack_dice_count", 1))
	var die_sides := int(attacker.get("attack_die_sides", 6))
	var rolls := random_provider.roll_dice(dice_count, die_sides)
	var total := 0
	var critical := true
	for roll in rolls:
		total += int(roll)
		if int(roll) != die_sides:
			critical = false
	if critical:
		for chained_roll in random_provider.roll_dice(dice_count, die_sides):
			total += int(chained_roll)
	var bonus := get_attack_bonus(attacker)
	total += bonus
	if structure_attack:
		total += int(attacker.get("pending_structure_bonus", 0))
	var weakness := int(Dictionary(attacker.get("markers", {})).get("weakness", 0)) > 0
	if weakness:
		total = int(floor(float(total) / 2.0))
	var vulnerability := int(Dictionary(target.get("markers", {})).get("vulnerability", 0)) > 0
	if vulnerability:
		total *= 2
	return {
		"rolls": rolls,
		"damage": max(0, total),
		"critical": critical,
	}

static func apply_damage_to_participant(participant: Dictionary, damage: int) -> Dictionary:
	var updated: Dictionary = participant.duplicate(true)
	var remaining: int = maxi(0, damage)
	var defense_current := int(updated.get("defense_current", 0))
	var life_current := int(updated.get("life_current", 0))
	if defense_current > 0 and remaining > 0:
		var absorbed: int = mini(defense_current, remaining)
		defense_current -= absorbed
		remaining -= absorbed
	if remaining > 0:
		life_current = max(0, life_current - remaining)
	updated["defense_current"] = defense_current
	updated["life_current"] = life_current
	var markers := Dictionary(updated.get("markers", {}))
	if int(markers.get("vulnerability", 0)) > 0:
		markers["vulnerability"] = 0
	updated["markers"] = markers
	if life_current <= 0:
		updated["defeated"] = true
	return evaluate_collapse(updated)

static func evaluate_collapse(participant: Dictionary) -> Dictionary:
	var updated: Dictionary = participant.duplicate(true)
	var life_total: int = get_total_life(updated)
	var defense_total: int = maxi(1, get_total_defense(updated))
	var collapsed := bool(updated.get("collapsed", false))
	if int(updated.get("life_current", 0)) > 0 and (int(updated.get("life_current", 0)) * 2 < life_total or int(updated.get("defense_current", 0)) * 2 < defense_total):
		collapsed = true
		var bravery := int(updated.get("bravery", 0))
		updated["collapse_turns_remaining"] = 2 if bravery >= 3 else 3
	updated["collapsed"] = collapsed
	return updated

static func reset_subturn_state(participant: Dictionary) -> Dictionary:
	var updated := participant.duplicate(true)
	updated["actions_taken_this_subturn"] = []
	updated["pending_structure_bonus"] = 0
	return updated

static func finish_subturn(participant: Dictionary) -> Dictionary:
	var updated := participant.duplicate(true)
	var markers := Dictionary(updated.get("markers", {}))
	if int(markers.get("bleeding", 0)) > 0 and int(updated.get("life_current", 0)) > 0:
		updated["life_current"] = max(0, int(updated.get("life_current", 0)) - 1)
	updated = evaluate_collapse(updated)
	if int(updated.get("life_current", 0)) <= 0:
		updated["defeated"] = true
	return reset_subturn_state(updated)

static func restore_creature_record_from_participant(match_state: MatchState, participant: Dictionary) -> void:
	if bool(participant.get("is_sentinel", false)) or bool(participant.get("is_structure", false)):
		return
	var owner_player_id := String(participant.get("owner_player_id", ""))
	var card_instance_id := String(participant.get("card_instance_id", ""))
	if owner_player_id == "" or card_instance_id == "":
		return
	ensure_player_creature_records(match_state, owner_player_id)
	var player_state: PlayerState = match_state.get_player_state(owner_player_id)
	var record := Dictionary(player_state.creature_records.get(card_instance_id, {}))
	record["bravery"] = int(participant.get("bravery", 0))
	record["collapsed"] = bool(participant.get("collapsed", false))
	record["collapse_turns_remaining"] = int(participant.get("collapse_turns_remaining", 0))
	record["equipped_artifact_ids"] = Array(participant.get("equipped_artifact_ids", [])).duplicate()
	player_state.creature_records[card_instance_id] = record

static func decrease_collapse_timers_for_player(match_state: MatchState, player_id: String) -> void:
	ensure_player_creature_records(match_state, player_id)
	var player_state: PlayerState = match_state.get_player_state(player_id)
	for creature_id in player_state.creature_records.keys():
		var record := Dictionary(player_state.creature_records[creature_id])
		var turns_remaining := int(record.get("collapse_turns_remaining", 0))
		if turns_remaining > 0:
			turns_remaining -= 1
			record["collapse_turns_remaining"] = turns_remaining
			record["collapsed"] = turns_remaining > 0
			player_state.creature_records[creature_id] = record

static func find_light_of_destiny_owner(match_state: MatchState) -> String:
	for player_id in match_state.get_player_ids():
		var player_state: PlayerState = match_state.get_player_state(player_id)
		if player_state.relic_state.relic_ids.has("light_of_destiny"):
			return player_id
	return ""

static func tie_candidates_by_distance(match_state: MatchState, player_id: String, source_vertex_id: String) -> Array[Dictionary]:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	if player_state == null:
		return []
	var occupancy_by_fortress: Dictionary = {}
	for creature_id in player_state.creature_records.keys():
		var record := Dictionary(player_state.creature_records[creature_id])
		if String(record.get("location_kind", "")) == "fortress":
			occupancy_by_fortress[String(record.get("location_id", ""))] = true
	var candidates: Array[Dictionary] = []
	for fortress_id in player_state.fortresses.keys():
		if occupancy_by_fortress.has(fortress_id):
			continue
		var fortress: FortressState = player_state.fortresses[fortress_id]
		var distance := BoardGraphUtilities.distance_in_number_of_paths(match_state.board_state, source_vertex_id, fortress.vertex_id)
		if distance < 0:
			continue
		candidates.append({"fortress_id": fortress_id, "distance": distance, "vertex_id": fortress.vertex_id})
	for index in range(candidates.size()):
		for compare_index in range(index + 1, candidates.size()):
			var a: Dictionary = candidates[index]
			var b: Dictionary = candidates[compare_index]
			var swap_needed := false
			if int(a.get("distance", 999)) > int(b.get("distance", 999)):
				swap_needed = true
			elif int(a.get("distance", 999)) == int(b.get("distance", 999)) and String(a.get("fortress_id", "")) > String(b.get("fortress_id", "")):
				swap_needed = true
			if swap_needed:
				candidates[index] = b
				candidates[compare_index] = a
	return candidates

static func has_dungeon_space(match_state: MatchState, player_id: String) -> bool:
	var player_state: PlayerState = match_state.get_player_state(player_id)
	if player_state == null:
		return false
	var used_slots := 0
	for creature_id in player_state.creature_records.keys():
		var record := Dictionary(player_state.creature_records[creature_id])
		if String(record.get("location_kind", "")) == "dungeon":
			used_slots += 1
	var capacity := match_state.content_catalog.get_stage_capacity_limit(match_state.stage_state.stage_number, "dungeon")
	if capacity <= 0:
		capacity = int(player_state.setup_assets.get("dungeon", 0))
	return used_slots < capacity

static func auto_equip_artifacts(match_state: MatchState, player_id: String, selected_creature_ids: Array[String]) -> void:
	ensure_player_creature_records(match_state, player_id)
	var player_state: PlayerState = match_state.get_player_state(player_id)
	var equipped: Dictionary = {}
	for creature_id in player_state.creature_records.keys():
		for artifact_id in Array(Dictionary(player_state.creature_records[creature_id]).get("equipped_artifact_ids", [])):
			equipped[String(artifact_id)] = true
	for artifact_id in get_owned_artifact_ids(match_state, player_id):
		if equipped.has(artifact_id):
			continue
		var artifact_card_state: CardState = match_state.card_states.get(artifact_id)
		for creature_id in selected_creature_ids:
			var compatibility := match_state.content_catalog.can_creature_use_support(
				match_state.card_states[creature_id].definition_id,
				artifact_card_state.definition_id
			)
			if bool(compatibility.get("ok", false)):
				var record := Dictionary(player_state.creature_records[creature_id])
				var artifact_ids: Array[String] = Array(record.get("equipped_artifact_ids", [])).duplicate()
				if artifact_ids.size() >= 1:
					continue
				artifact_ids.append(artifact_id)
				record["equipped_artifact_ids"] = artifact_ids
				player_state.creature_records[creature_id] = record
				equipped[artifact_id] = true
				break

static func structure_reference(match_state: MatchState, target_kind: String, target_id: String) -> Dictionary:
	if target_kind == "fortress":
		for player_id in match_state.get_player_ids():
			var player_state: PlayerState = match_state.get_player_state(player_id)
			if player_state.fortresses.has(target_id):
				return {"owner_player_id": player_id, "data": player_state.fortresses[target_id], "kind": "fortress"}
	elif target_kind == "building":
		for player_id in match_state.get_player_ids():
			var player_state: PlayerState = match_state.get_player_state(player_id)
			if player_state.buildings.has(target_id):
				return {"owner_player_id": player_id, "data": player_state.buildings[target_id], "kind": "building"}
	return {}

static func current_structure_defense(structure_ref: Dictionary) -> int:
	if structure_ref.is_empty():
		return 0
	var kind := String(structure_ref.get("kind", ""))
	if kind == "fortress":
		var fortress: FortressState = structure_ref.get("data")
		if fortress.collapsed:
			return max(1, int(floor(float(fortress.defense_value) / 2.0)))
		return fortress.defense_value
	var building: BuildingState = structure_ref.get("data")
	return building.defense_value

static func apply_structure_collapse_if_needed(structure_ref: Dictionary, attack_total: int) -> Array[String]:
	var detail_lines: Array[String] = []
	if structure_ref.is_empty():
		return detail_lines
	if String(structure_ref.get("kind", "")) != "fortress":
		return detail_lines
	var fortress: FortressState = structure_ref.get("data")
	if attack_total > int(floor(float(fortress.defense_value) / 2.0)) and attack_total <= fortress.defense_value:
		fortress.collapsed = true
		fortress.collapsed_defense_value = max(1, int(floor(float(fortress.defense_value) / 2.0)))
		detail_lines.append("Fortress %s collapsed and will defend future combats at %d defense until restored." % [fortress.fortress_id, fortress.collapsed_defense_value])
	return detail_lines

static func compute_bet_gold_value(bet_resources: Dictionary) -> int:
	var total := 0
	for resource_id in bet_resources.keys():
		total += int(bet_resources[resource_id]) * int(ADVANCED_RESOURCE_VALUES.get(String(resource_id), 0))
	return total

static func reset_combat_markers(participant: Dictionary) -> Dictionary:
	var updated := participant.duplicate(true)
	updated["markers"] = empty_marker_set()
	updated["actions_taken_this_subturn"] = []
	updated["pending_structure_bonus"] = 0
	return updated
