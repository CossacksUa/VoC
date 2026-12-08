class_name TrState
extends Node

## Player stats + in-game clock for the sandbox (stand-alone).
## Idea borrowed from _Scripts/Player/PlayerStats.gd + GameManager.advance_time(),
## but re-implemented here so the test room never depends on the game's autoloads.
##
## Lives in test_room.tscn as "TrState". Every changed value is pushed to TrBus,
## which is what the HUD listens to.

signal stat_changed(stat: StringName, value: float, max_value: float)
signal time_changed(day: int, hour: float)
signal day_changed(day: int)

const STATS = [&"health", &"hunger", &"thirst", &"energy", &"stamina", &"battery"]

const STAT_TEXT = {
	&"health": "Здоров'я",
	&"hunger": "Голод",
	&"thirst": "Спрага",
	&"energy": "Енергія",
	&"stamina": "Витривалість",
	&"battery": "Батарея",
}

const STAT_COLOR = {
	&"health": Color(0.85, 0.26, 0.26),
	&"hunger": Color(0.90, 0.62, 0.20),
	&"thirst": Color(0.26, 0.56, 0.90),
	&"energy": Color(0.62, 0.42, 0.88),
	&"stamina": Color(0.30, 0.80, 0.36),
	&"battery": Color(0.86, 0.80, 0.20),
}

@export_group("Clock")
## Real seconds per in-game hour: 30 s -> a full day takes 12 real minutes.
@export var seconds_per_game_hour: float = 30.0
@export var start_day: int = 1
@export var start_hour: float = 6.0
## Debug time multiplier (0 = frozen).
@export var time_scale: float = 1.0

@export_group("Limits")
@export var max_health: float = 100.0
@export var max_hunger: float = 100.0
@export var max_thirst: float = 100.0
@export var max_energy: float = 100.0
@export var max_stamina: float = 100.0
@export var max_battery: float = 100.0

@export_group("Drain per game hour")
@export var hunger_per_hour: float = 3.0
@export var thirst_per_hour: float = 4.0
@export var energy_per_hour: float = 2.0

@export_group("Sleep")
## Sleeping is only allowed below this energy level.
@export var sleep_max_energy: float = 80.0
@export var sleep_energy_per_hour: float = 20.0

var day: int = 1
var hour: float = 6.0
## True while a bed drives the clock itself: automatic time/drain stops.
var sleeping: bool = false
## Set by the bed, read by the task list (no quest system in the sandbox).
var slept_once: bool = false

var _value: Dictionary = {}
var _max: Dictionary = {}
var _signalled: Dictionary = {}
var _bus: TrBus = null

func _enter_tree() -> void:
	add_to_group("tr_state")

func _ready() -> void:
	_bus = get_tree().get_first_node_in_group("tr_bus")
	_max = {
		&"health": max_health,
		&"hunger": max_hunger,
		&"thirst": max_thirst,
		&"energy": max_energy,
		&"stamina": max_stamina,
		&"battery": max_battery,
	}
	reset_all()

func _process(delta: float) -> void:
	if sleeping or time_scale <= 0.0 or seconds_per_game_hour <= 0.0:
		return
	advance_hours(delta / seconds_per_game_hour * time_scale)

## Moves the clock forward (wrapping into new days) and applies the drain rates.
func advance_hours(hours: float) -> void:
	if hours <= 0.0:
		return
	hour += hours
	while hour >= 24.0:
		hour -= 24.0
		day += 1
		day_changed.emit(day)
		if _bus != null:
			_bus.day_changed.emit(day)
	_store(&"hunger", get_stat(&"hunger") - hunger_per_hour * hours)
	_store(&"thirst", get_stat(&"thirst") - thirst_per_hour * hours)
	_store(&"energy", get_stat(&"energy") - energy_per_hour * hours)
	_flush()
	_emit_time()

## One step of a night's sleep: time passes (so hunger/thirst keep draining),
## then the energy that sleep itself restores is added on top.
func apply_sleep_step(hours: float) -> void:
	advance_hours(hours)
	set_stat(&"energy", get_stat(&"energy") + sleep_energy_per_hour * hours)

func set_stat(stat: StringName, value: float) -> void:
	if not _value.has(stat):
		return
	_store(stat, value)
	_signalled[stat] = _value[stat]
	_emit_stat(stat)

func add_stat(stat: StringName, delta: float) -> void:
	set_stat(stat, get_stat(stat) + delta)

func get_stat(stat: StringName) -> float:
	return _value.get(stat, 0.0)

func get_max_stat(stat: StringName) -> float:
	return _max.get(stat, 100.0)

func get_ratio(stat: StringName) -> float:
	var max_value: float = get_max_stat(stat)
	return get_stat(stat) / max_value if max_value > 0.0 else 0.0

func get_time_text() -> String:
	var h: int = int(hour)
	var m: int = int((hour - float(h)) * 60.0)
	return "%02d:%02d" % [h, m]

func can_sleep() -> bool:
	return get_stat(&"energy") <= sleep_max_energy

func reset_all() -> void:
	day = start_day
	hour = start_hour
	time_scale = 1.0
	sleeping = false
	slept_once = false
	for stat: StringName in STATS:
		_value[stat] = _max[stat]
		_signalled[stat] = _max[stat]
		_emit_stat(stat)
	_emit_time()

func _store(stat: StringName, value: float) -> void:
	_value[stat] = clampf(value, 0.0, _max[stat])

## Rate-limited signalling: continuous drain must not fire 60 events per second.
func _flush() -> void:
	for stat: StringName in STATS:
		var value: float = _value[stat]
		var last: float = _signalled[stat]
		if absf(value - last) >= 0.05 or (value <= 0.0 and last > 0.0) or (value >= _max[stat] and last < _max[stat]):
			_signalled[stat] = value
			_emit_stat(stat)

func _emit_stat(stat: StringName) -> void:
	var value: float = _value[stat]
	var max_value: float = _max[stat]
	stat_changed.emit(stat, value, max_value)
	if _bus != null:
		_bus.stat_changed.emit(stat, value, max_value)

func _emit_time() -> void:
	time_changed.emit(day, hour)
	if _bus != null:
		_bus.time_changed.emit(day, hour)
