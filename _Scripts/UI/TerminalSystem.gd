extends Control
class_name TerminalSystem

## Terminal CLI System - World-space UI
## Commands registered via command registry, supports glitch effects at high stress

@export var output_history_size: int = 100
@export var terminal_width_chars: int = 80
@export var terminal_height_lines: int = 24

@onready var output_label: RichTextLabel = %OutputLabel
@onready var input_line: LineEdit = %InputLine
@onready var prompt_label: Label = %PromptLabel
@onready var scanlines_shader: ShaderMaterial = %ScanlinesMaterial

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
	_register_builtin_commands()
	_setup_ui()
	hidden = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # Run even when paused

	EventBus.connect("terminal_command_entered", _on_external_command.bind())
	EventBus.connect("player_stress_changed", _on_stress_changed.bind())

	# Initial boot message
	_print_line("POLARIS HORIZON TERMINAL v2.4.1", "accent")
	_print_line("Type 'help' for available commands.", "dim")
	_print_line("", "normal")

func _setup_ui() -> void:
	input_line.focus_mode = Control.FOCUS_ALL
	input_line.text_submitted.connect(_on_input_submitted.bind())
	input_line.gui_input.connect(_on_input_gui_input.bind())

	# Style output label
	output_label.bbcode_enabled = true
	output_label.scroll_following = true
	output_label.custom_minimum_size = Vector2(600, 400)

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
	visible = _is_open
	if _is_open:
		input_line.grab_focus()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_input_submitted(text: String) -> void:
	if text.strip().is_empty():
		return

	_print_line("[USER] %s" % text, "user_input")
	command_history.append(text.strip())
	history_index = command_history.size()

	_parse_and_execute(text.strip())
	input_line.clear()

func _on_input_gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP:
				if command_history.size() > 0 and history_index > 0:
					history_index -= 1
					input_line.text = command_history[history_index]
					input_line.cursor_position = input_line.text.length()
					accept_event()
			KEY_DOWN:
				if command_history.size() > 0 and history_index < command_history.size() - 1:
					history_index += 1
					input_line.text = command_history[history_index]
					input_line.cursor_position = input_line.text.length()
					accept_event()
				elif history_index == command_history.size() - 1:
					history_index = command_history.size()
					input_line.clear()
					accept_event()

func _parse_and_execute(input_text: String) -> void:
	var parts = input_text.split(" ", false, 1)
	var cmd = parts[0].to_lower()
	var args = parts.size() > 1 ? parts[1].split(" ", false) : []

	if commands.has(cmd):
		try:
			commands[cmd].call(args)
		except:
			_print_line("ERROR: Command '%s' failed: %s" % [cmd, @error], "error")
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
	if not GameManager or not GameManager.player_stats:
		_print_line("Player stats unavailable", "error")
		return

	var s = GameManager.player_stats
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
	if GameManager:
		_print_line("CURRENT TIME: %s (Day %d, %s)" % [GameManager.get_time_string(), GameManager.current_day, GameManager.current_phase.capitalize()], "accent")
		_print_line("Day length: %.1f real minutes" % GameManager.day_length_minutes, "dim")
	else:
		_print_line("Time system unavailable", "error")

func _cmd_status(args: Array[String]) -> void:
	if not GameManager:
		_print_line("GameManager unavailable", "error")
		return

	_print_line("TOWER STATUS:", "header")
	for tower_id in GameManager.towers_state:
		var tower = GameManager.towers_state[tower_id]
		var status = "OPERATIONAL" if GameManager.is_tower_operational(tower_id) else "DEGRADED"
		var color = "lime" if status == "OPERATIONAL" else "yellow"
		_print_line("  %s: [color=%s]%s[/color]" % [tower_id.upper(), color, status], "normal")
		for module in tower.modules:
			var m_status = "ONLINE" if tower.modules[module] else "OFFLINE"
			var m_color = "lime" if m_status == "ONLINE" else "red"
			_print_line("    %s: [color=%s]%s[/color]" % [module.capitalize(), m_color, m_status], "dim")
	_print_line("", "normal")
	_print_line("DISCOVERED LOCATIONS: %s" % ", ".join(GameManager.discovered_locations), "accent")

func _cmd_order(args: Array[String]) -> void:
	if args.is_empty():
		_print_line("Usage: order <item_id> [count]", "error")
		_print_line("Available: ration, water, medkit, battery, filter, comp_electronic, comp_mechanical", "dim")
		return

	var item_id = args[0]
	var count = args.size() > 1 ? args[1].to_int() : 1
	count = clamp(count, 1, 10)

	_print_line("PLACING ORDER: %s x%d" % [item_id, count], "accent")
	_print_line("Estimated delivery: 5-15 minutes", "dim")
	_print_line("Cost deducted from corporate account.", "dim")

	# Trigger drone delivery via EventBus
	EventBus.emit_signal("drone_order_placed", item_id, 300.0 + randf_range(0, 600))  # 5-15 min game time

func _cmd_repair(args: Array[String]) -> void:
	if args.size() < 2:
		_print_line("Usage: repair <tower_id> <module>", "error")
		_print_line("Modules: power, antenna, sensor", "dim")
		return

	var tower_id = args[0]
	var module = args[1]

	if not GameManager.towers_state.has(tower_id):
		_print_line("Unknown tower: %s" % tower_id, "error")
		return

	if not GameManager.towers_state[tower_id].modules.has(module):
		_print_line("Invalid module: %s" % module, "error")
		return

	_print_line("INITIATING REMOTE DIAGNOSTIC: %s - %s" % [tower_id, module], "accent")
	_print_line("Dispatching repair drone...", "dim")
	# Actual repair handled by TowerRepairSystem when player arrives

func _cmd_logs(args: Array[String]) -> void:
	_print_line("SYSTEM LOGS (last 10):", "header")
	var logs = [
		"[Day %d 06:00] System boot. All nominal." % GameManager.current_day,
		"[Day %d 08:30] Tower Bravo power fluctuation detected." % GameManager.current_day,
		"[Day %d 12:15] Drone delivery completed: Rations x3." % GameManager.current_day,
		"[Day %d 18:45] Anomaly spike detected Sector 7. Intensity: 0.3" % GameManager.current_day,
		"[Day %d 22:00] Night cycle initiated. Stress monitoring active." % GameManager.current_day,
	]
	for log in logs:
		_print_line("  %s" % log, "log_entry")

func _cmd_travel(args: Array[String]) -> void:
	if args.is_empty():
		_print_line("Usage: travel <location_id>", "error")
		_print_line("Discovered: %s" % ", ".join(GameManager.discovered_locations), "dim")
		return

	var loc = args[0]
	if loc not in GameManager.discovered_locations:
		_print_line("Location not discovered: %s" % loc, "error")
		return

	_print_line("FAST TRAVEL INITIATED: %s" % loc, "accent")
	_print_line("Warning: Time advances during travel.", "warning")
	# Actual travel handled by SceneLoader

func _cmd_clear(args: Array[String]) -> void:
	output_label.clear()

func _cmd_version(args: Array[String]) -> void:
	_print_line("VoC Alpha v%s" % GameManager.game_version if GameManager else "0.1.0", "accent")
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

	if scanlines_shader:
		scanlines_shader.set_shader_parameter("glitch_intensity", _glitch_intensity)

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