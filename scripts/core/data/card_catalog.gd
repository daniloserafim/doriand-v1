extends RefCounted
class_name CardCatalog

const Log := preload("res://scripts/core/debug/logger.gd")

const CARD_COLLECTION_KEYS := [
	"creature_cards",
	"magic_cards",
	"artifact_cards",
	"upgrade_cards",
	"impulse_cards",
	"relic_cards",
	"sentinel_cards",
	"chaos_cards",
]
const REQUIRED_MANIFEST_KEYS = [
	"creature_cards",
	"magic_cards",
	"artifact_cards",
	"upgrade_cards",
	"impulse_cards",
	"relic_cards",
	"sentinel_cards",
	"chaos_cards",
	"virtues",
	"terrain_definitions",
	"kingdom_definitions",
	"banner_definitions",
	"construction_definitions",
	"marker_definitions",
	"stage_decks",
]
const SIZE_RANK := {
	"small": 1,
	"medium": 2,
	"large": 3,
	"colossal": 4,
}
const FORTRESS_UPGRADE_CLASSES := {
	"bastion": true,
	"garrison": true,
	"works": true,
}
const PACT_UPGRADE_CLASSES := {
	"mandate": true,
	"pact": true,
}
const CAPACITY_KEYS := ["inventory", "grimoire", "fortress", "dungeon", "pact"]

var manifest: Dictionary = {}
var content_version: String = ""
var content_name: String = ""
var definitions_by_id: Dictionary = {}
var aliases_by_key: Dictionary = {}
var collections: Dictionary = {}
var standard_pools_by_id: Dictionary = {}
var stage_profiles_by_number: Dictionary = {}
var setup_relic_ids: Array[String] = []
var starting_grimoire_definition_ids: Array[String] = []
var common_deck_definition_ids: Dictionary = {}
var terrain_resource_options: Dictionary = {}
var board_terrain_counts: Dictionary = {}
var food_resource_ids: Array[String] = []
var marker_back_ids: Array[String] = []
var marker_front_values: Array[int] = []
var ruin_count: int = 5
var validation_errors: Array[String] = []
var validation_warnings: Array[String] = []

func load_from_file(path: String) -> CardCatalog:
	_reset()
	Log.log("Loading card catalog.", "content", {"manifest_path": path})
	var manifest_payload = _load_json_file(path, "content manifest")
	if typeof(manifest_payload) != TYPE_DICTIONARY:
		_error("Content manifest must be a JSON object at %s." % path)
		return self
	manifest = manifest_payload
	content_version = String(manifest.get("content_version", ""))
	content_name = String(manifest.get("content_name", ""))
	var files := Dictionary(manifest.get("files", {}))
	for required_key in REQUIRED_MANIFEST_KEYS:
		if not files.has(required_key):
			_error("Content manifest is missing required file key `%s`." % required_key)
	if not validation_errors.is_empty():
		return self
	for collection_key in CARD_COLLECTION_KEYS:
		_load_collection_file(collection_key, String(files.get(collection_key, "")))
	_load_collection_file("virtues", String(files.get("virtues", "")))
	_load_collection_file("kingdom_definitions", String(files.get("kingdom_definitions", "")))
	_load_collection_file("banner_definitions", String(files.get("banner_definitions", "")))
	_load_collection_file("construction_definitions", String(files.get("construction_definitions", "")))
	_load_terrain_definitions(String(files.get("terrain_definitions", "")))
	_load_marker_definitions(String(files.get("marker_definitions", "")))
	_load_stage_decks(String(files.get("stage_decks", "")))
	_validate_cross_references()
	Log.log("Card catalog load finished.", "content", {
		"manifest_path": path,
		"content_name": content_name,
		"content_version": content_version,
		"error_count": validation_errors.size(),
		"warning_count": validation_warnings.size(),
		"is_valid": is_valid(),
	})
	return self

func is_valid() -> bool:
	return validation_errors.is_empty()

func has_definition(definition_id: String) -> bool:
	return definitions_by_id.has(resolve_id(definition_id))

func get_definition(definition_id: String) -> Dictionary:
	return definitions_by_id.get(resolve_id(definition_id), {})

func resolve_id(raw_id: String) -> String:
	var normalized := _normalize_key(raw_id)
	return String(aliases_by_key.get(normalized, normalized))

func get_collection(collection_key: String) -> Array:
	return Array(collections.get(collection_key, [])).duplicate(true)

func get_stage_profile(stage_number: int) -> Dictionary:
	return Dictionary(stage_profiles_by_number.get(stage_number, {})).duplicate(true)

func get_common_deck_definition_ids(deck_name: String) -> Array[String]:
	var ids: Array[String] = []
	for definition_id in Array(common_deck_definition_ids.get(deck_name, [])):
		ids.append(String(definition_id))
	return ids

func build_standard_stage_blueprint(stage_number: int) -> Array[Dictionary]:
	var profile := get_stage_profile(stage_number)
	if profile.is_empty():
		return []
	var pool_id := String(profile.get("standard_pool_id", ""))
	var pool := Array(standard_pools_by_id.get(pool_id, []))
	var level_override := int(profile.get("level_override", stage_number))
	var blueprint: Array[Dictionary] = []
	for entry in pool:
		var definition_id := String(entry.get("card_id", ""))
		var quantity := int(entry.get("quantity", 0))
		for _index in range(quantity):
			blueprint.append({
				"definition_id": definition_id,
				"stage_level": level_override,
			})
	return blueprint

func get_debug_sections() -> Array[Dictionary]:
	var sections: Array[Dictionary] = []
	var keys: Array[String] = []
	for key in collections.keys():
		keys.append(String(key))
	keys.sort()
	for key in keys:
		sections.append({
			"id": key,
			"label": key,
			"items": Array(collections[key]).duplicate(true),
		})
	sections.append({
		"id": "stage_profiles",
		"label": "stage_profiles",
		"items": stage_profiles_by_number.values().duplicate(true),
	})
	sections.append({
		"id": "standard_pools",
		"label": "standard_pools",
		"items": standard_pools_by_id.values().duplicate(true),
	})
	sections.append({
		"id": "warnings",
		"label": "warnings",
		"items": validation_warnings.duplicate(),
	})
	return sections

func can_creature_use_support(creature_id: String, support_id: String) -> Dictionary:
	var creature := get_definition(creature_id)
	var support := get_definition(support_id)
	var errors: Array[String] = []
	if creature.is_empty():
		errors.append("Unknown creature `%s`." % creature_id)
	if support.is_empty():
		errors.append("Unknown support card `%s`." % support_id)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}
	var family := String(support.get("family", ""))
	if not ["magic", "artifact"].has(family):
		errors.append("%s is not a magic or artifact card." % String(support.get("id", support_id)))
		return {"ok": false, "errors": errors}
	var creature_classes := _string_array(creature.get("class_emblems", []))
	for required_class in _string_array(support.get("required_class_emblems", [])):
		if not creature_classes.has(required_class):
			errors.append("Missing required class emblem `%s`." % required_class)
	var required_order := String(support.get("required_order", ""))
	if required_order != "" and String(creature.get("order", "")) != required_order:
		errors.append("Required order `%s` does not match creature order `%s`." % [required_order, String(creature.get("order", ""))])
	if family == "artifact":
		var creature_size := String(creature.get("size", ""))
		var required_size := String(support.get("size_requirement", ""))
		if int(SIZE_RANK.get(creature_size, 0)) < int(SIZE_RANK.get(required_size, 0)):
			errors.append("Creature size `%s` does not satisfy artifact size requirement `%s`." % [creature_size, required_size])
	var available_slots := Dictionary(Dictionary(creature.get("morphology", {})).get("slots", {}))
	for slot_name in Dictionary(support.get("required_morphology_slots", {})).keys():
		var required_amount := int(support["required_morphology_slots"][slot_name])
		var available_amount := int(available_slots.get(slot_name, 0))
		if available_amount < required_amount:
			errors.append("Creature needs %d `%s` slots but only has %d." % [required_amount, String(slot_name), available_amount])
	return {"ok": errors.is_empty(), "errors": errors}

func get_stage_capacity_limit(stage_number: int, capacity_key: String) -> int:
	var profile := get_stage_profile(stage_number)
	return int(Dictionary(profile.get("capacities", {})).get(capacity_key, 0))

func _reset() -> void:
	manifest.clear()
	content_version = ""
	content_name = ""
	definitions_by_id.clear()
	aliases_by_key.clear()
	collections.clear()
	standard_pools_by_id.clear()
	stage_profiles_by_number.clear()
	setup_relic_ids.clear()
	starting_grimoire_definition_ids.clear()
	common_deck_definition_ids.clear()
	terrain_resource_options.clear()
	board_terrain_counts.clear()
	food_resource_ids.clear()
	marker_back_ids.clear()
	marker_front_values.clear()
	ruin_count = 5
	validation_errors.clear()
	validation_warnings.clear()

func _load_collection_file(collection_key: String, path: String) -> void:
	var payload = _load_json_file(path, collection_key)
	if typeof(payload) != TYPE_ARRAY:
		_error("Content file `%s` must contain a JSON array." % collection_key)
		return
	var normalized_entries: Array = []
	for entry in payload:
		if typeof(entry) != TYPE_DICTIONARY:
			_error("Every entry in `%s` must be a JSON object." % collection_key)
			continue
		var normalized := _normalize_entry(Dictionary(entry), collection_key)
		_validate_entry_schema(collection_key, normalized)
		if collection_key in CARD_COLLECTION_KEYS or collection_key in ["virtues", "kingdom_definitions", "banner_definitions", "construction_definitions"]:
			_register_entry(collection_key, normalized)
		normalized_entries.append(normalized)
	collections[collection_key] = normalized_entries

func _load_terrain_definitions(path: String) -> void:
	var payload = _load_json_file(path, "terrain_definitions")
	if typeof(payload) != TYPE_DICTIONARY:
		_error("Terrain definitions must be a JSON object.")
		return
	board_terrain_counts = Dictionary(payload.get("board_terrain_counts", {})).duplicate(true)
	var entries := Array(payload.get("terrain_definitions", []))
	collections["terrain_definitions"] = []
	var terrain_entries: Array = []
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			_error("Terrain definitions must contain only objects.")
			continue
		var normalized := _normalize_entry(Dictionary(entry), "terrain_definitions")
		if String(normalized.get("id", "")) == "":
			_error("Terrain definitions require an id.")
			continue
		if _string_array(normalized.get("resource_options", [])).is_empty():
			_error("Terrain `%s` is missing resource options." % String(normalized.get("id", "")))
		terrain_resource_options[String(normalized["id"])] = _string_array(normalized.get("resource_options", []))
		if bool(normalized.get("food", false)):
			for resource_id in _string_array(normalized.get("resource_options", [])):
				if not food_resource_ids.has(resource_id):
					food_resource_ids.append(resource_id)
		_register_entry("terrain_definitions", normalized)
		terrain_entries.append(normalized)
	collections["terrain_definitions"] = terrain_entries
	var total_tiles := 0
	for terrain_id in board_terrain_counts.keys():
		total_tiles += int(board_terrain_counts[terrain_id])
	if total_tiles != 52:
		_error("Board terrain counts must sum to 52 tiles. Found %d." % total_tiles)

func _load_marker_definitions(path: String) -> void:
	var payload = _load_json_file(path, "marker_definitions")
	if typeof(payload) != TYPE_DICTIONARY:
		_error("Marker definitions must be a JSON object.")
		return
	ruin_count = int(payload.get("ruin_count", 5))
	for marker_id in Array(payload.get("marker_back_ids", [])):
		marker_back_ids.append(String(marker_id))
	var distribution := Array(payload.get("marker_front_distribution", []))
	for entry in distribution:
		if typeof(entry) != TYPE_DICTIONARY:
			_error("Marker front distribution entries must be objects.")
			continue
		var value := int(entry.get("value", 0))
		var count := int(entry.get("count", 0))
		for _index in range(count):
			marker_front_values.append(value)
	collections["marker_definitions"] = [payload.duplicate(true)]
	if marker_back_ids.size() != 52:
		_error("Marker definitions must declare exactly 52 back ids.")
	if marker_front_values.size() != 52:
		_error("Marker definitions must expand to exactly 52 front values.")

func _load_stage_decks(path: String) -> void:
	var payload = _load_json_file(path, "stage_decks")
	if typeof(payload) != TYPE_DICTIONARY:
		_error("Stage deck definitions must be a JSON object.")
		return
	var setup := Dictionary(payload.get("setup", {}))
	starting_grimoire_definition_ids = _string_array(setup.get("starting_grimoire_definition_ids", []))
	setup_relic_ids = _string_array(setup.get("setup_relic_ids", []))
	var common_decks := Dictionary(payload.get("common_decks", {}))
	for deck_name in common_decks.keys():
		common_deck_definition_ids[String(deck_name)] = _string_array(common_decks[deck_name])
	for pool in Array(payload.get("standard_pools", [])):
		if typeof(pool) != TYPE_DICTIONARY:
			_error("Standard pools must contain only objects.")
			continue
		var pool_id := String(pool.get("id", ""))
		if pool_id == "":
			_error("Every standard pool needs an id.")
			continue
		var entries: Array = []
		var card_total := 0
		for entry in Array(pool.get("entries", [])):
			if typeof(entry) != TYPE_DICTIONARY:
				_error("Standard pool `%s` contains a non-object entry." % pool_id)
				continue
			var normalized_entry := {
				"card_id": resolve_id(String(entry.get("card_id", ""))),
				"quantity": int(entry.get("quantity", 0)),
			}
			if String(normalized_entry["card_id"]) == "":
				_error("Standard pool `%s` contains an empty card id." % pool_id)
			if int(normalized_entry["quantity"]) <= 0:
				_error("Standard pool `%s` contains a non-positive quantity for `%s`." % [pool_id, String(normalized_entry["card_id"])])
			card_total += int(normalized_entry["quantity"])
			entries.append(normalized_entry)
		standard_pools_by_id[pool_id] = entries
		if card_total != 100:
			_error("Standard pool `%s` must contain exactly 100 cards. Found %d." % [pool_id, card_total])
	for profile in Array(payload.get("stage_profiles", [])):
		if typeof(profile) != TYPE_DICTIONARY:
			_error("Stage profiles must contain only objects.")
			continue
		var stage_number := int(profile.get("stage_number", 0))
		var normalized_profile := {
			"stage_number": stage_number,
			"stage_name": String(profile.get("stage_name", "stage_%d" % stage_number)),
			"standard_pool_id": String(profile.get("standard_pool_id", "")),
			"level_override": int(profile.get("level_override", stage_number)),
			"capacities": Dictionary(profile.get("capacities", {})).duplicate(true),
		}
		if stage_number <= 0:
			_error("Stage profile numbers must be positive.")
			continue
		if stage_profiles_by_number.has(stage_number):
			_error("Duplicate stage profile for stage %d." % stage_number)
			continue
		for capacity_key in CAPACITY_KEYS:
			if not normalized_profile["capacities"].has(capacity_key):
				_error("Stage %d is missing `%s` capacity." % [stage_number, capacity_key])
		stage_profiles_by_number[stage_number] = normalized_profile
	collections["stage_decks"] = [payload.duplicate(true)]

func _validate_entry_schema(collection_key: String, entry: Dictionary) -> void:
	var entry_id := String(entry.get("id", ""))
	if entry_id == "":
		_error("Collection `%s` contains an entry without an id." % collection_key)
	if String(entry.get("name", "")) == "" and collection_key not in ["marker_definitions", "stage_decks"]:
		_error("Collection `%s` entry `%s` is missing a name." % [collection_key, entry_id])
	match collection_key:
		"creature_cards":
			if String(entry.get("order", "")) == "":
				_error("Creature `%s` is missing an order." % entry_id)
			if _string_array(entry.get("class_emblems", [])).is_empty():
				_error("Creature `%s` needs at least one class emblem." % entry_id)
			if not SIZE_RANK.has(String(entry.get("size", ""))):
				_error("Creature `%s` has invalid size `%s`." % [entry_id, String(entry.get("size", ""))])
			var morphology := Dictionary(entry.get("morphology", {}))
			if _string_array(morphology.get("features", [])).is_empty():
				_error("Creature `%s` needs morphology features." % entry_id)
			if Dictionary(morphology.get("slots", {})).is_empty():
				_error("Creature `%s` needs morphology slots." % entry_id)
		"magic_cards":
			if _string_array(entry.get("required_class_emblems", [])).is_empty():
				_error("Magic card `%s` needs at least one required class emblem." % entry_id)
		"artifact_cards":
			if _string_array(entry.get("required_class_emblems", [])).is_empty():
				_error("Artifact `%s` needs at least one required class emblem." % entry_id)
			if not SIZE_RANK.has(String(entry.get("size_requirement", ""))):
				_error("Artifact `%s` has invalid size requirement `%s`." % [entry_id, String(entry.get("size_requirement", ""))])
		"upgrade_cards":
			var upgrade_class := String(entry.get("upgrade_class", ""))
			var attachment_scope := String(entry.get("attachment_scope", ""))
			if upgrade_class == "" or attachment_scope == "":
				_error("Upgrade `%s` requires both upgrade_class and attachment_scope." % entry_id)
			if FORTRESS_UPGRADE_CLASSES.has(upgrade_class) and attachment_scope != "fortress":
				_error("Upgrade `%s` must attach to a fortress." % entry_id)
			if PACT_UPGRADE_CLASSES.has(upgrade_class) and attachment_scope != "kingdom_pact":
				_error("Upgrade `%s` must attach to the kingdom pact." % entry_id)
		"chaos_cards":
			if String(entry.get("chaos_effect", "")) == "":
				_error("Chaos card `%s` is missing a chaos_effect." % entry_id)

func _register_entry(collection_key: String, entry: Dictionary) -> void:
	var entry_id := String(entry.get("id", ""))
	if entry_id == "":
		return
	if definitions_by_id.has(entry_id):
		_error("Duplicate content id `%s` across collections." % entry_id)
		return
	definitions_by_id[entry_id] = entry
	_register_alias(entry_id, entry_id)
	var entry_name := String(entry.get("name", ""))
	if entry_name != "":
		_register_alias(entry_name, entry_id)
	for alias in _string_array(entry.get("aliases", [])):
		_register_alias(alias, entry_id)

func _register_alias(alias_text: String, entry_id: String) -> void:
	var key := _normalize_key(alias_text)
	if key == "":
		return
	if aliases_by_key.has(key) and String(aliases_by_key[key]) != entry_id:
		_warning("Alias `%s` resolves to both `%s` and `%s`; keeping the first." % [alias_text, String(aliases_by_key[key]), entry_id])
		return
	aliases_by_key[key] = entry_id

func _validate_cross_references() -> void:
	for setup_relic_id in setup_relic_ids:
		_expect_family(setup_relic_id, "relic", "setup relic")
	for grimoire_card_id in starting_grimoire_definition_ids:
		_expect_family(grimoire_card_id, "impulse", "starting grimoire")
	for deck_name in common_deck_definition_ids.keys():
		var expected_family: String = String(deck_name)
		if deck_name == "impulse":
			expected_family = "impulse"
		elif deck_name == "relic":
			expected_family = "relic"
		elif deck_name == "sentinel":
			expected_family = "sentinel"
		elif deck_name == "chaos":
			expected_family = "chaos"
		for definition_id in Array(common_deck_definition_ids[deck_name]):
			_expect_family(String(definition_id), expected_family, "%s deck" % String(deck_name))
	for pool_id in standard_pools_by_id.keys():
		for entry in Array(standard_pools_by_id[pool_id]):
			var definition_id := String(entry.get("card_id", ""))
			if not has_definition(definition_id):
				_error("Standard pool `%s` references unknown card `%s`." % [String(pool_id), definition_id])
				continue
			var family := String(get_definition(definition_id).get("family", ""))
			if not ["creature", "magic", "artifact", "upgrade"].has(family):
				_error("Standard pool `%s` includes unsupported family `%s` for `%s`." % [String(pool_id), family, definition_id])
	for stage_number in stage_profiles_by_number.keys():
		var profile := Dictionary(stage_profiles_by_number[stage_number])
		if not standard_pools_by_id.has(String(profile.get("standard_pool_id", ""))):
			_error("Stage %d references unknown standard pool `%s`." % [int(stage_number), String(profile.get("standard_pool_id", ""))])
		if String(profile.get("stage_name", "")) != "stage_%d" % int(stage_number):
			_warning("Stage %d uses non-canonical stage name `%s`." % [int(stage_number), String(profile.get("stage_name", ""))])
	_validate_support_compatibility_coverage()

func _validate_support_compatibility_coverage() -> void:
	for collection_key in ["magic_cards", "artifact_cards"]:
		for support in Array(collections.get(collection_key, [])):
			var compatible_found := false
			for creature in Array(collections.get("creature_cards", [])):
				var result := can_creature_use_support(String(creature.get("id", "")), String(support.get("id", "")))
				if bool(result.get("ok", false)):
					compatible_found = true
					break
			if not compatible_found:
				_warning("%s `%s` has no compatible creature in V1." % [collection_key, String(support.get("id", ""))])

func _expect_family(definition_id: String, expected_family: String, context_label: String) -> void:
	if not has_definition(definition_id):
		_error("%s references unknown id `%s`." % [context_label.capitalize(), definition_id])
		return
	var actual_family := String(get_definition(definition_id).get("family", ""))
	if actual_family != expected_family:
		_error("%s expected `%s` to be family `%s`, found `%s`." % [context_label.capitalize(), definition_id, expected_family, actual_family])

func _normalize_entry(entry: Dictionary, _collection_key: String) -> Dictionary:
	var normalized := entry.duplicate(true)
	if normalized.has("id"):
		normalized["id"] = _normalize_key(String(normalized["id"]))
	if normalized.has("family"):
		normalized["family"] = _normalize_key(String(normalized["family"]))
	if normalized.has("order"):
		normalized["order"] = _normalize_key(String(normalized["order"]))
	if normalized.has("required_order"):
		normalized["required_order"] = _normalize_key(String(normalized["required_order"]))
	if normalized.has("upgrade_class"):
		normalized["upgrade_class"] = _normalize_key(String(normalized["upgrade_class"]))
	if normalized.has("attachment_scope"):
		normalized["attachment_scope"] = _normalize_key(String(normalized["attachment_scope"]))
	if normalized.has("size"):
		normalized["size"] = _normalize_key(String(normalized["size"]))
	if normalized.has("size_requirement"):
		normalized["size_requirement"] = _normalize_key(String(normalized["size_requirement"]))
	if normalized.has("class_emblems"):
		normalized["class_emblems"] = _normalize_string_array(Array(normalized["class_emblems"]))
	if normalized.has("required_class_emblems"):
		normalized["required_class_emblems"] = _normalize_string_array(Array(normalized["required_class_emblems"]))
	if normalized.has("aliases"):
		normalized["aliases"] = _string_array(normalized["aliases"])
	if normalized.has("resource_options"):
		normalized["resource_options"] = _string_array(normalized["resource_options"])
	if normalized.has("virtues"):
		normalized["virtues"] = _normalize_string_array(Array(normalized["virtues"]))
	if normalized.has("primary_classes"):
		normalized["primary_classes"] = _normalize_string_array(Array(normalized["primary_classes"]))
	if normalized.has("morphology"):
		var morphology := Dictionary(normalized["morphology"]).duplicate(true)
		morphology["features"] = _normalize_string_array(Array(morphology.get("features", [])))
		var normalized_slots := {}
		for slot_name in Dictionary(morphology.get("slots", {})).keys():
			normalized_slots[_normalize_key(String(slot_name))] = int(morphology["slots"][slot_name])
		morphology["slots"] = normalized_slots
		normalized["morphology"] = morphology
	if normalized.has("required_morphology_slots"):
		var normalized_required_slots := {}
		for slot_name in Dictionary(normalized["required_morphology_slots"]).keys():
			normalized_required_slots[_normalize_key(String(slot_name))] = int(normalized["required_morphology_slots"][slot_name])
		normalized["required_morphology_slots"] = normalized_required_slots
	return normalized

func _normalize_string_array(values: Array) -> Array[String]:
	var normalized: Array[String] = []
	for value in values:
		var item := _normalize_key(String(value))
		if item != "":
			normalized.append(item)
	return normalized

func _string_array(values) -> Array[String]:
	var result: Array[String] = []
	for value in Array(values):
		result.append(String(value))
	return result

func _normalize_key(raw_value: String) -> String:
	return raw_value.strip_edges().to_lower().replace("-", "_").replace(" ", "_").replace("'", "").replace("\"", "")

func _load_json_file(path: String, label: String):
	if path == "":
		_error("Missing path for `%s`." % label)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_error("Unable to open %s at %s." % [label, path])
		return null
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed == null:
		_error("Unable to parse JSON for %s at %s." % [label, path])
	return parsed

func _error(message: String) -> void:
	validation_errors.append(message)
	Log.error(message, "content_validation")

func _warning(message: String) -> void:
	if validation_warnings.has(message):
		return
	validation_warnings.append(message)
	Log.warn(message, "content_validation")
