extends Node

## GameManager — Central Game State Singleton
## Manages: save/load, day cycle, current scene, global flags
# class_name removed to avoid conflict with autoload singleton name

# ===== GAME STATE =====
var current_save_slot: int = 1
var game_version: String = "0.1.0-alpha"

# Time & Progression
var current_day: int = 1
var current_phase: String = "dawn"  # dawn, day, dusk, night
var hour_of_day: float = 6.0  # 0-24
var day_length_minutes: float = 30.0  # real minutes per game day

# World State
var towers_state: Dictionary = {}  # tower_id -> {modules: {power: bool, antenna: bool, sensor: bool}, last_repaired_day: int}
var discovered_locations: Array[String] = ["base"]
var unlocked_terminal_commands: Array[String] = ["help", "stats", "scan", "time", "status"]
var faction_reputation: Dictionary = {"corporation": 0, "beastfolk": 0, "unax": 0}

# Player Reference (set by PlayerController on ready)
var player_node: Node3D = null
var player_stats: PlayerStats = null

# Flags
var is_first_run: bool = true
var tutorial_completed: bool = false
var nightmare_occurred_today: bool = false

# Game Flags (for dialogue consequences, quest progression, etc.)
var game_flags: Dictionary = {}

# ===== SIGNALS =====
signal game_initialized()
signal day_advanced(new_day: int)
signal phase_changed(new_phase: String)
signal tower_state_changed(tower_id: String)
signal location_discovered(location_id: String)
signal command_unlocked(command: String)
signal reputation_changed(faction: String, value: int)

# ===== AUTLOAD INIT =====
func _ready() -> void:
	_setup_input_map()
	_load_default_tower_configs()
	game_initialized.emit()

func _setup_input_map() -> void:
	# Define default input actions (Project Settings -> Input Map equivalent)
	var actions = {
		"move_forward": [KEY_W],
		"move_back": [KEY_S],
		"move_left": [KEY_A],
		"move_right": [KEY_D],
		"sprint": [KEY_SHIFT],
		"crouch": [KEY_CTRL],
		"jump": [KEY_SPACE],
		"interact": [KEY_E],
		"terminal": [KEY_T],
		"flashlight": [KEY_F],
		"inventory": [KEY_TAB],
		"pause": [KEY_ESCAPE],
		"quick_save": [KEY_F5],
		"quick_load": [KEY_F9],
	}

	for action_name in actions:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		# Clear existing and add defaults
		InputMap.action_erase_events(action_name)
		for key in actions[action_name]:
			var event = InputEventKey.new()
			event.keycode = key
			InputMap.action_add_event(action_name, event)

func _load_default_tower_configs() -> void:
	towers_state = {
		"tower_alpha": {
			"modules": {"power": true, "antenna": true, "sensor": true},
			"last_repaired_day": 0,
			"position": Vector3(200, 0, 0)
		},
		"tower_bravo": {
			"modules": {"power": false, "antenna": true, "sensor": false},
			"last_repaired_day": 0,
			"position": Vector3(-150, 0, 300)
		},
		"tower_charlie": {
			"modules": {"power": true, "antenna": false, "sensor": true},
			"last_repaired_day": 0,
			"position": Vector3(0, 0, -250)
		}
	}

# ===== TIME SYSTEM =====
func advance_time(hours: float) -> void:
	hour_of_day += hours
	while hour_of_day >= 24.0:
		hour_of_day -= 24.0
		advance_day()
	_update_phase()

func advance_day() -> void:
	current_day += 1
	hour_of_day = 6.0  # Dawn
	nightmare_occurred_today = false
	day_advanced.emit(current_day)
	EventBus.emit_signal("day_changed", current_day, "dawn")

	# Daily tower degradation (simulate wear)
	for tower_id in towers_state:
		if towers_state[tower_id].modules.power and randf() < 0.1:
			towers_state[tower_id].modules.power = false
			tower_state_changed.emit(tower_id)
			EventBus.show_notification("Tower %s: Power fluctuation detected" % tower_id, 5.0, "warning")

func _update_phase() -> void:
	var new_phase = current_phase
	if hour_of_day >= 5.0 and hour_of_day < 8.0:
		new_phase = "dawn"
	elif hour_of_day >= 8.0 and hour_of_day < 18.0:
		new_phase = "day"
	elif hour_of_day >= 18.0 and hour_of_day < 22.0:
		new_phase = "dusk"
	else:
		new_phase = "night"

	if new_phase != current_phase:
		current_phase = new_phase
		phase_changed.emit(current_phase)
		EventBus.emit_signal("day_changed", current_day, current_phase)

func get_time_string() -> String:
	var h = int(hour_of_day)
	var m = int((hour_of_day - h) * 60)
	return "%02d:%02d" % [h, m]

# ===== TOWER MANAGEMENT =====
func get_tower_state(tower_id: String) -> Dictionary:
	return towers_state.get(tower_id, {})

func repair_tower_module(tower_id: String, module: String) -> bool:
	if not towers_state.has(tower_id):
		return false
	if not towers_state[tower_id].modules.has(module):
		return false

	towers_state[tower_id].modules[module] = true
	towers_state[tower_id].last_repaired_day = current_day
	tower_state_changed.emit(tower_id)
	return true

func damage_tower_module(tower_id: String, module: String, damage_type: String) -> void:
	if towers_state.has(tower_id) and towers_state[tower_id].modules.has(module):
		towers_state[tower_id].modules[module] = false
		tower_state_changed.emit(tower_id)
		EventBus.emit_signal("tower_damaged", tower_id, module, damage_type)

func is_tower_operational(tower_id: String) -> bool:
	if not towers_state.has(tower_id):
		return false
	var modules = towers_state[tower_id].modules
	return modules.power and modules.antenna and modules.sensor

# ===== PROGRESSION =====
func discover_location(location_id: String) -> void:
	if location_id not in discovered_locations:
		discovered_locations.append(location_id)
		location_discovered.emit(location_id)
		EventBus.show_notification("New location discovered: %s" % location_id, 4.0, "info")

func unlock_terminal_command(command: String) -> void:
	if command not in unlocked_terminal_commands:
		unlocked_terminal_commands.append(command)
		command_unlocked.emit(command)

func change_reputation(faction: String, amount: int) -> void:
	if faction_reputation.has(faction):
		faction_reputation[faction] = clamp(faction_reputation[faction] + amount, -100, 100)
		reputation_changed.emit(faction, faction_reputation[faction])

# ===== FLAGS SYSTEM =====
func set_flag(flag_name: String, value: Variant) -> void:
	game_flags[flag_name] = value
	EventBus.emit_signal("game_flag_changed", flag_name, value)

func get_flag(flag_name: String, default: Variant = false) -> Variant:
	return game_flags.get(flag_name, default)

func has_flag(flag_name: String) -> bool:
	return game_flags.has(flag_name)

# ===== SAVE/LOAD =====
func get_save_data() -> Dictionary:
	return {
		"version": game_version,
		"save_slot": current_save_slot,
		"day": current_day,
		"hour": hour_of_day,
		"phase": current_phase,
		"towers": towers_state,
		"locations": discovered_locations,
		"commands": unlocked_terminal_commands,
		"reputation": faction_reputation,
		"flags": {
			"tutorial_completed": tutorial_completed,
			"is_first_run": is_first_run,
			"game_flags": game_flags
		},
		"player": player_stats.get_save_data() if player_stats else {}
	}

func apply_save_data(data: Dictionary) -> void:
	current_day = data.get("day", 1)
	hour_of_day = data.get("hour", 6.0)
	current_phase = data.get("phase", "dawn")
	towers_state = data.get("towers", {})
	discovered_locations = data.get("locations", ["base"])
	unlocked_terminal_commands = data.get("commands", ["help", "stats", "scan", "time", "status"])
	faction_reputation = data.get("reputation", {"corporation": 0, "beastfolk": 0, "unax": 0})

	var flags = data.get("flags", {})
	tutorial_completed = flags.get("tutorial_completed", false)
	is_first_run = flags.get("is_first_run", true)
	game_flags = flags.get("game_flags", {})

	_update_phase()

	# Player stats restored by PlayerController after scene load
	if player_stats and data.has("player"):
		player_stats.apply_save_data(data["player"])

# ===== SCENE MANAGEMENT =====
func request_scene_change(target_scene: String, spawn_point: String = "default") -> void:
	# TODO: Implement with SceneLoader (async loading screen)
	pass