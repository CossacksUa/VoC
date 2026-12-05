extends Node
class_name DialogueSystem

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

var _current_dialogue: DialogueData = null
var _current_line_index: int = 0
var _is_active: bool = false

func _ready() -> void:
	dialogue_container.visible = false
	choice_button_template.visible = false

	# Listen for dialogue triggers from terminal/radio
	EventBus.connect("terminal_command_entered", _on_terminal_command.bind())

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

	EventBus.emit_signal("game_paused", true)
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
			GameManager.change_reputation(faction, consequence.reputation[faction])

	if consequence.has("flags"):
		for flag in consequence.flags:
			GameManager.set_flag(flag, consequence.flags[flag])

	if consequence.has("items"):
		for item_data in consequence.items:
			# Give item to player
			pass

	if consequence.has("unlock_command"):
		GameManager.unlock_terminal_command(consequence.unlock_command)

func _end_dialogue() -> void:
	_is_active = false
	dialogue_container.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	EventBus.emit_signal("game_paused", false)

	if _current_dialogue:
		dialogue_ended.emit(_current_dialogue.dialogue_id, -1)
		_current_dialogue = null

func skip_dialogue() -> void:
	if _is_active:
		_end_dialogue()

func is_active() -> bool:
	return _is_active

## Dialogue Data Structure (Resource)
class_name DialogueData extends Resource

@export var dialogue_id: String
@export var lines: Array[DialogueLine] = []

class_name DialogueLine extends Resource

@export var speaker: String
@export var text: String
@export var choices: Array[String] = []
@export var choice_consequences: Dictionary = {}  # index -> consequence dict