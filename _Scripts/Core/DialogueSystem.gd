extends Node

## Simple Dialogue System - Witcher 3/Skyrim Style
## Short dialogues shown as overlay with choices, mostly for radio/terminal contacts

signal dialogue_started(dialogue_id: String)
signal dialogue_ended(dialogue_id: String, choice_index: int)
signal choice_selected(dialogue_id: String, choice_index: int, choice_text: String)

@onready var dialogue_container: Control = %DialogueContainer
@onready var speaker_label: Label = %SpeakerLabel
@onready var text_label: RichTextLabel = %TextLabel
@onready var choices_container: HBoxContainer = %ChoicesContainer
@onready var choice_button_template: Button = %ChoiceButtonTemplate
@onready var _game_manager = get_node("/root/GameManager")
@onready var _event_bus = get_node("/root/EventBus")

var _current_dialogue: DialogueData = null
var _current_line_index: int = 0
var _is_active: bool = false

func _ready() -> void:
	dialogue_container.visible = false
	choice_button_template.visible = false

	# Create UI styles
	_setup_ui_styles()

	# Listen for dialogue triggers from terminal/radio
	_event_bus.connect("terminal_command_entered", _on_terminal_command.bind())

func _setup_ui_styles() -> void:
	# Background panel style
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.05, 0.08, 0.95)
	panel_style.border_width_top = 2
	panel_style.border_width_bottom = 2
	panel_style.border_width_left = 2
	panel_style.border_width_right = 2
	panel_style.border_color = Color(0.2, 0.3, 0.4, 1)
	panel_style.corner_radius_top_left = 8
	panel_style.corner_radius_top_right = 8
	panel_style.corner_radius_bottom_left = 8
	panel_style.corner_radius_bottom_right = 8

	var background = get_node_or_null("DialogueContainer/Background")
	if background:
		background.theme_override_styles.panel = panel_style

	# Choice button styles
	var normal_style = StyleBoxFlat.new()
	normal_style.bg_color = Color(0.1, 0.15, 0.2, 1)
	normal_style.border_width_top = 1
	normal_style.border_width_bottom = 1
	normal_style.border_width_left = 1
	normal_style.border_width_right = 1
	normal_style.border_color = Color(0.3, 0.4, 0.5, 1)
	normal_style.corner_radius_top_left = 4
	normal_style.corner_radius_top_right = 4
	normal_style.corner_radius_bottom_left = 4
	normal_style.corner_radius_bottom_right = 4

	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = Color(0.15, 0.2, 0.3, 1)
	hover_style.border_width_top = 1
	hover_style.border_width_bottom = 1
	hover_style.border_width_left = 1
	hover_style.border_width_right = 1
	hover_style.border_color = Color(0.4, 0.6, 0.8, 1)
	hover_style.corner_radius_top_left = 4
	hover_style.corner_radius_top_right = 4
	hover_style.corner_radius_bottom_left = 4
	hover_style.corner_radius_bottom_right = 4

	var pressed_style = StyleBoxFlat.new()
	pressed_style.bg_color = Color(0.2, 0.3, 0.4, 1)
	pressed_style.border_width_top = 1
	pressed_style.border_width_bottom = 1
	pressed_style.border_width_left = 1
	pressed_style.border_width_right = 1
	pressed_style.border_color = Color(0.5, 0.7, 1.0, 1)
	pressed_style.corner_radius_top_left = 4
	pressed_style.corner_radius_top_right = 4
	pressed_style.corner_radius_bottom_left = 4
	pressed_style.corner_radius_bottom_right = 4

	if choice_button_template:
		choice_button_template.theme_override_styles.normal = normal_style
		choice_button_template.theme_override_styles.hover = hover_style
		choice_button_template.theme_override_styles.pressed = pressed_style

func _on_terminal_command(command: String, args: Array[String]) -> void:
	if command == "dialogue" and args.size() > 0:
		start_dialogue(args[0])

func start_dialogue(dialogue_id: String) -> void:
	var dialogue = _load_dialogue(dialogue_id)
	if not dialogue:
		push_error("Dialogue not found: %s" % dialogue_id)
		return

	_current_dialogue = dialogue
	_current_line_index = 0
	_is_active = true

	dialogue_container.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_event_bus.emit_signal("game_paused", true)
	dialogue_started.emit(dialogue_id)

	_show_current_line()

func _load_dialogue(dialogue_id: String) -> DialogueData:
	# Try to load from _Data/Dialogues/
	var path = "res://_Data/Dialogues/%s.tres" % dialogue_id
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path)

	# Fallback: create from CSV or return null
	return null

func _show_current_line() -> void:
	if not _current_dialogue or _current_line_index >= _current_dialogue.lines.size():
		_end_dialogue()
		return

	var line = _current_dialogue.lines[_current_line_index]

	speaker_label.text = line.speaker
	text_label.text = line.text

	# Clear previous choices
	for child in choices_container.get_children():
		if child != choice_button_template:
			child.queue_free()

	if line.choices.size() > 0:
		for i in range(line.choices.size()):
			var choice_text = line.choices[i]
			var btn = choice_button_template.duplicate()
			btn.text = choice_text
			btn.visible = true
			btn.pressed.connect(_on_choice_selected.bind(i))
			choices_container.add_child(btn)
	else:
		# Auto-advance after delay for non-choice lines
		var timer = Timer.new()
		timer.wait_time = 3.0
		timer.one_shot = true
		timer.timeout.connect(_advance_line.bind())
		add_child(timer)
		timer.start()

func _on_choice_selected(index: int) -> void:
	if not _current_dialogue:
		return

	var line = _current_dialogue.lines[_current_line_index]
	choice_selected.emit(_current_dialogue.dialogue_id, index, line.choices[index])

	# Check if choice has consequences
	if line.choice_consequences and line.choice_consequences.has(index):
		var consequence = line.choice_consequences[index]
		_apply_consequence(consequence)

	_advance_line()

func _advance_line() -> void:
	_current_line_index += 1
	_show_current_line()

func _apply_consequence(consequence: Dictionary) -> void:
	# Apply dialogue consequences: reputation, flags, items, etc.
	if consequence.has("reputation"):
		for faction in consequence.reputation:
			_game_manager.change_reputation(faction, consequence.reputation[faction])

	if consequence.has("flags"):
		for flag in consequence.flags:
			_game_manager.set_flag(flag, consequence.flags[flag])

	if consequence.has("items"):
		for item_data in consequence.items:
			# Give item to player
			pass

	if consequence.has("unlock_command"):
		_game_manager.unlock_terminal_command(consequence.unlock_command)

func _end_dialogue() -> void:
	_is_active = false
	dialogue_container.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_event_bus.emit_signal("game_paused", false)

	if _current_dialogue:
		dialogue_ended.emit(_current_dialogue.dialogue_id, -1)
		_current_dialogue = null

func skip_dialogue() -> void:
	if _is_active:
		_end_dialogue()

func is_active() -> bool:
	return _is_active

## Dialogue Data Structure (Resource)
class DialogueData extends Resource:

	@export var dialogue_id: String
	@export var lines: Array[DialogueLine] = []

class DialogueLine extends Resource:

	@export var speaker: String
	@export var text: String
	@export var choices: Array[String] = []
	@export var choice_consequences: Dictionary = {}  # index -> consequence dict