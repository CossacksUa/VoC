extends Area3D
class_name AnomalyZone

## Anomaly Zone - Applies stress, visual/audio effects when player enters

@export var anomaly_id: String = "anomaly_test"
@export var anomaly_type: String = "spatial"  # spatial, temporal, psychic, radiation
@export var intensity: float = 0.5  # 0.0 - 1.0
@export var radius: float = 20.0
@export var stress_per_second: float = 2.0
@export var damage_per_second: float = 0.0
@export var require_protection: bool = false  # needs gas mask / rad suit
@export var visual_effect: String = "distortion"  # distortion, static, chromatic_aberration, fog

@onready var collision_shape: CollisionShape3D = %CollisionShape
@onready var visual_effect_node: Node3D = %VisualEffect
@onready var audio_player: AudioStreamPlayer3D = %AudioPlayer

var _players_inside: Array[Node3D] = []
var _effect_intensity: float = 0.0

func _ready() -> void:
	_setup_collision()
	_setup_visuals()
	_setup_audio()

	body_entered.connect(_on_body_entered.bind())
	body_exited.connect(_on_body_exited.bind())

	# Initial state
	monitoring = false
	_effect_intensity = 0.0

func _setup_collision() -> void:
	if collision_shape:
		var sphere = SphereShape3D.new()
		sphere.radius = radius
		collision_shape.shape = sphere

	monitorable = true
	monitoring = true
	collision_layer = 0
	collision_mask = 1  # Player layer

func _setup_visuals() -> void:
	# Create visual effect if not exists
	if not visual_effect_node:
		var vfx = GPUParticles3D.new()
		vfx.name = "VisualEffect"
		vfx.emitting = false
		vfx.amount = 50
		vfx.lifetime = 2.0
		vfx.one_shot = false
		vfx.local_coords = false
		vfx.emission_shape = 1  # GPUParticles3D.EMISSION_SHAPE_SPHERE
		vfx.emission_sphere_radius = radius * 0.8
		add_child(vfx)
		visual_effect_node = vfx

	# Configure based on type
	match anomaly_type:
		"spatial":
			_configure_spatial_distortion()
		"temporal":
			_configure_temporal_glitch()
		"psychic":
			_configure_psychic_haze()
		"radiation":
			_configure_radiation_glow()

func _configure_spatial_distortion() -> void:
	if visual_effect_node is GPUParticles3D:
		var p = visual_effect_node
		p.emission_shape = 1  # GPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radius * 0.8
		p.initial_velocity = Vector3(0, 0.5, 0)
		p.scale_amount = 0.5
		var curve = Curve.new()
		curve.add_point(Vector2(0, 0.1))
		curve.add_point(Vector2(1, 0))
		p.scale_amount_curve = curve

		var grad = Gradient.new()
		var colors = [Color(0.2, 0.8, 1, 0.3), Color(0.5, 0.2, 1, 0.1), Color(0, 0, 0, 0)]
		grad.set_colors(colors)
		p.color_ramp = grad
		p.material = ShaderMaterial.new()
		# Shader would go here for distortion

func _configure_temporal_glitch() -> void:
	# Time-slow particles
	pass

func _configure_psychic_haze() -> void:
	# Purple/pink haze
	if visual_effect_node is GPUParticles3D:
		var p = visual_effect_node
		var grad = Gradient.new()
		var colors = [Color(1, 0, 1, 0.2), Color(0.5, 0, 0.5, 0.1), Color(0, 0, 0, 0)]
		grad.set_colors(colors)
		p.color_ramp = grad

func _configure_radiation_glow() -> void:
	# Green glow
	if visual_effect_node is GPUParticles3D:
		var p = visual_effect_node
		var grad = Gradient.new()
		var colors = [Color(0, 1, 0.2, 0.3), Color(0, 0.5, 0.1, 0.1), Color(0, 0, 0, 0)]
		grad.set_colors(colors)
		p.color_ramp = grad

func _setup_audio() -> void:
	if not audio_player:
		var audio = AudioStreamPlayer3D.new()
		audio.name = "AudioPlayer"
		# audio.stream = preload("res://_Audio/Ambient/anomaly_hum.ogg")  # Add file later
		audio.volume_db = -20.0
		audio.max_distance = radius * 2.0
		audio.attenuation_filter_cutoff_hz = 500.0
		add_child(audio)
		audio_player = audio

func _process(delta: float) -> void:
	# Pulse visual effect
	if visual_effect_node:
		_effect_intensity = lerp(_effect_intensity, intensity, delta * 2.0)
		if visual_effect_node is GPUParticles3D:
			visual_effect_node.emitting = _effect_intensity > 0.1
			visual_effect_node.amount = int(50 * _effect_intensity)

	# Apply effects to players inside
	for player in _players_inside:
		if not is_instance_valid(player):
			continue
		_apply_effects_to_player(player, delta)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_players_inside.append(body)
		EventBus.emit_signal("hud_show_notification", "ANOMALY DETECTED: %s" % anomaly_type.to_upper(), 4.0, "warning")
		EventBus.emit_signal("anomaly_triggered", anomaly_id, intensity)

		# Play entry sound
		if audio_player:
			audio_player.play()

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_players_inside.erase(body)
		EventBus.emit_signal("hud_show_notification", "Anomaly zone cleared", 3.0, "info")

func _apply_effects_to_player(player: Node3D, delta: float) -> void:
	# Stress accumulation
	if player.has_method("get_player_stats"):
		var stats = player.get_player_stats()
		if stats:
			stats.stress += stress_per_second * intensity * delta

	# Damage (radiation, etc.)
	if damage_per_second > 0.0 and player.has_method("take_damage"):
		player.take_damage(damage_per_second * intensity * delta)

	# Visual glitch via EventBus (picked up by HUD/Terminal)
	if intensity > 0.3:
		EventBus.emit_signal("play_sfx", "anomaly_pulse", player.global_position, -10.0)

	# Check protection
	if require_protection and player.has_method("has_protection"):
		if not player.has_protection(anomaly_type):
			# Extra damage/stress
			if player.has_method("get_player_stats"):
				var stats = player.get_player_stats()
				if stats:
					stats.stress += 5.0 * delta

func get_save_data() -> Dictionary:
	return {
		"anomaly_id": anomaly_id,
		"intensity": intensity,
		"position": global_position
	}