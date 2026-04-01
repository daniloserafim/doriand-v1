extends Node

const LOG_DIRECTORY := "res://logs"
const LOG_FILE_NAME := "current.log"

var _log_directory_path := ""
var _log_file_path := ""
var _initialized := false

func _init() -> void:
	_initialize()

func _enter_tree() -> void:
	if not _initialized:
		_initialize()
	self.log("Logger attached to the scene tree.", "startup")

func get_log_file_path() -> String:
	if _log_file_path == "":
		return ProjectSettings.globalize_path("%s/%s" % [LOG_DIRECTORY, LOG_FILE_NAME])
	return _log_file_path

func log(message: String, context: String = "runtime", metadata = null) -> void:
	_write("INFO", context, message, metadata)

func warn(message: String, context: String = "runtime", metadata = null) -> void:
	_write("WARN", context, message, metadata)
	push_warning(message)

func error(message: String, context: String = "runtime", metadata = null) -> void:
	_write("ERROR", context, message, metadata)
	push_error(message)

func diagnostic(message: String, context: String = "runtime", metadata = null) -> void:
	_write("DIAGNOSTIC", context, message, metadata)

func _initialize() -> void:
	if _initialized:
		return
	_initialized = true
	_log_directory_path = ProjectSettings.globalize_path(LOG_DIRECTORY)
	DirAccess.make_dir_absolute(_log_directory_path)
	_clear_log_directory(_log_directory_path)
	_log_file_path = _log_directory_path.path_join(LOG_FILE_NAME)
	var file := FileAccess.open(_log_file_path, FileAccess.WRITE)
	if file == null:
		push_error("Logger failed to open %s." % _log_file_path)
		return
	file.store_line("# Doriand V1 runtime log")
	file.store_line("# Generated at %s UTC" % Time.get_datetime_string_from_system(true, true))
	file.store_line("# Engine debugger/editor messages are not fully capturable from project code.")
	file.store_line("# Use CLI stdout/stderr capture to preserve those messages alongside this file.")
	file.store_line("")
	file.close()
	self.log("Logger initialized.", "startup", {
		"log_file": _log_file_path,
		"cmdline": OS.get_cmdline_args(),
		"engine": Engine.get_version_info(),
		"headless": DisplayServer.get_name() == "headless",
	})

func _clear_log_directory(path: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		push_error("Logger failed to open log directory %s." % path)
		return
	directory.list_dir_begin()
	var entry_name := directory.get_next()
	while entry_name != "":
		if entry_name == "." or entry_name == "..":
			entry_name = directory.get_next()
			continue
		var entry_path := path.path_join(entry_name)
		if directory.current_is_dir():
			_clear_log_directory(entry_path)
			DirAccess.remove_absolute(entry_path)
		else:
			DirAccess.remove_absolute(entry_path)
		entry_name = directory.get_next()
	directory.list_dir_end()

func _write(level: String, context: String, message: String, metadata) -> void:
	if not _initialized:
		_initialize()
	var file := FileAccess.open(get_log_file_path(), FileAccess.READ_WRITE)
	if file == null:
		push_error("Logger failed to append to %s." % get_log_file_path())
		return
	file.seek_end()
	file.store_line(_format_line(level, context, message, metadata))
	file.close()

func _format_line(level: String, context: String, message: String, metadata) -> String:
	var line := "[%s] [%s] [%s] %s" % [
		Time.get_datetime_string_from_system(true, true),
		level,
		context,
		message,
	]
	if metadata != null:
		line += " | " + var_to_str(metadata)
	return line
