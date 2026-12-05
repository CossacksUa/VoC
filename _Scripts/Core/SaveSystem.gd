extends Node

## Save/Load System using JSON
## Handles versioning, multiple slots, auto-save

const SAVE_DIR = "user://saves/"
const SAVE_EXT = ".json"
const MAX_SLOTS = 10
const CURRENT_SAVE_VERSION = 1

signal save_completed(slot: int, success: bool, error: String)
signal load_completed(slot: int, success: bool, error: String)
signal auto_save_triggered()

@onready var _game_manager = get_node("/root/GameManager")

func _ready() -> void:
	# Ensure save directory exists
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func get_save_path(slot: int) -> String:
	return "%s/save_slot_%d%s" % [SAVE_DIR, slot, SAVE_EXT]

func get_all_saves() -> Array[Dictionary]:
	var saves: Array[Dictionary] = []
	var dir = DirAccess.open(SAVE_DIR)
	if not dir:
		return saves

	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if file_name.ends_with(SAVE_EXT):
			var path = "%s/%s" % [SAVE_DIR, file_name]
			var metadata = _read_save_metadata(path)
			if metadata:
				saves.append(metadata)
		file_name = dir.get_next()
	dir.list_dir_end()

	# Sort by timestamp descending
	saves.sort_custom(Callable(self, "_compare_save_timestamps"))
	return saves

func _compare_save_timestamps(a: Dictionary, b: Dictionary) -> int:
	var ta = a.get("timestamp", 0)
	var tb = b.get("timestamp", 0)
	return -1 if ta > tb else 1

func _read_save_metadata(path: String) -> Dictionary:
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	var content = file.get_as_text()
	file.close()

	var json = JSON.new()
	var parse_result = json.parse_string(content)
	if parse_result != OK:
		return {}

	var data = json.data
	if not data or not data.has("meta"):
		return {}

	return data["meta"]

func save_game(slot: int = 1, is_auto: bool = false) -> void:
	if not _game_manager:
		_save_completed(slot, false, "GameManager not available")
		return

	var save_data = _game_manager.get_save_data()
	save_data["meta"] = {
		"version": CURRENT_SAVE_VERSION,
		"slot": slot,
		"timestamp": Time.get_unix_time_from_system(),
		"day": _game_manager.current_day,
		"time": _game_manager.get_time_string(),
		"phase": _game_manager.current_phase,
		"location": _game_manager.player_node.global_position if _game_manager.player_node else Vector3.ZERO,
		"is_auto": is_auto
	}

	var json_str = JSON.stringify(save_data, "\t")
	var path = get_save_path(slot)

	var file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		_save_completed(slot, false, "Failed to open file for writing")
		return

	file.store_string(json_str)
	file.close()

	if is_auto:
		auto_save_triggered.emit()

	_save_completed(slot, true, "")

func load_game(slot: int) -> void:
	var path = get_save_path(slot)

	if not FileAccess.file_exists(path):
		_load_completed(slot, false, "Save file not found")
		return

	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		_load_completed(slot, false, "Failed to open save file")
		return

	var content = file.get_as_text()
	file.close()

	var json = JSON.new()
	var parse_result = json.parse_string(content)
	if parse_result != OK:
		_load_completed(slot, false, "Failed to parse JSON: %s" % json.get_error_message())
		return

	var data = json.data
	if not data:
		_load_completed(slot, false, "Empty save data")
		return

	# Version check
	var save_version = data.get("meta/version", 0)
	if save_version > CURRENT_SAVE_VERSION:
		_load_completed(slot, false, "Save version newer than game version")
		return

	# Migrate if needed
	if save_version < CURRENT_SAVE_VERSION:
		data = _migrate_save(data, save_version)

	# Apply save data
	if _game_manager:
		_game_manager.apply_save_data(data)

	_load_completed(slot, true, "")

func delete_save(slot: int) -> bool:
	var path = get_save_path(slot)
	if FileAccess.file_exists(path):
		return DirAccess.remove_absolute(path)
	return false

func quick_save() -> void:
	save_game(_game_manager.current_save_slot, true)

func quick_load() -> void:
	load_game(_game_manager.current_save_slot)

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(get_save_path(slot))

func _migrate_save(data: Dictionary, from_version: int) -> Dictionary:
	# Future-proofing for save migrations
	# Example:
	# if from_version < 2:
	#     data["new_field"] = default_value
	return data

func _save_completed(slot: int, success: bool, error: String) -> void:
	save_completed.emit(slot, success, error)
	if not success:
		push_error("Save failed (slot %d): %s" % [slot, error])
	else:
		print("Game saved to slot %d" % slot)

func _load_completed(slot: int, success: bool, error: String) -> void:
	load_completed.emit(slot, success, error)
	if not success:
		push_error("Load failed (slot %d): %s" % [slot, error])
	else:
		print("Game loaded from slot %d" % slot)