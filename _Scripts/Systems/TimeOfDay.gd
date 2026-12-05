extends Resource
class_name TimeOfDay

## Time of Day System - Manages lighting, sky, fog based on game time
## Used as Environment resource in WorldEnvironment

@export_group("Time Settings")
@export var day_length_minutes: float = 30.0  # Real minutes per full day
@export var current_hour: float = 6.0  # 0-24
@export var time_speed: float = 1.0  # Multiplier

@export_group("Sun Settings")
@export var sun_angular_distance: float = 0.53
@export var sun_color_dawn: Color = Color(1.0, 0.5, 0.2, 1)
@export var sun_color_day: Color = Color(1.0, 0.95, 0.85, 1)
@export var sun_color_dusk: Color = Color(1.0, 0.4, 0.1, 1)
@export var sun_color_night: Color = Color(0.2, 0.2, 0.3, 1)
@export var sun_energy_dawn: float = 1.5
@export var sun_energy_day: float = 3.0
@export var sun_energy_dusk: float = 1.0
@export var sun_energy_night: float = 0.05

@export_group("Ambient/Sky Settings")
@export var sky_dawn: Color = Color(0.6, 0.4, 0.3, 1)
@export var sky_day: Color = Color(0.4, 0.6, 0.9, 1)
@export var sky_dusk: Color = Color(0.3, 0.2, 0.4, 1)
@export var sky_night: Color = Color(0.02, 0.02, 0.05, 1)
@export var fog_dawn: Color = Color(0.5, 0.3, 0.2, 1)
@export var fog_day: Color = Color(0.6, 0.7, 0.8, 1)
@export var fog_dusk: Color = Color(0.3, 0.2, 0.3, 1)
@export var fog_night: Color = Color(0.05, 0.05, 0.1, 1)
@export var fog_density_dawn: float = 0.02
@export var fog_density_day: float = 0.005
@export var fog_density_dusk: float = 0.015
@export var fog_density_night: float = 0.03

@export_group("Shadows")
@export var shadow_distance_day: float = 200.0
@export var shadow_distance_night: float = 50.0

@export_group("Internal")
@export var _environment: Environment
@export var _sun_light: DirectionalLight3D
@export var _moon_light: DirectionalLight3D

var _current_phase: String = "dawn"
var _listeners: Array[Callable] = []

func _init() -> void:
	_environment = Environment.new()
	_setup_default_environment()

func _setup_default_environment() -> void:
	# Sky
	_environment.sky.mode = Environment.SKY_MODE_PROCEDURAL
	_environment.sky.procedural_sky_energy_multiplier = 1.0

	# Fog
	_environment.fog.enabled = true
	_environment.fog.height_enabled = true
	_environment.fog.height_min = -10.0
	_environment.fog.height_max = 50.0
	_environment.fog.height_curve = Curve.new()

	# Tonemap
	_environment.adjustment.enabled = true
	_environment.adjustment.contrast = 1.1
	_environment.adjustment.saturation = 0.9

	# Bloom
	_environment.bloom.enabled = true
	_environment.bloom.intensity = 0.1
	_environment.bloom.threshold = 1.0

	# Volumetric Fog
	_environment.volumetric_fog.enabled = true
	_environment.volumetric_fog.emission = 0.1
	_environment.volumetric_fog.density = 0.5

func bind_to_scene(environment_node: WorldEnvironment, sun_light: DirectionalLight3D, moon_light: DirectionalLight3D = null) -> void:
	_environment = environment_node.environment
	_sun_light = sun_light
	_moon_light = moon_light

	# Ensure environment has required settings
	if not _environment.fog.enabled:
		_setup_default_environment()

	_update_all()

func update_time(delta_hours: float) -> void:
	current_hour = fmod(current_hour + delta_hours, 24.0)
	_update_all()

func set_time(hour: float) -> void:
	current_hour = clamp(hour, 0.0, 24.0)
	_update_all()

func get_phase() -> String:
	if current_hour >= 5.0 and current_hour < 8.0:
		return "dawn"
	elif current_hour >= 8.0 and current_hour < 18.0:
		return "day"
	elif current_hour >= 18.0 and current_hour < 22.0:
		return "dusk"
	return "night"

func get_phase_progress() -> float:
	# Returns 0-1 progress within current phase
	match get_phase():
		"dawn": return (current_hour - 5.0) / 3.0
		"day": return (current_hour - 8.0) / 10.0
		"dusk": return (current_hour - 18.0) / 4.0
		"night":
			var h = current_hour if current_hour >= 22.0 else current_hour + 24.0
			return (h - 22.0) / 7.0
	return 0.0

func _update_all() -> void:
	var new_phase = get_phase()
	if new_phase != _current_phase:
		_current_phase = new_phase
		_on_phase_changed(new_phase)

	var t = get_phase_progress()

	_update_sun(t)
	_update_sky(t)
	_update_fog(t)
	_update_shadows(t)
	_update_volumetric(t)

	# Notify listeners
	for listener in _listeners:
		if listener.is_valid():
			listener.call(_current_phase, current_hour)

func _update_sun(t: float) -> void:
	if not _sun_light:
		return

	# Sun rotation (yaw based on time)
	var yaw = lerp(-PI/2, 3*PI/2, current_hour / 24.0)  # -90 to 270 degrees
	_sun_light.global_rotation = Vector3(-PI/4, yaw, 0)  # 45 deg elevation, rotating

	# Sun color/energy based on phase
	match _current_phase:
		"dawn":
			_sun_light.light_color = sun_color_dawn.lerp(sun_color_day, t)
			_sun_light.light_energy = lerp(sun_energy_dawn, sun_energy_day, t)
		"day":
			_sun_light.light_color = sun_color_day
			_sun_light.light_energy = sun_energy_day
		"dusk":
			_sun_light.light_color = sun_color_day.lerp(sun_color_dusk, t)
			_sun_light.light_energy = lerp(sun_energy_day, sun_energy_dusk, t)
		"night":
			_sun_light.light_color = sun_color_night
			_sun_light.light_energy = sun_energy_night
			_sun_light.light_shadow_enabled = false
			return

	_sun_light.light_shadow_enabled = true
	_sun_light.light_angular_distance = sun_angular_distance

func _update_sky(t: float) -> void:
	if not _environment:
		return

	var sky = _environment.sky
	if sky.mode == Environment.SKY_MODE_PROCEDURAL:
		match _current_phase:
			"dawn":
				sky.procedural_sky_sun_color = sky_dawn.lerp(sky_day, t)
				sky.procedural_sky_ground_color = Color(0.1, 0.1, 0.15, 1)
			"day":
				sky.procedural_sky_sun_color = sky_day
				sky.procedural_sky_ground_color = Color(0.15, 0.15, 0.2, 1)
			"dusk":
				sky.procedural_sky_sun_color = sky_day.lerp(sky_dusk, t)
				sky.procedural_sky_ground_color = Color(0.1, 0.1, 0.15, 1)
			"night":
				sky.procedural_sky_sun_color = sky_night
				sky.procedural_sky_ground_color = Color(0.02, 0.02, 0.03, 1)

func _update_fog(t: float) -> void:
	if not _environment:
		return

	var fog = _environment.fog
	match _current_phase:
		"dawn":
			fog.light_color = fog_dawn.lerp(fog_day, t)
			fog.density = lerp(fog_density_dawn, fog_density_day, t)
		"day":
			fog.light_color = fog_day
			fog.density = fog_density_day
		"dusk":
			fog.light_color = fog_day.lerp(fog_dusk, t)
			fog.density = lerp(fog_density_day, fog_density_dusk, t)
		"night":
			fog.light_color = fog_night
			fog.density = fog_density_night

func _update_shadows(t: float) -> void:
	if not _sun_light:
		return

	match _current_phase:
		"dawn", "day":
			_sun_light.light_shadow_max_distance = shadow_distance_day
		"dusk":
			_sun_light.light_shadow_max_distance = lerp(shadow_distance_day, shadow_distance_night, t)
		"night":
			_sun_light.light_shadow_max_distance = shadow_distance_night

func _update_volumetric(t: float) -> void:
	if not _environment:
		return

	var vf = _environment.volumetric_fog
	match _current_phase:
		"dawn":
			vf.density = lerp(0.8, 0.3, t)
			vf.emission = lerp(0.2, 0.05, t)
		"day":
			vf.density = 0.3
			vf.emission = 0.05
		"dusk":
			vf.density = lerp(0.3, 1.0, t)
			vf.emission = lerp(0.05, 0.3, t)
		"night":
			vf.density = 1.0
			vf.emission = 0.3

func _on_phase_changed(new_phase: String) -> void:
	EventBus.emit_signal("day_changed", GameManager.current_day if GameManager else 1, new_phase)

func add_listener(callable: Callable) -> void:
	_listeners.append(callable)

func remove_listener(callable: Callable) -> void:
	_listeners.erase(callable)

func get_time_string() -> String:
	var h = int(current_hour)
	var m = int((current_hour - h) * 60)
	return "%02d:%02d" % [h, m]

## Static access for other scripts
static func get_singleton() -> TimeOfDay:
	return get_tree().root.find_child("TimeOfDay") as TimeOfDay