extends Control

## Main Menu Controller

var btn_continue: Button
var btn_new_game: Button
var btn_settings: Button
var btn_quit: Button

var _save_system
var _game_manager

func _ready() -> void:
	# Debug: print scene tree
	print("MainMenu _ready, name: ", name)
	print("Children: ", get_child_count())
	for i in range(get_child_count()):
		print("  Child ", i, ": ", get_child(i).name)

	# Get node references using find_child
	btn_continue = find_child("BtnContinue") as Button
	btn_new_game = find_child("BtnNewGame") as Button
	btn_settings = find_child("BtnSettings") as Button
	btn_quit = find_child("BtnQuit") as Button

	print("btn_continue: ", btn_continue)
	print("btn_new_game: ", btn_new_game)

	_save_system = get_node("/root/SaveSystem")
	_game_manager = get_node("/root/GameManager")

	if btn_new_game:
		btn_new_game.pressed.connect(_on_new_game.bind())
	if btn_settings:
		btn_settings.pressed.connect(_on_settings.bind())
	if btn_quit:
		btn_quit.pressed.connect(_on_quit.bind())
	if btn_continue:
		btn_continue.pressed.connect(_on_continue.bind())

	# Check for existing saves
	_update_continue_button()

	# Input handling
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _update_continue_button() -> void:
	if not btn_continue:
		return
	var saves = _save_system.get_all_saves()
	btn_continue.disabled = saves.is_empty()
	if not saves.is_empty():
		btn_continue.text = "CONTINUE (Day %d)" % saves[0].get("day", 1)

func _on_new_game() -> void:
	# Reset game state
	_game_manager.current_day = 1
	_game_manager.hour_of_day = 6.0
	_game_manager.current_phase = "dawn"
	_game_manager.towers_state.clear()
	_game_manager.discovered_locations = ["base"] as Array[String]
	_game_manager.unlocked_terminal_commands = ["help", "stats", "scan", "time", "status"] as Array[String]
	_game_manager.faction_reputation = {"corporation": 0, "beastfolk": 0, "unax": 0}
	_game_manager.tutorial_completed = false
	_game_manager.is_first_run = true
	_game_manager._load_default_tower_configs()

	# Load base scene
	get_tree().change_scene_to_file("res://_Scenes/Base.tscn")

func _on_continue() -> void:
	var saves = _save_system.get_all_saves()
	if saves.is_empty():
		return

	# Load most recent save
	_save_system.load_game(saves[0]["slot"])

	# Scene will be changed by GameManager after load
	# For now, just go to base
	get_tree().change_scene_to_file("res://_Scenes/Base.tscn")

func _on_settings() -> void:
	# TODO: Settings menu
	print("Settings not implemented yet")

func _on_quit() -> void:
	get_tree().quit()
