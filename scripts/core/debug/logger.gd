extends RefCounted
class_name Log

const AUTOLOAD_PATH := "/root/ProjectLogger"

static func log(message: String, context: String = "runtime", metadata = null) -> void:
	var runtime_logger = _get_runtime_logger()
	if runtime_logger != null:
		runtime_logger.log(message, context, metadata)
		return
	print(_format_fallback("INFO", context, message, metadata))

static func warn(message: String, context: String = "runtime", metadata = null) -> void:
	var runtime_logger = _get_runtime_logger()
	if runtime_logger != null:
		runtime_logger.warn(message, context, metadata)
		return
	print(_format_fallback("WARN", context, message, metadata))

static func error(message: String, context: String = "runtime", metadata = null) -> void:
	var runtime_logger = _get_runtime_logger()
	if runtime_logger != null:
		runtime_logger.error(message, context, metadata)
		return
	printerr(_format_fallback("ERROR", context, message, metadata))

static func diagnostic(message: String, context: String = "runtime", metadata = null) -> void:
	var runtime_logger = _get_runtime_logger()
	if runtime_logger != null:
		runtime_logger.diagnostic(message, context, metadata)
		return
	print(_format_fallback("DIAGNOSTIC", context, message, metadata))

static func get_log_file_path() -> String:
	var runtime_logger = _get_runtime_logger()
	if runtime_logger != null:
		return runtime_logger.get_log_file_path()
	return ProjectSettings.globalize_path("res://logs/current.log")

static func _get_runtime_logger():
	var main_loop := Engine.get_main_loop()
	if main_loop is SceneTree:
		return main_loop.root.get_node_or_null(NodePath(AUTOLOAD_PATH))
	return null

static func _format_fallback(level: String, context: String, message: String, metadata) -> String:
	var line := "[%s] [%s] [%s] %s" % [
		Time.get_datetime_string_from_system(true, true),
		level,
		context,
		message,
	]
	if metadata != null:
		line += " | " + var_to_str(metadata)
	return line
