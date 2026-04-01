extends SceneTree

const Log := preload("res://scripts/core/debug/logger.gd")

func _initialize() -> void:
	var loader := GameConfigLoader.new()
	var config := loader.load_from_file("res://data/game/game_config.json")
	var catalog := CardCatalog.new().load_from_file(config.content_manifest_path)
	var failures: Array[String] = []
	for error_text in catalog.validation_errors:
		failures.append(error_text)
	if catalog.build_standard_stage_blueprint(1).size() != 100:
		failures.append("Stage 1 standard blueprint must contain 100 cards.")
	for stage_number in range(1, 6):
		var blueprint := catalog.build_standard_stage_blueprint(stage_number)
		if blueprint.size() != 100:
			failures.append("Stage %d blueprint size mismatch." % stage_number)
			continue
		for entry in blueprint:
			if int(entry.get("stage_level", 0)) != stage_number:
				failures.append("Stage %d contains a card with incorrect stage_level metadata." % stage_number)
				break
	if failures.is_empty():
		Log.log("content_validation_runner: V1 content validated successfully", "debug_runner")
		quit(0)
		return
	for failure in failures:
		Log.error(failure, "debug_runner")
	quit(1)
