class_name TrTerminalUI
extends CanvasLayer

## CRT / UNIX style console for the terminal station.
## Commands live in a registry (name -> {"callable": Callable, "help": String}),
## so adding a command is a single _register() line - nothing else has to change.
##
## Escape closes the console; Up/Down walk the input history.
## While open it holds the TrBus UI lock ("terminal"), which stops player input.

signal closed()

const FONT_NAMES: Array[String] = ["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"]
const COLOR_TEXT := Color(0.55, 1.0, 0.62)
const COLOR_DIM := Color(0.38, 0.62, 0.42)
const COLOR_ACCENT := Color(0.78, 1.0, 0.88)
const COLOR_ERROR := Color(1.0, 0.48, 0.42)
## Longest console scrollback before the oldest lines get dropped.
const MAX_OUTPUT_LINES: int = 400

var state: TrState
var bus: TrBus

var _font: SystemFont
var _output: RichTextLabel
var _input_line: LineEdit
var _registry: Dictionary = {}
var _history: Array[String] = []
var _history_index: int = 0
var _flags: Dictionary = {}
var _open: bool = false
var _booted: bool = false
var _output_lines: int = 0

## Wired by the station before the node enters the tree.
func setup(p_state: TrState, p_bus: TrBus) -> void:
	state = p_state
	bus = p_bus

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(FONT_NAMES)
	_build()
	_register_commands()

func is_open() -> bool:
	return _open

func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("tr_ui_close"):
		close()
		get_viewport().set_input_as_handled()
		return
	var key_event := event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo:
		if key_event.keycode == KEY_UP:
			_navigate(-1)
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_DOWN:
			_navigate(1)
			get_viewport().set_input_as_handled()

func open() -> void:
	_open = true
	visible = true
	if bus != null:
		bus.ui_lock("terminal")
		bus.terminal_opened.emit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_input_line.grab_focus()
	if not _booted:
		_booted = true
		_print_banner()

func close() -> void:
	_open = false
	visible = false
	if bus != null:
		bus.ui_unlock("terminal")
		bus.terminal_closed.emit()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()

# ---------------------------------------------------------------------- build
func _build() -> void:
	var background := ColorRect.new()
	background.name = "Screen"
	background.color = Color(0.01, 0.03, 0.015, 0.95)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	background.anchor_right = 1.0
	background.anchor_bottom = 1.0
	add_child(background)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_bottom", 40)
	background.add_child(margin)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var header := _mono_label("СТАНЦІЯ СПОСТЕРЕЖЕННЯ «ВОКАР» · КОНСОЛЬ v0.4", 15, COLOR_ACCENT)
	header.name = "Header"
	column.add_child(header)
	column.add_child(HSeparator.new())

	_output = RichTextLabel.new()
	_output.name = "Output"
	_output.bbcode_enabled = true
	_output.scroll_following = true
	_output.selection_enabled = false
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output.add_theme_font_override("normal_font", _font)
	_output.add_theme_font_size_override("normal_font_size", 15)
	_output.add_theme_stylebox_override("normal", _empty_style())
	column.add_child(_output)

	column.add_child(HSeparator.new())

	var input_row := HBoxContainer.new()
	input_row.name = "InputRow"
	input_row.add_theme_constant_override("separation", 8)
	column.add_child(input_row)
	var prompt := _mono_label("voc@station:~$", 15, COLOR_ACCENT)
	prompt.name = "Prompt"
	input_row.add_child(prompt)

	_input_line = LineEdit.new()
	_input_line.name = "InputLine"
	_input_line.flat = true
	_input_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_line.add_theme_font_override("font", _font)
	_input_line.add_theme_font_size_override("font_size", 15)
	_input_line.add_theme_color_override("font_color", COLOR_TEXT)
	_input_line.add_theme_color_override("caret_color", COLOR_ACCENT)
	_input_line.add_theme_stylebox_override("normal", _empty_style())
	_input_line.add_theme_stylebox_override("focus", _empty_style())
	_input_line.text_submitted.connect(_on_submitted)
	input_row.add_child(_input_line)

	var hint := _mono_label("Esc — вийти · ↑↓ — історія команд", 12, COLOR_DIM)
	hint.name = "Hint"
	column.add_child(hint)

# ------------------------------------------------------------------- commands
## Adds (or replaces) a command. handler receives an Array of string arguments.
func _register(command: String, help: String, handler: Callable) -> void:
	_registry[command] = {"help": help, "callable": handler}

func _register_commands() -> void:
	_register("help", "список команд", _cmd_help)
	_register("status", "стати гравця, час і стан станцій", _cmd_status)
	_register("ping", "перевірка каналу зв'язку", _cmd_ping)
	_register("tasks", "тестові завдання та їхній статус", _cmd_tasks)
	_register("clear", "очистити екран", _cmd_clear)

# --------------------------------------------------------------------- input
func _on_submitted(text: String) -> void:
	var line: String = text.strip_edges()
	_input_line.clear()
	if line.is_empty():
		return
	_history.append(line)
	_history_index = _history.size()
	_print("> %s" % line, COLOR_DIM)
	_execute(line)

func _navigate(step: int) -> void:
	if _history.is_empty():
		return
	_history_index = clampi(_history_index + step, 0, _history.size())
	if _history_index == _history.size():
		_input_line.text = ""
	else:
		_input_line.text = _history[_history_index]
	_input_line.caret_column = _input_line.text.length()

func _execute(line: String) -> void:
	var parts: PackedStringArray = line.split(" ", false)
	var command: String = parts[0].to_lower()
	var args: Array = []
	if parts.size() > 1:
		for i in range(1, parts.size()):
			args.append(parts[i])
	if not _registry.has(command):
		_print("невідома команда: '%s'. Введіть 'help'." % command, COLOR_ERROR)
		return
	_flags["%s_used" % command] = true
	var entry: Dictionary = _registry[command]
	var callable: Callable = entry["callable"]
	callable.call(args)

# ------------------------------------------------------------------ built-ins
@warning_ignore("unused_parameter")
func _cmd_help(args: Array) -> void:
	_print("ДОСТУПНІ КОМАНДИ:", COLOR_ACCENT)
	var names: Array = _registry.keys()
	names.sort()
	for command: String in names:
		var entry: Dictionary = _registry[command]
		_print("  %s %s" % [command.rpad(10), entry["help"]], COLOR_TEXT)

@warning_ignore("unused_parameter")
func _cmd_status(args: Array) -> void:
	if state == null:
		_print("TrState недоступний", COLOR_ERROR)
		return
	_print("СТАН ГРАВЦЯ", COLOR_ACCENT)
	for stat: StringName in TrState.STATS:
		var value: float = state.get_stat(stat)
		var max_value: float = state.get_max_stat(stat)
		var ratio: float = state.get_ratio(stat)
		_print("  %s %s %3.0f / %3.0f  (%3.0f%%)" % [
			String(TrState.STAT_TEXT[stat]).rpad(14),
			_bar(ratio),
			value,
			max_value,
			ratio * 100.0,
		], COLOR_TEXT)
	_print("ЧАС  День %d, %s (%s)" % [state.day, state.get_time_text(), "сон" if state.sleeping else "не спить"], COLOR_TEXT)
	_print("Масштаб часу: x%d" % int(state.time_scale), COLOR_DIM)
	var stations: Array[Node] = get_tree().get_nodes_in_group("tr_interactable")
	_print("СТАНЦІЇ (%d)" % stations.size(), COLOR_ACCENT)
	for i in range(stations.size()):
		_print("  %s — OK" % String(stations[i].name), COLOR_TEXT)

@warning_ignore("unused_parameter")
func _cmd_ping(args: Array) -> void:
	_print("ping vocar-relay — pong (12 ms)", COLOR_TEXT)
	_print("канал стабільний", COLOR_DIM)

@warning_ignore("unused_parameter")
func _cmd_tasks(args: Array) -> void:
	_print("ТЕСТОВІ ЗАВДАННЯ:", COLOR_ACCENT)
	var lines: Array = TrTasks.get_lines(state, _flags)
	for line: String in lines:
		_print("  %s" % line, COLOR_TEXT)

@warning_ignore("unused_parameter")
func _cmd_clear(args: Array) -> void:
	_output.clear()
	_output_lines = 0

# ---------------------------------------------------------------------- output
func _print_banner() -> void:
	var day_text: String = str(state.day) if state != null else "?"
	var time_text: String = state.get_time_text() if state != null else "--:--"
	_print("VoC SANDBOX TERMINAL v0.4 (тестова кімната)", COLOR_ACCENT)
	_print("День %s, %s. Введіть 'help' для списку команд." % [day_text, time_text], COLOR_DIM)

func _print(text: String, color: Color) -> void:
	# Typed text must never be parsed as markup: without this, "help [" would
	# swallow the rest of the line into a broken BBCode tag.
	var safe: String = text.replace("[", "[lb]")
	_output.append_text("[color=#%s]%s[/color]\n" % [color.to_html(false), safe])
	_output_lines += 1
	# Bounded scrollback (RichTextLabel has no cheap "remove first line").
	if _output_lines > MAX_OUTPUT_LINES:
		_output.clear()
		_output_lines = 1
		_output.append_text("[color=#8899AA]… старий вивід обрізано (ліміт %d рядків)[/color]\n" % MAX_OUTPUT_LINES)

func _bar(ratio: float) -> String:
	var filled: int = clampi(int(round(ratio * 10.0)), 0, 10)
	return "[%s%s]" % ["|".repeat(filled), ".".repeat(10 - filled)]

# -------------------------------------------------------------------- helpers
func _mono_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _empty_style() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()
