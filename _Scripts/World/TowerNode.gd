extends StaticBody3D
class_name TowerNode

## Tower Module - Interactable tower with repairable modules

@export var tower_id: String = "tower_alpha"
@export var modules_config: Array[String] = ["power", "antenna", "sensor"]
@export var interaction_distance: float = 3.0

@onready var interaction_area: Area3D = %InteractionArea
@onready var modules_container: Node3D = %ModulesContainer
@onready var status_light: OmniLight3D = %StatusLight

var _current_modules: Dictionary = {}
var _is_player_near: bool = false

func _ready() -> void:
	_setup_modules()
	_update_visual_state()

	interaction_area.body_entered.connect(_on_player_entered.bind())
	interaction_area.body_exited.connect(_on_player_exited.bind())

	# Sync with GameManager
	if GameManager and GameManager.towers_state.has(tower_id):
		_current_modules = GameManager.towers_state[tower_id].modules.duplicate(true)
	else:
		# Initialize from config
		for module in modules_config:
			_current_modules[module] = true
		if GameManager:
			GameManager.towers_state[tower_id] = {"modules": _current_modules, "last_repaired_day": 0, "position": global_position}

func _setup_modules() -> void:
	# Create visual module indicators if not exist
	for i, module_name in enumerate(modules_config):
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
			label.text = module_name.upper()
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
				mat.emission_color = mat.albedo_color * 0.5
				mat.emission_enabled = true
				indicator.material = mat

			if label:
				label.label_text = "%s: %s" % [module_name.upper(), "ONLINE" if is_online else "OFFLINE"]
				label.label_color = Color.WHITE if is_online else Color.RED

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
		EventBus.emit_signal("interaction_available", self, "[E] Diagnose %s" % tower_id.upper())

func _on_player_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_is_player_near = false
		EventBus.emit_signal("interaction_unavailable", self)

func get_interaction_prompt() -> String:
	var status = "OPERATIONAL" if is_operational() else "DEGRADED"
	return "[E] Diagnose %s (%s)" % [tower_id.upper(), status]

func interact(player: Node3D) -> void:
	_show_diagnostic_ui()

func _show_diagnostic_ui() -> void:
	_print_line("=== TOWER DIAGNOSTIC: %s ===" % tower_id.upper(), "header")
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

	if GameManager:
		GameManager.towers_state[tower_id].modules[module_name] = true
		GameManager.towers_state[tower_id].last_repaired_day = GameManager.current_day
		EventBus.emit_signal("tower_repaired", tower_id, module_name)

	_print_line("%s REPAIRED successfully." % module_name.capitalize(), "accent")
	return true

func damage_module(module_name: String, damage_type: String = "unknown") -> void:
	if modules_config.has(module_name) and _current_modules.get(module_name, false):
		_current_modules[module_name] = false
		_update_visual_state()

		if GameManager:
			GameManager.towers_state[tower_id].modules[module_name] = false
			EventBus.emit_signal("tower_damaged", tower_id, module_name, damage_type)

		_print_line("WARNING: %s %s DAMAGED (%s)" % [tower_id.upper(), module_name.upper(), damage_type.upper()], "error")

func _get_required_part(module_name: String) -> String:
	match module_name:
		"power": return "Electronic Components x2 + Battery x1"
		"antenna": return "Mechanical Parts x1 + Electronic Components x1"
		"sensor": return "Electronic Components x3"
	return "Unknown parts"

func _print_line(text: String, style: String = "normal") -> void:
	EventBus.emit_signal("terminal_output_added", text, style == "error")

func get_save_data() -> Dictionary:
	return {
		"tower_id": tower_id,
		"modules": _current_modules,
		"position": global_position
	}