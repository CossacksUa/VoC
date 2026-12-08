class_name TrDebugPanel
extends CanvasLayer

## F3 debug panel: +/- buttons for every stat, time acceleration, clock jumps and
## a full reset. While it is open it holds the TrBus UI lock, so mouse look stops
## and the mouse cursor is free. It refuses to open while another UI owns the lock
## (the terminal), and the same goes the other way round.

const TIME_SCALES: Array[float] = [1.0, 5.0, 30.0, 0.0]
const TIME_SCALE_TEXT: Array[String] = ["×1", "×5", "×30", "⏸ 0"]
const STEP: float = 10.0

var bus: TrBus
var state: TrState

var _font: SystemFont
var _panel: PanelContainer
var _rows: Dictionary = {}
var _time_label: Label
var _scale_label: Label

func _ready() -> void:
	bus = get_tree().get_first_node_in_group("tr_bus")
	state = get_tree().get_first_node_in_group("tr_state")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
	_build()
	if bus != null:
		bus.stat_changed.connect(_on_stat_changed)
		bus.time_changed.connect(_on_time_changed)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("tr_debug"):
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	if visible:
		close_panel()
	elif bus == null or not bus.is_ui_locked():
		open_panel()

func open_panel() -> void:
	visible = true
	if bus != null:
		bus.ui_lock("debug")
		bus.debug_toggled.emit(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()

func close_panel() -> void:
	visible = false
	if bus != null:
		bus.ui_unlock("debug")
		bus.debug_toggled.emit(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------------- build
func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "DebugPanelRoot"
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = 24.0
	_panel.offset_top = 24.0
	_panel.offset_right = 404.0
	_panel.offset_bottom = 566.0
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.06, 0.07, 0.09, 0.94)
	background.border_color = Color(0.35, 0.55, 0.75, 0.7)
	background.set_border_width_all(1)
	background.set_corner_radius_all(4)
	_panel.add_theme_stylebox_override("panel", background)
	add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_panel.add_child(column)

	column.add_child(_title("ДЕБАГ (F3) — стани та час"))
	column.add_child(_hint("Кнопки змінюють стани напряму"))
	column.add_child(_separator())

	for stat: StringName in TrState.STATS:
		column.add_child(_stat_row(stat))

	column.add_child(_separator())
	_time_label = _hint("")
	column.add_child(_time_label)
	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 4)
	for i in range(TIME_SCALES.size()):
		scale_row.add_child(_button(TIME_SCALE_TEXT[i], _on_time_scale.bind(i), 62.0))
	column.add_child(scale_row)
	_scale_label = _hint("")
	column.add_child(_scale_label)

	column.add_child(_separator())
	var jump_row := HBoxContainer.new()
	jump_row.add_theme_constant_override("separation", 4)
	jump_row.add_child(_button("+1 год", _on_jump.bind(1.0), 78.0))
	jump_row.add_child(_button("+6 год", _on_jump.bind(6.0), 78.0))
	jump_row.add_child(_button("+1 день", _on_jump.bind(24.0), 88.0))
	column.add_child(jump_row)

	column.add_child(_separator())
	column.add_child(_button("Скинути все", _on_reset, 0.0))
	column.add_child(_button("Закрити (F3)", close_panel, 0.0))

func _stat_row(stat: StringName) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_button("−", _on_step.bind(stat, -STEP), 44.0))
	var label := _hint("")
	label.custom_minimum_size = Vector2(228.0, 0.0)
	row.add_child(label)
	row.add_child(_button("+", _on_step.bind(stat, STEP), 44.0))
	_rows[stat] = label
	return row

# -------------------------------------------------------------------- actions
func _on_step(stat: StringName, delta: float) -> void:
	if state != null:
		state.add_stat(stat, delta)

func _on_time_scale(index: int) -> void:
	if state != null:
		state.time_scale = TIME_SCALES[index]
		_refresh()

func _on_jump(hours: float) -> void:
	if state != null:
		state.advance_hours(hours)
		_refresh()

func _on_reset() -> void:
	if state != null:
		state.reset_all()
	_refresh()

func _on_stat_changed(stat: StringName, _value: float, _max_value: float) -> void:
	_refresh_row(stat)

func _on_time_changed(_day: int, _hour: float) -> void:
	_refresh_time()

# -------------------------------------------------------------------- refresh
func _refresh() -> void:
	for stat: StringName in TrState.STATS:
		_refresh_row(stat)
	_refresh_time()

func _refresh_row(stat: StringName) -> void:
	var label: Label = _rows.get(stat, null)
	if label == null:
		return
	if state == null:
		label.text = "%s —" % TrState.STAT_TEXT[stat]
		return
	label.text = "%s  %d%%" % [TrState.STAT_TEXT[stat], int(round(state.get_ratio(stat) * 100.0))]

func _refresh_time() -> void:
	if state == null:
		return
	_time_label.text = "День %d · %s" % [state.day, state.get_time_text()]
	var scale_value: float = state.time_scale
	_scale_label.text = "Час: x%d %s" % [int(scale_value), "(пауза)" if scale_value <= 0.0 else ""]

# -------------------------------------------------------------------- helpers
func _title(text: String) -> Label:
	return _text(text, 16, Color(0.75, 0.9, 1.0, 1.0))

func _hint(text: String) -> Label:
	return _text(text, 13, Color(0.8, 0.84, 0.9, 0.95))

func _text(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String, handler: Callable, min_width: float) -> Button:
	var button := Button.new()
	button.text = text
	if min_width > 0.0:
		button.custom_minimum_size = Vector2(min_width, 0.0)
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(handler)
	return button

func _separator() -> HSeparator:
	return HSeparator.new()
