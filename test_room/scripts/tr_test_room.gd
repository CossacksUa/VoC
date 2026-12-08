class_name TrTestRoom
extends Node3D

## Entry point of the sandbox (run with F6 / "Run Current Scene").
## Registers the tr_* actions in code, wires TrBus/TrState into the player and
## into every station of the "tr_interactable" group, then prints a small self check.

@onready var bus: TrBus = $TrBus
@onready var state: TrState = $TrState
@onready var player: TrPlayer = $Player

func _ready() -> void:
	TrInput.register_actions()
	_wire()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_report()

## @export properties are the primary channel; the group lookup inside each node
## is only a fallback, so a station dropped into the scene by hand still works.
func _wire() -> void:
	if player != null:
		player.bus = bus
		player.state = state
	var stations: Array[Node] = get_tree().get_nodes_in_group("tr_interactable")
	for i in range(stations.size()):
		var station: TrInteractable = stations[i] as TrInteractable
		if station != null:
			station.bus = bus
			station.state = state

func _report() -> void:
	var stations: Array[Node] = get_tree().get_nodes_in_group("tr_interactable")
	var ids: Array = []
	for i in range(stations.size()):
		ids.append(String(stations[i].name))
	print("[test_room] ready | stations: ", ids, " | day ", state.day, " ", state.get_time_text())
	print("[test_room] keys: WASD, Shift run, Ctrl crouch, Space jump, E use, F flashlight, F3 debug, Tab inventory, Esc mouse")
