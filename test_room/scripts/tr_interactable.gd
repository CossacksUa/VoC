class_name TrInteractable
extends StaticBody3D

## Base class of every sandbox station (the "Interactable" interface).
## Godot has no real interfaces, so duck typing is used - the same shape the
## game's PlayerController looks for: interact(player) + get_prompt().
##
## Two collision volumes per station (see _build_volumes):
##   "Solid"     - child StaticBody3D, layer 1 (world): the *physical* footprint.
##                 The player bumps into it, can jump on the bed / desk.
##   own shape   - "Collision" box grown to standing height, layer 2 only
##                 (interactable): the prompt volume for the view ray.
##
## Layers used by the test room:
##   bit 1 (value 1) - world / greybox geometry + station solids, stops the player
##   bit 2 (value 2) - interactable volumes, seen only by the interaction ray
##   layer value 3   - ray mask (world + interactable), so walls block interaction
##   layer value 4   - player body (never hit by its own ray)
##
## Why two volumes: the interaction ray leaves the camera at eye height (1.65 m),
## while a bed or a desk is far lower. Growing the station's own box to 2 m makes
## it aimable, but if the player also collided with it they would stand on an
## invisible 2 m block instead of on the mattress.

@export var bus: TrBus
@export var state: TrState
@export var prompt_text: String = "[E] Взаємодія"
## Height of the invisible prompt volume (eye height and above is ideal).
@export var interact_height: float = 2.0
## How much wider/deeper than the authored collision box the volume becomes.
@export var interact_padding: float = 0.15

const SOLID_NODE := "Solid"
const SHAPE_NODE := "Collision"

func _enter_tree() -> void:
	add_to_group("tr_interactable")
	# Layer 2 only: the player must be able to walk into the prompt volume.
	collision_layer = 2
	collision_mask = 0

func _ready() -> void:
	if bus == null:
		bus = get_tree().get_first_node_in_group("tr_bus")
	if state == null:
		state = get_tree().get_first_node_in_group("tr_state")
	_build_volumes()

## Splits the authored "Collision" box into a physical solid (layer 1) and a
## standing-height prompt volume (layer 2). Shapes are duplicated: a SubResource
## box is shared between instances of the same scene, so mutating it in place
## would change every copy.
func _build_volumes() -> void:
	var shape_node := get_node_or_null(SHAPE_NODE) as CollisionShape3D
	if shape_node == null:
		return
	var authored := shape_node.shape as BoxShape3D
	if authored == null:
		return

	# 1) Physical solid, exactly the authored footprint: what the player touches.
	if get_node_or_null(SOLID_NODE) == null:
		var solid := StaticBody3D.new()
		solid.name = SOLID_NODE
		solid.collision_layer = 1
		solid.collision_mask = 0
		var solid_shape := CollisionShape3D.new()
		solid_shape.name = "Shape"
		solid_shape.shape = authored.duplicate()
		solid_shape.position = shape_node.position
		solid.add_child(solid_shape)
		add_child(solid)

	# 2) Prompt volume on the station itself: taller, invisible to the player.
	var volume := authored.duplicate() as BoxShape3D
	volume.size = Vector3(authored.size.x + interact_padding * 2.0, interact_height, authored.size.z + interact_padding * 2.0)
	shape_node.shape = volume
	shape_node.position = Vector3(shape_node.position.x, interact_height * 0.5, shape_node.position.z)

## Text shown in the HUD prompt while the player looks at this station.
func get_prompt() -> String:
	return prompt_text

## Called once when the player presses the interaction key. Override in stations.
@warning_ignore("unused_parameter")
func interact(player: Node3D) -> void:
	pass

## Stable id used by the interaction_performed signal.
func get_station_id() -> String:
	return String(name)
