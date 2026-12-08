extends StaticBody3D
class_name TerminalSystem

## Terminal CLI System - World-space UI
## Commands registered via command registry, supports glitch effects at high stress

@export var output_history_size: int = 100
@export var terminal_width_chars: int = 80
@export var terminal_height_lines: int = 24

@onready var output_label: RichTextLabel = %OutputLabel
@onready var input_line: LineEdit = %InputLine
@onready var prompt_label: Label = %PromptLabel
@onready var terminal_mesh: MeshInstance3D = %TerminalMesh
@onready var screen_mesh: MeshInstance3D = %Screen
@onready var terminal_ui: CanvasLayer = %TerminalUI
@onready var _game_manager = get_node("/root/GameManager")

# Command registry: command_name -> Callable
var commands: Dictionary = {}
var command_history: Array[String] = []
var history_index: int = -1

# Glitch state
var _glitch_intensity: float = 0.0
var _glitch_timer: float = 0.0
var _is_open: bool = false

# Built-in commands
const BUILTIN_COMMANDS = {
	"help": {"desc": "Show available commands", "func": "_cmd_help"},
	"stats": {"desc": "Show player vital stats", "func": "_cmd_stats"},
	"scan": {"desc": "Scan surrounding area for anomalies/signals", "func": "_cmd_scan"},
	"time": {"desc": "Show current in-game time", "func": "_cmd_time"},
	"status": {"desc": "Show tower/system status", "func": "_cmd_status"},
	"order": {"desc": "Order supplies via drone: order <item_id> [count]", "func": "_cmd_order"},
	"repair": {"desc": "Initiate tower repair: repair <tower_id> <module>", "func": "_cmd_repair"},
	"logs": {"desc": "Show recent system logs", "func": "_cmd_logs"},
	"travel": {"desc": "Fast travel to discovered location: travel <location_id>", "func": "_cmd_travel"},
	"clear": {"desc": "Clear terminal output", "func": "_cmd_clear"},
	"version": {"desc": "Show game version", "func": "_cmd_version"},
}

func _ready() -> void:
	# Create meshes
	if terminal_mesh:
		terminal_mesh.mesh = BoxMesh.new()
		terminal_mesh.mesh.size = Vector3(0.8, 1.2, 0.5)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.08, 0.1, 1)
		mat.roughness = 0.3
		mat.metallic = 0.7
		terminal_mesh.material_override = mat

	if screen_mesh:
		screen_mesh.mesh = PlaneMesh.new()
		screen_mesh.mesh.size = Vector2(0.6, 0.45)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.0, 0.1, 0.0, 1)
		mat.roughness = 0.1
		mat.emission_enabled = true
		mat.emission = Color(0.0, 0.3, 0.0, 1)  # "emission_color" does not exist in Godot 4
		mat.emission_energy_multiplier = 0.5
		screen_mesh.material_override = mat

	_register_builtin_commands()
	_setup_ui()
	# The UI is controlled via TerminalUI CanvasLayer visibility
	process_mode = Node.PROCESS_MODE_ALWAYS  # Run even when paused

	var eb = get_node_or_null("/root/EventBus")
	if eb:
		eb.connect("terminal_command_entered", _on_external_command.bind())
		eb.connect("player_stress_changed", _on_stress_changed.bind())

	# Initial boot message
	_print_line("POLARIS HORIZON TERMINAL v2.4.1", "accent")
	_print_line("Type 'help' for available commands.", "dim")
	_print_line("", "normal")

func _setup_ui() -> void:
	input_line.focus_mode = Control.FOCUS_ALL
	input_line.text_submitted.connect(_on_input_submitted.bind())
	input_line.gui_input.connect(_on_input_gui_input.bind())

	# Create UI styles
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.0, 0.05, 0.0, 0.95)
	panel_style.border_width_top = 2
	panel_style.border_width_bottom = 2
	panel_style.border_width_left = 2
	panel_style.border_width_right = 2
	panel_style.border_color = Color(0.0, 0.4, 0.0, 1)
	panel_style.corner_radius_top_left = 4
	panel_style.corner_radius_top_right = 4
	panel_style.corner_radius_bottom_left = 4
	panel_style.corner_radius_bottom_right = 4

	var background = get_node_or_null("TerminalUI/TerminalControl/Background")
	if background:
		# Godot 4: Control has no assignable theme_override_styles dictionary.
		background.add_theme_stylebox_override("panel", panel_style)

	var input_style = StyleBoxFlat.new()
	input_style.bg_color = Color(0, 0, 0, 0)
	input_style.border_width_top = 0
	input_style.border_width_bottom = 1
	input_style.border_width_left = 0
	input_style.border_width_right = 0
	input_style.border_color = Color(0.0, 0.4, 0.0, 1)

	var focus_style = StyleBoxFlat.new()
	focus_style.bg_color = Color(0, 0, 0, 0)
	focus_style.border_width_top = 0
	focus_style.border_width_bottom = 1
	focus_style.border_width_left = 0
	focus_style.border_width_right = 0
	focus_style.border_color = Color(0.0, 1.0, 0.4, 1)

	# Style output label
	output_label.bbcode_enabled = true
	output_label.scroll_following = true
	output_label.custom_minimum_size = Vector2(600, 400)

	# Style input line
	if input_line:
		input_line.add_theme_stylebox_override("normal", input_style)
		input_line.add_theme_stylebox_override("focus", focus_style)
		input_line.add_theme_stylebox_override("read_only", input_style.duplicate())

func _register_builtin_commands() -> void:
	for cmd_name in BUILTIN_COMMANDS:
		var info = BUILTIN_COMMANDS[cmd_name]
		commands[cmd_name] = Callable(self, info["func"])

func _on_external_command(command: String, args: Array[String]) -> void:
	if command == "toggle":
		toggle_terminal()
	elif command == "execute":
		execute_command(args[0], args.slice(1))

func toggle_terminal() -> void:
	_is_open = not _is_open
	if terminal_ui:
		terminal_ui.visible = _is_open
	if _is_open:
		input_line.grab_focus()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_input_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		return

	_print_line("[USER] %s" % text, "user_input")
	command_history.append(text.strip_edges())
	history_index = command_history.size()

	_parse_and_execute(text.strip_edges())
	input_line.clear()

func _on_input_gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP:
				if command_history.size() > 0 and history_index > 0:
					history_index -= 1
					input_line.text = command_history[history_index]
					input_line.cursor_position = input_line.text.length()
					get_viewport().accept_event()
			KEY_DOWN:
				if command_history.size() > 0 and history_index < command_history.size() - 1:
					history_index += 1
					input_line.text = command_history[history_index]
					input_line.cursor_position = input_line.text.length()
					get_viewport().accept_event()
				elif history_index == command_history.size() - 1:
					history_index = command_history.size()
					input_line.clear()
					get_viewport().accept_event()

func _parse_and_execute(input_text: String) -> void:
	var parts = input_text.split(" ", false, 1)
	var cmd = parts[0].to_lower()
	var args = parts[1].split(" ", false) if parts.size() > 1 else []

	if commands.has(cmd):
		var result = commands[cmd].call(args)
		# Check if call resulted in an error (callable.call returns error code)
		if result != OK:
			_print_line("ERROR: Command '%s' failed" % cmd, "error")
	else:
		_print_line("Unknown command: '%s'. Type 'help'." % cmd, "error")

func execute_command(cmd: String, args: Array[String]) -> void:
	if commands.has(cmd):
		commands[cmd].call(args)
	else:
		_print_line("Unknown command: '%s'" % cmd, "error")

# ===== BUILT-IN COMMAND IMPLEMENTATIONS =====

func _cmd_help(args: Array[String]) -> void:
	_print_line("AVAILABLE COMMANDS:", "header")
	for cmd_name in commands:
		var desc = ""
		if cmd_name in BUILTIN_COMMANDS:
			desc = BUILTIN_COMMANDS[cmd_name]["desc"]
		_print_line("  [color=#00ff88]%s[/color] - %s" % [cmd_name.ljust(12), desc], "normal")
	_print_line("", "normal")
	_print_line("Navigation: UP/DOWN arrows for history", "dim")

func _cmd_stats(args: Array[String]) -> void:
	if not GameManager or not _game_manager.player_stats:
		_print_line("Player stats unavailable", "error")
		return

	var s = _game_manager.player_stats
	_print_line("PLAYER VITALS:", "header")
	_print_line("  Health:    [color=%s]%d/%d[/color]" % [_color_for_percent(s.get_health_percent()), s.health, s.max_health], "normal")
	_print_line("  Hunger:    [color=%s]%d/%d[/color]" % [_color_for_percent(s.hunger/s.max_hunger), s.hunger, s.max_hunger], "normal")
	_print_line("  Thirst:    [color=%s]%d/%d[/color]" % [_color_for_percent(s.thirst/s.max_thirst), s.thirst, s.max_thirst], "normal")
	_print_line("  Sleep:     [color=%s]%d/%d[/color]" % [_color_for_percent(s.sleep/s.max_sleep), s.sleep, s.max_sleep], "normal")
	_print_line("  Stress:    [color=%s]%d/%d[/color]" % [_color_for_percent(s.get_stress_percent(), true), s.stress, s.max_stress], "normal")
	_print_line("  Sanity:    [color=%s]%d/%d[/color]" % [_color_for_percent(s.sanity/s.max_sanity), s.sanity, s.max_sanity], "normal")
	_print_line("", "normal")

func _cmd_scan(args: Array[String]) -> void:
	_print_line("SCANNING SECTOR...", "accent")
	# Simulate scan
	var results = [
		"Sector clear. No anomalies detected.",
		"Signal strength: NOMINAL",
		"Nearby towers: 3 (Alpha: ONLINE, Bravo: POWER FAIL, Charlie: SENSOR OFFLINE)",
		"Fauna traces: Wolf pack 200m NW",
		"Atmospheric conditions: Stable"
	]
	for line in results:
		_print_line("  %s" % line, "scan_result")
		await get_tree().create_timer(0.1).timeout
	_print_line("SCAN COMPLETE", "accent")

func _cmd_time(args: Array[String]) -> void:
	if _game_manager:
		_print_line("CURRENT TIME: %s (Day %d, %s)" % [_game_manager.get_time_string(), _game_manager.current_day, _game_manager.current_phase.capitalize()], "accent")
		_print_line("Day length: %.1f real minutes" % _game_manager.day_length_minutes, "dim")
	else:
		_print_line("Time system unavailable", "error")

func _cmd_status(args: Array[String]) -> void:
	if not GameManager:
		_print_line("GameManager unavailable", "error")
		return

	_print_line("TOWER STATUS:", "header")
	for tower_id in _game_manager.towers_state:
		var tower = _game_manager.towers_state[tower_id]
		var status = "OPERATIONAL" if _game_manager.is_tower_operational(tower_id) else "DEGRADED"
		var color = "lime" if status == "OPERATIONAL" else "yellow"
		_print_line("  %s: [color=%s]%s[/color]" % [tower_id.to_upper(), color, status], "normal")
		for module in tower.modules:
			var m_status = "ONLINE" if tower.modules[module] else "OFFLINE"
			var m_color = "lime" if m_status == "ONLINE" else "red"
			_print_line("    %s: [color=%s]%s[/color]" % [module.capitalize(), m_color, m_status], "dim")
	_print_line("", "normal")
	_print_line("DISCOVERED LOCATIONS: %s" % ", ".join(_game_manager.discovered_locations), "accent")

func _cmd_order(args: Array[String]) -> void:
	if args.is_empty():
		_print_line("Usage: order <item_id> [count]", "error")
		_print_line("Available: ration, water, medkit, battery, filter, comp_electronic, comp_mechanical", "dim")
		return

	var item_id = args[0]
	var count = args[1].to_int() if args.size() > 1 else 1
	count = clamp(count, 1, 10)

	_print_line("PLACING ORDER: %s x%d" % [item_id, count], "accent")
	_print_line("Estimated delivery: 5-15 minutes", "dim")
	_print_line("Cost deducted from corporate account.", "dim")

	# Trigger drone delivery via EventBus
	var eb = get_node_or_null("/root/EventBus")
	if eb:
		eb.emit_signal("drone_order_placed", item_id, 300.0 + randf_range(0, 600))  # 5-15 min game time

func _cmd_repair(args: Array[String]) -> void:
	if args.size() < 2:
		_print_line("Usage: repair <tower_id> <module>", "error")
		_print_line("Modules: power, antenna, sensor", "dim")
		return

	var tower_id = args[0]
	var module = args[1]

	if not _game_manager.towers_state.has(tower_id):
		_print_line("Unknown tower: %s" % tower_id, "error")
		return

	if not _game_manager.towers_state[tower_id].modules.has(module):
		_print_line("Invalid module: %s" % module, "error")
		return

	_print_line("INITIATING REMOTE DIAGNOSTIC: %s - %s" % [tower_id, module], "accent")
	_print_line("Dispatching repair drone...", "dim")
	# Actual repair handled by TowerRepairSystem when player arrives

func _cmd_logs(args: Array[String]) -> void:
	_print_line("SYSTEM LOGS (last 10):", "header")
	var logs = [
		"[Day %d 06:00] System boot. All nominal." % _game_manager.current_day,
		"[Day %d 08:30] Tower Bravo power fluctuation detected." % _game_manager.current_day,
		"[Day %d 12:15] Drone delivery completed: Rations x3." % _game_manager.current_day,
		"[Day %d 18:45] Anomaly spike detected Sector 7. Intensity: 0.3" % _game_manager.current_day,
		"[Day %d 22:00] Night cycle initiated. Stress monitoring active." % _game_manager.current_day,
	]
	for log in logs:
		_print_line("  %s" % log, "log_entry")

func _cmd_travel(args: Array[String]) -> void:
	if args.is_empty():
		_print_line("Usage: travel <location_id>", "error")
		_print_line("Discovered: %s" % ", ".join(_game_manager.discovered_locations), "dim")
		return

	var loc = args[0]
	if loc not in _game_manager.discovered_locations:
		_print_line("Location not discovered: %s" % loc, "error")
		return

	_print_line("FAST TRAVEL INITIATED: %s" % loc, "accent")
	_print_line("Warning: Time advances during travel.", "warning")
	# Actual travel handled by SceneLoader

func _cmd_clear(args: Array[String]) -> void:
	output_label.clear()

func _cmd_version(args: Array[String]) -> void:
	_print_line("VoC Alpha v%s" % _game_manager.game_version if GameManager else "0.1.0", "accent")
	_print_line("Godot 4.7 | Forward+ | Jolt Physics", "dim")

# ===== OUTPUT HELPERS =====

func _print_line(text: String, style: String = "normal") -> void:
	var styled_text = _apply_style(text, style)
	output_label.append_text(styled_text + "\n")

	# Limit history
	if output_label.get_line_count() > output_history_size:
		# RichTextLabel doesn't have easy line removal, so we'll just let it grow for now
		pass

func _apply_style(text: String, style: String) -> String:
	match style:
		"header": return "[color=#ffff00][b]%s[/b][/color]" % text
		"accent": return "[color=#00ff88]%s[/color]" % text
		"error": return "[color=#ff4444]%s[/color]" % text
		"warning": return "[color=#ffaa00]%s[/color]" % text
		"dim": return "[color=#666666]%s[/color]" % text
		"user_input": return "[color=#ffffff]> %s[/color]" % text
		"scan_result": return "[color=#88ff88]  >> %s[/color]" % text
		"log_entry": return "[color=#aaaaaa]%s[/color]" % text
		"normal": return "[color=#cccccc]%s[/color]" % text
	return text

func _color_for_percent(percent: float, invert: bool = false) -> String:
	if invert:
		percent = 1.0 - percent
	if percent > 0.6: return "lime"
	if percent > 0.3: return "yellow"
	return "red"

# ===== GLITCH EFFECTS =====

func _on_stress_changed(current: float, max: float) -> void:
	var percent = current / max
	_glitch_intensity = max(0.0, (percent - 0.5) * 2.0)  # Starts at 50% stress

	# Glitch effect applied via shader parameter if available
	# (scanlines_shader reference removed - add ShaderMaterial to scene if needed)

func _process(delta: float) -> void:
	if _glitch_intensity > 0.0:
		_glitch_timer += delta
		# Random glitch flicker
		if randf() < _glitch_intensity * 0.1:
			_apply_random_glitch()

func _apply_random_glitch() -> void:
	# Corrupt last line occasionally
	var line_count = output_label.get_line_count()
	if line_count > 0 and randf() < 0.3:
		var glitch_chars = "!@#$%^&*()_+-=[]{}|;':\",./<>?"
		var corrupted = ""
		for c in output_label.get_text().split("\n")[-2]:  # Second to last line
			corrupted += c if randf() > 0.1 else glitch_chars[randi() % glitch_chars.length()]
		# Note: RichTextLabel doesn't easily support line replacement
		# Full implementation would use a custom line buffer