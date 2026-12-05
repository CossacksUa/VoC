extends Control

## Main Menu Controller

@onready var btn_continue: Button = %BtnContinue
@onready var btn_new_game: Button = %BtnNewGame
@onready var btn_settings: Button = %BtnSettings
@onready var btn_quit: Button = %BtnQuit

func _ready() -> void:
	btn_new_game.pressed.connect(_on_new_game.bind())
	btn_settings.pressed.connect(_on_settings.bind())
	btn_quit.pressed.connect(_on_quit.bind())
	btn_continue.pressed.connect(_on_continue.bind())

	# Check for existing saves
	_update_continue_button()

	# Input handling
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _update_continue_button() -> void:
	var saves = SaveSystem.get_all_saves()
	btn_continue.disabled = saves.is_empty()
	if not saves.is_empty():
		btn_continue.text = "CONTINUE (Day %d)" % saves[0].get("day", 1)

func _on_new_game() -> void:
	# Reset game state
	if GameManager:
		GameManager.current_day = 1
		GameManager.hour_of_day = 6.0
		GameManager.current_phase = "dawn"
		GameManager.towers_state.clear()
		GameManager.discovered_locations = ["base"]
		GameManager.unlocked_terminal_commands = ["help", "stats", "scan", "time", "status"]
		GameManager.faction_reputation = {"corporation": 0, "beastfolk": 0, "unax": 0}
		GameManager.tutorial_completed = false
		GameManager.is_first_run = true
		GameManager._load_default_tower_configs()

	# Load base scene
	get_tree().change_scene_to_packed(preload("res://_Scenes/Base.tscn"))

func _on_continue() -> void:
	var saves = SaveSystem.get_all_saves()
	if saves.is_empty():
		return

	# Load most recent save
	SaveSystem.load_game(saves[0]["slot"])

	# Scene will be changed by GameManager after load
	# For now, just go to base
	get_tree().change_scene_to_packed(preload("res://_Scenes/Base.tscn"))

func _on_settings() -> void:
	# TODO: Settings menu
	print("Settings not implemented yet")

func _on_quit() -> void:
	get_tree().quit()