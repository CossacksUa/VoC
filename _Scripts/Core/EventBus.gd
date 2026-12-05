extends Node

## EventBus — Global Signal Bus for Decoupled Communication
## Usage: EventBus.emit_signal("event_name", params) / EventBus.connect("event_name", callable)

# Game State Signals
signal game_paused(paused: bool)
signal game_saved(slot: int)
signal game_loaded(slot: int)
signal day_changed(day: int, phase: String)  # "dawn", "day", "dusk", "night"

# Player Signals
signal player_stats_changed(stat_name: String, old_value: float, new_value: float)
signal player_health_changed(current: float, max: float)
signal player_stress_changed(current: float, max: float)
signal player_inventory_changed()
signal inventory_opened()
signal inventory_closed()

# World Signals
signal tower_repaired(tower_id: String, module_type: String)
signal tower_damaged(tower_id: String, module_type: String, damage_type: String)
signal anomaly_triggered(anomaly_id: String, intensity: float)
signal random_event_spawned(event_id: String, outcome: String, position: Vector3)

# UI Signals
signal terminal_command_entered(command: String, args: Array[String])
signal terminal_output_added(text: String, is_error: bool)
signal hud_show_notification(message: String, duration: float, type: String)  # "info", "warning", "danger"
signal nightmare_started(nightmare_type: String)
signal nightmare_ended(success: bool, reward_data: Dictionary)

# Audio Signals
signal play_sfx(sound_id: String, position: Vector3, volume_db: float)
signal play_ambient(ambient_id: String, fade_time: float)
signal stop_ambient(ambient_id: String, fade_time: float)

# Interaction Signals
signal interaction_available(interactable: Node3D, prompt: String)
signal interaction_unavailable(interactable: Node3D)
signal interaction_performed(interactable: Node3D, action: String)

# Drone Signals
signal drone_order_placed(item_id: String, delivery_time: float)
signal drone_delivered(item_id: String, position: Vector3)

func _ready() -> void:
	# Autoload singleton — no setup needed
	pass

## Helper methods for common patterns (instance methods since autoload is singleton)
func emit_player_stat_change(stat: String, old_val: float, new_val: float) -> void:
	emit_signal("player_stats_changed", stat, old_val, new_val)

func show_notification(msg: String, dur: float = 3.0, typ: String = "info") -> void:
	emit_signal("hud_show_notification", msg, dur, typ)

func play_sound(sound_id: String, pos: Vector3 = Vector3.ZERO, vol: float = 0.0) -> void:
	emit_signal("play_sfx", sound_id, pos, vol)

## Instance access for other scripts (autoload is singleton)
func get_singleton() -> EventBus:
	return self
