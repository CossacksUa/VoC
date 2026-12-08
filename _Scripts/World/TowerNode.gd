extends StaticBody3D
class_name TowerNode

## Tower Module - Interactable tower with repairable modules

@export var tower_id: String = "tower_alpha"
@export var modules_config: Array[String] = ["power", "antenna", "sensor"]
@export var interaction_distance: float = 3.0

@onready var interaction_area: Area3D = %InteractionArea
@onready var interaction_shape: CollisionShape3D = %InteractionShape
@onready var modules_container: Node3D = %ModulesContainer
@onready var status_light: OmniLight3D = %StatusLight
@onready var _game_manager = get_node("/root/GameManager")
@onready var _event_bus = get_node("/root/EventBus")

var _current_modules: Dictionary = {}
var _is_player_near: bool = false

func _ready() -> void:
	# Create interaction collision shape
	if interaction_shape:
		var shape = BoxShape3D.new()
		shape.size = Vector3(6.0, 20.0, 6.0)
		interaction_shape.shape = shape

	# Create tower meshes
	var tower_base = get_node_or_null("TowerBase")
	if tower_base:
		tower_base.mesh = CylinderMesh.new()
		tower_base.mesh.height = 20.0
		tower_base.mesh.top_radius = 1.0
		tower_base.mesh.bottom_radius = 2.0
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.25, 0.28, 1)
		mat.roughness = 0.7
		mat.metallic = 0.2
		tower_base.material_override = mat

	var tower_top = get_node_or_null("TowerTop")
	if tower_top:
		tower_top.mesh = BoxMesh.new()
		tower_top.mesh.size = Vector3(4.0, 3.0, 4.0)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.2, 0.22, 1)
		mat.roughness = 0.6
		mat.metallic = 0.3
		tower_top.material_override = mat

	# Create antenna meshes
	var antenna_array = get_node_or_null("AntennaArray")
	if antenna_array:
		var antenna_mat = StandardMaterial3D.new()
		antenna_mat.albedo_color = Color(0.15, 0.15, 0.15, 1)
		antenna_mat.roughness = 0.3
		antenna_mat.metallic = 0.8

		for i in range(4):
			var antenna = antenna_array.get_child(i)
			if antenna and antenna is MeshInstance3D:
				antenna.mesh = CylinderMesh.new()
				antenna.mesh.height = 8.0
				antenna.mesh.bottom_radius = 0.05
				antenna.mesh.top_radius = 0.02
				antenna.material_override = antenna_mat

	_setup_modules()
	_update_visual_state()

	interaction_area.body_entered.connect(_on_player_entered.bind())
	interaction_area.body_exited.connect(_on_player_exited.bind())

	# Sync with GameManager
	if _game_manager and _game_manager.towers_state.has(tower_id):
		_current_modules = _game_manager.towers_state[tower_id].modules.duplicate(true)
	else:
		# Initialize from config
		for module in modules_config:
			_current_modules[module] = true
		if _game_manager:
			_game_manager.towers_state[tower_id] = {"modules": _current_modules, "last_repaired_day": 0, "position": global_position}

func _setup_modules() -> void:
	# Create visual module indicators if not exist
	for i in range(modules_config.size()):
		var module_name = modules_config[i]
		var existing = modules_container.find_child(module_name)
		if not existing:
			var module_node = Node3D.new()
			module_node.name = module_name
			module_node.transform = Transform3D.IDENTITY.translated(Vector3(i * 2.0 - 2.0, 0, 0))
			modules_container.add_child(module_node)

			# Visual indicator (CSG Cylinder)
			var indicator = CSGCylinder3D.new()
			indicator.name = "Indicator"
			indicator.radius = 0.3
			indicator.height = 1.5
			indicator.material = StandardMaterial3D.new()
			module_node.add_child(indicator)

			# Label
			var label = Label3D.new()
			label.name = "Label"
			label.text = module_name.to_upper()
			label.transform = Transform3D.IDENTITY.translated(Vector3(0, 1.2, 0))
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			module_node.add_child(label)

func _update_visual_state() -> void:
	var all_online = true
	for module_name in modules_config:
		var module_node = modules_container.find_child(module_name)
		if module_node:
			var indicator = module_node.find_child("Indicator")
			var label = module_node.find_child("Label")
			var is_online = _current_modules.get(module_name, false)

			if indicator and indicator.material:
				var mat = indicator.material.duplicate() as StandardMaterial3D
				mat.albedo_color = Color.GREEN if is_online else Color.RED
				mat.emission = mat.albedo_color * 0.5  # was emission_color (Godot 3)
				mat.emission_enabled = true
				indicator.material = mat

			if label:
				# Label3D has no label_text/label_color: it is text()/modulate().
				label.text = "%s: %s" % [module_name.to_upper(), "ONLINE" if is_online else "OFFLINE"]
				label.modulate = Color.WHITE if is_online else Color.RED

			if not is_online:
				all_online = false

	# Status light on top
	if status_light:
		status_light.light_color = Color.GREEN if all_online else Color.RED
		status_light.light_energy = 2.0 if all_online else 1.0
		status_light.omni_shadow_enabled = all_online

func _on_player_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_is_player_near = true
		_event_bus.emit_signal("interaction_available", self, "[E] Diagnose %s" % tower_id.to_upper())

func _on_player_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_is_player_near = false
		_event_bus.emit_signal("interaction_unavailable", self)

func get_interaction_prompt() -> String:
	var status = "OPERATIONAL" if is_operational() else "DEGRADED"
	return "[E] Diagnose %s (%s)" % [tower_id.to_upper(), status]

func interact(player: Node3D) -> void:
	_show_diagnostic_ui()

func _show_diagnostic_ui() -> void:
	_print_line("=== TOWER DIAGNOSTIC: %s ===" % tower_id.to_upper(), "header")
	for module_name in modules_config:
		var status = "ONLINE" if _current_modules.get(module_name, false) else "OFFLINE"
		var color = "lime" if status == "ONLINE" else "red"
		_print_line("  %s: [color=%s]%s[/color]" % [module_name.capitalize(), color, status], "normal")
	_print_line("", "normal")

	if not is_operational():
		_print_line("REQUIRED PARTS:", "accent")
		for module_name in modules_config:
			if not _current_modules.get(module_name, false):
				var part = _get_required_part(module_name)
				_print_line("  %s: %s" % [module_name.capitalize(), part], "dim")
		_print_line("Use 'repair %s <module>' on terminal or interact with part in inventory." % tower_id, "dim")
	else:
		_print_line("All systems nominal.", "accent")

func is_operational() -> bool:
	for module_name in modules_config:
		if not _current_modules.get(module_name, false):
			return false
	return true

func repair_module(module_name: String, player_stats: PlayerStats = null) -> bool:
	if not modules_config.has(module_name):
		return false

	if _current_modules.get(module_name, false):
		_print_line("%s already operational." % module_name.capitalize(), "warning")
		return true

	# Check if player has required part (simplified)
	var required_part = _get_required_part(module_name)
	# TODO: Check inventory

	_current_modules[module_name] = true
	_update_visual_state()

	if _game_manager:
		_game_manager.towers_state[tower_id].modules[module_name] = true
		_game_manager.towers_state[tower_id].last_repaired_day = _game_manager.current_day
		_event_bus.emit_signal("tower_repaired", tower_id, module_name)

	_print_line("%s REPAIRED successfully." % module_name.capitalize(), "accent")
	return true

func damage_module(module_name: String, damage_type: String = "unknown") -> void:
	if modules_config.has(module_name) and _current_modules.get(module_name, false):
		_current_modules[module_name] = false
		_update_visual_state()

		if _game_manager:
			_game_manager.towers_state[tower_id].modules[module_name] = false
			_event_bus.emit_signal("tower_damaged", tower_id, module_name, damage_type)

		_print_line("WARNING: %s %s DAMAGED (%s)" % [tower_id.to_upper(), module_name.to_upper(), damage_type.to_upper()], "error")

func _get_required_part(module_name: String) -> String:
	match module_name:
		"power": return "Electronic Components x2 + Battery x1"
		"antenna": return "Mechanical Parts x1 + Electronic Components x1"
		"sensor": return "Electronic Components x3"
	return "Unknown parts"

func _print_line(text: String, style: String = "normal") -> void:
	_event_bus.emit_signal("terminal_output_added", text, style == "error")

func get_save_data() -> Dictionary:
	return {
		"tower_id": tower_id,
		"modules": _current_modules,
		"position": global_position
	}