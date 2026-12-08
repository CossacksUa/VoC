class_name TrHUD
extends CanvasLayer

## Sandbox HUD: six stat bars, clock + day, interaction prompt, crosshair,
## notifications and the sleep fade. Built fully in code so that every number and
## label lives next to the others; values arrive through TrBus signals (TrState
## pushes them there), with a 0.25 s poll as a safety net for the clock.
##
## Node: test_room.tscn / "HUD".

const BAR_WIDTH: float = 250.0
const BAR_HEIGHT: float = 16.0
## Fill colour switches to red below this ratio.
const LOW_RATIO: float = 0.25

var bus: TrBus
var state: TrState

var _font: SystemFont
var _bars: Dictionary = {}
var _values: Dictionary = {}
var _crosshair: Label
var _stat_panel: VBoxContainer
var _clock: Label
var _prompt: Label
var _notify: Label
var _overlay: ColorRect
var _overlay_text: Label
var _sleep_total: float = 0.0
var _notify_tween: Tween
var _tick: float = 0.0

func _ready() -> void:
	bus = get_tree().get_first_node_in_group("tr_bus")
	state = get_tree().get_first_node_in_group("tr_state")
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
	_build()
	if bus != null:
		bus.stat_changed.connect(_on_stat_changed)
		bus.time_changed.connect(_on_time_changed)
		bus.prompt_changed.connect(_on_prompt_changed)
		bus.notify.connect(_on_notify)
		bus.sleep_started.connect(_on_sleep_started)
		bus.sleep_progress.connect(_on_sleep_progress)
		bus.sleep_finished.connect(_on_sleep_finished)
		bus.ui_block_changed.connect(_on_ui_block_changed)
	_refresh_all()

func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 0.25:
		_tick = 0.0
		_refresh_all()

# ---------------------------------------------------------------------- build
func _build() -> void:
	_build_crosshair()
	_build_stat_panel()
	_build_clock()
	_build_prompt()
	_build_notification()
	_build_overlay()

func _build_crosshair() -> void:
	_crosshair = _label("+", 20, Color(1.0, 1.0, 1.0, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_crosshair.name = "Crosshair"
	_set_rect(_crosshair, Vector2(0.5, 0.5), Vector2(0.5, 0.5), Rect2(-14.0, -14.0, 14.0, 14.0))
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_crosshair)

func _build_stat_panel() -> void:
	_stat_panel = VBoxContainer.new()
	_stat_panel.name = "StatPanel"
	_stat_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_panel.add_theme_constant_override("separation", 10)
	# Bottom-right corner: keeps the HUD clear of the F3 debug panel (top-left).
	_set_rect(_stat_panel, Vector2(1.0, 1.0), Vector2(1.0, 1.0), Rect2(-(24.0 + BAR_WIDTH), -290.0, -24.0, -24.0))
	add_child(_stat_panel)
	for stat: StringName in TrState.STATS:
		_stat_panel.add_child(_make_stat_row(stat))

func _make_stat_row(stat: StringName) -> Control:
	var row := VBoxContainer.new()
	row.name = String(stat)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 2)

	var title := _label(String(TrState.STAT_TEXT[stat]), 13, Color(0.85, 0.88, 0.92, 0.95), HORIZONTAL_ALIGNMENT_LEFT)
	row.add_child(title)

	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	bar.max_value = 100.0
	bar.value = 100.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _style(Color(0.08, 0.09, 0.11, 0.85)))
	bar.add_theme_stylebox_override("fill", _style(TrState.STAT_COLOR[stat]))
	row.add_child(bar)

	var value_label := _label("100%", 12, Color(0.95, 0.95, 0.95, 0.9), HORIZONTAL_ALIGNMENT_RIGHT)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.anchor_right = 1.0
	value_label.anchor_bottom = 1.0
	value_label.offset_left = 6.0
	value_label.offset_right = -6.0
	bar.add_child(value_label)

	_bars[stat] = bar
	_values[stat] = value_label
	return row

func _build_clock() -> void:
	_clock = _label("День 1 · 06:00 · ранок", 18, Color(0.9, 0.95, 1.0, 0.95), HORIZONTAL_ALIGNMENT_RIGHT)
	_clock.name = "Clock"
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_set_rect(_clock, Vector2(1.0, 0.0), Vector2(1.0, 0.0), Rect2(-360.0, 18.0, -24.0, 52.0))
	add_child(_clock)

func _build_prompt() -> void:
	_prompt = _label("", 20, Color(1.0, 0.98, 0.85, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.name = "Prompt"
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_set_rect(_prompt, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Rect2(0.0, -150.0, 0.0, -110.0))
	add_child(_prompt)

func _build_notification() -> void:
	_notify = _label("", 18, Color(1.0, 1.0, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_notify.name = "Notification"
	_notify.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notify.visible = false
	_set_rect(_notify, Vector2(0.05, 0.0), Vector2(0.95, 0.0), Rect2(0.0, 56.0, 0.0, 96.0))
	add_child(_notify)

func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "SleepOverlay"
	_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.visible = false
	_set_rect(_overlay, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Rect2(0.0, 0.0, 0.0, 0.0))
	add_child(_overlay)

	_overlay_text = _label("Сон…", 26, Color(0.75, 0.8, 0.95, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_overlay_text.name = "SleepText"
	_overlay_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_overlay_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_rect(_overlay_text, Vector2(0.0, 0.5), Vector2(1.0, 0.5), Rect2(0.0, -40.0, 0.0, 40.0))
	_overlay.add_child(_overlay_text)

# --------------------------------------------------------------------- update
func _refresh_all() -> void:
	if state == null:
		return
	for stat: StringName in TrState.STATS:
		_apply_stat(stat, state.get_stat(stat), state.get_max_stat(stat))
	_refresh_clock()

func _refresh_clock() -> void:
	if state == null or _clock == null:
		return
	_clock.text = "День %d · %s · %s" % [state.day, state.get_time_text(), _phase_text(state.hour)]

func _phase_text(hour: float) -> String:
	if hour < 5.0:
		return "ніч"
	if hour < 11.0:
		return "ранок"
	if hour < 17.0:
		return "день"
	if hour < 22.0:
		return "вечір"
	return "ніч"

func _apply_stat(stat: StringName, value: float, max_value: float) -> void:
	var bar: ProgressBar = _bars.get(stat, null)
	var value_label: Label = _values.get(stat, null)
	if bar == null or value_label == null:
		return
	var ratio: float = value / max_value if max_value > 0.0 else 0.0
	bar.max_value = max_value
	bar.value = value
	value_label.text = "%d%%" % int(round(ratio * 100.0))
	var base: Color = TrState.STAT_COLOR[stat]
	var fill: Color = Color(0.9, 0.2, 0.2) if ratio <= LOW_RATIO else base
	bar.add_theme_stylebox_override("fill", _style(fill))

# -------------------------------------------------------------------- signals
func _on_stat_changed(stat: StringName, value: float, max_value: float) -> void:
	_apply_stat(stat, value, max_value)

func _on_time_changed(_day: int, _hour: float) -> void:
	_refresh_clock()

func _on_prompt_changed(text: String) -> void:
	if _prompt != null:
		_prompt.text = text

## A full-screen console would otherwise show the world HUD through its glass.
func _on_ui_block_changed(blocked: bool, owner_id: String) -> void:
	var covered: bool = blocked and owner_id == "terminal"
	_crosshair.visible = not covered
	_stat_panel.visible = not covered
	_clock.visible = not covered
	if blocked:
		_prompt.text = ""

func _on_notify(text: String, color: Color) -> void:
	if _notify == null:
		return
	_notify.text = text
	_notify.add_theme_color_override("font_color", color)
	_notify.visible = true
	_notify.modulate.a = 0.0
	if _notify_tween != null and _notify_tween.is_valid():
		_notify_tween.kill()
	_notify_tween = create_tween()
	_notify_tween.tween_property(_notify, "modulate:a", 1.0, 0.15)
	_notify_tween.tween_interval(2.5)
	_notify_tween.tween_property(_notify, "modulate:a", 0.0, 0.5)
	_notify_tween.tween_callback(_hide_notify)

func _hide_notify() -> void:
	_notify.visible = false

func _on_sleep_started(hours: float) -> void:
	_sleep_total = hours
	_overlay.visible = true
	_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_overlay_text.text = "Сон…"
	var tween := create_tween()
	tween.tween_property(_overlay, "color:a", 1.0, 0.6)

func _on_sleep_progress(progress: float) -> void:
	_overlay_text.text = "Сон… %0.1f / %0.1f год" % [progress * _sleep_total, _sleep_total]

func _on_sleep_finished() -> void:
	var tween := create_tween()
	tween.tween_property(_overlay, "color:a", 0.0, 0.8)
	tween.tween_callback(_hide_overlay)

func _hide_overlay() -> void:
	_overlay.visible = false

# --------------------------------------------------------------------- helpers
func _label(text: String, size: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("outline_size", 5)
	return label

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	return style

## anchor_a / anchor_b are the (left, top) and (right, bottom) anchor pairs.
func _set_rect(control: Control, anchor_a: Vector2, anchor_b: Vector2, offsets: Rect2) -> void:
	control.anchor_left = anchor_a.x
	control.anchor_top = anchor_a.y
	control.anchor_right = anchor_b.x
	control.anchor_bottom = anchor_b.y
	control.offset_left = offsets.position.x
	control.offset_top = offsets.position.y
	control.offset_right = offsets.size.x
	control.offset_bottom = offsets.size.y
