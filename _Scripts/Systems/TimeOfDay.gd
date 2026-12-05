extends Resource
class_name TimeOfDay

## Time of Day Configuration - Provides Environment setup for WorldEnvironment
## Time update logic is handled by GameManager

@export_group("Time Settings")
@export var day_length_minutes: float = 30.0  # Real minutes per full day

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

func _init() -> void:
	pass

func get_environment() -> Environment:
	var env = Environment.new()
	# Sky
	var sky = Sky.new()
	sky.mode = 1  # Sky.MODE_PROCEDURAL
	sky.procedural_sky_energy_multiplier = 1.0
	env.sky = sky

	# Fog
	env.fog.enabled = true
	env.fog.height_enabled = true
	env.fog.height_min = -10.0
	env.fog.height_max = 50.0
	env.fog.height_curve = Curve.new()

	# Tonemap
	env.adjustment.enabled = true
	env.adjustment.contrast = 1.1
	env.adjustment.saturation = 0.9

	# Bloom
	env.bloom.enabled = true
	env.bloom.intensity = 0.1
	env.bloom.threshold = 1.0

	# Volumetric Fog
	env.volumetric_fog.enabled = true
	env.volumetric_fog.emission = 0.1
	env.volumetric_fog.density = 0.5
	return env

func get_phase(hour: float) -> String:
	if hour >= 5.0 and hour < 8.0:
		return "dawn"
	elif hour >= 8.0 and hour < 18.0:
		return "day"
	elif hour >= 18.0 and hour < 22.0:
		return "dusk"
	return "night"

func get_phase_progress(hour: float) -> float:
	match get_phase(hour):
		"dawn": return (hour - 5.0) / 3.0
		"day": return (hour - 8.0) / 10.0
		"dusk": return (hour - 18.0) / 4.0
		"night":
			var h = hour if hour >= 22.0 else hour + 24.0
			return (h - 22.0) / 7.0
	return 0.0

func get_sun_color(hour: float) -> Color:
	var phase = get_phase(hour)
	var t = get_phase_progress(hour)
	match phase:
		"dawn": return sun_color_dawn.lerp(sun_color_day, t)
		"day": return sun_color_day
		"dusk": return sun_color_day.lerp(sun_color_dusk, t)
		"night": return sun_color_night
	return sun_color_day

func get_sun_energy(hour: float) -> float:
	var phase = get_phase(hour)
	var t = get_phase_progress(hour)
	match phase:
		"dawn": return lerp(sun_energy_dawn, sun_energy_day, t)
		"day": return sun_energy_day
		"dusk": return lerp(sun_energy_day, sun_energy_dusk, t)
		"night": return sun_energy_night
	return sun_energy_day

func get_sky_color(hour: float) -> Color:
	var phase = get_phase(hour)
	var t = get_phase_progress(hour)
	match phase:
		"dawn": return sky_dawn.lerp(sky_day, t)
		"day": return sky_day
		"dusk": return sky_day.lerp(sky_dusk, t)
		"night": return sky_night
	return sky_day

func get_fog_color(hour: float) -> Color:
	var phase = get_phase(hour)
	var t = get_phase_progress(hour)
	match phase:
		"dawn": return fog_dawn.lerp(fog_day, t)
		"day": return fog_day
		"dusk": return fog_day.lerp(fog_dusk, t)
		"night": return fog_night
	return fog_day

func get_fog_density(hour: float) -> float:
	var phase = get_phase(hour)
	var t = get_phase_progress(hour)
	match phase:
		"dawn": return lerp(fog_density_dawn, fog_density_day, t)
		"day": return fog_density_day
		"dusk": return lerp(fog_density_day, fog_density_dusk, t)
		"night": return fog_density_night
	return fog_density_day

func get_shadow_distance(hour: float) -> float:
	var phase = get_phase(hour)
	var t = get_phase_progress(hour)
	if phase == "day":
		return shadow_distance_day
	elif phase == "night":
		return shadow_distance_night
	else:
		return lerp(shadow_distance_night, shadow_distance_day, t)

func get_singleton() -> TimeOfDay:
	return self