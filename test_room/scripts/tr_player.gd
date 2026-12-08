class_name TrPlayer
extends CharacterBody3D

## First-person controller for the sandbox: walk / sprint (stamina) / crouch /
## jump / mouse look, flashlight with charge, interaction ray.
## Stand-alone simplified rewrite of _Scripts/Player/PlayerController.gd.
##
## Node layout (scenes/player/tr_player.tscn):
##   TrPlayer (CharacterBody3D)  - origin at the feet
##     Collision (CollisionShape3D, CapsuleShape3D)
##     Head (Node3D) -> Camera3D, Flashlight (SpotLight3D), InteractRay (RayCast3D)

@export var bus: TrBus
@export var state: TrState

@export_group("Movement")
@export var walk_speed: float = 4.2
@export var sprint_speed: float = 7.6
@export var crouch_speed: float = 2.1
@export var jump_velocity: float = 5.0
@export var gravity: float = 22.0
@export var ground_accel: float = 32.0
@export var air_accel: float = 8.0
@export var ground_friction: float = 26.0
@export var air_friction: float = 3.0
@export var mouse_sensitivity: float = 0.0024
@export var pitch_limit_deg: float = 88.0

@export_group("Stance")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var stand_eye: float = 1.65
@export var crouch_eye: float = 0.85
@export var stance_lerp: float = 12.0

@export_group("Stamina")
@export var sprint_drain_per_sec: float = 12.0
@export var stamina_regen_per_sec: float = 22.0
@export var stamina_regen_delay: float = 0.7
@export var min_stamina_to_sprint: float = 8.0

@export_group("Flashlight")
@export var flashlight_drain_per_sec: float = 0.8
@export var flashlight_starts_on: bool = false

@export_group("Interaction")
@export var interaction_distance: float = 3.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Head/Flashlight
@onready var interact_ray: RayCast3D = $Head/InteractRay
@onready var collider: CollisionShape3D = $Collision

var _crouching: bool = false
var _stamina_idle: float = 0.0
var _target: TrInteractable = null
var _last_prompt: String = ""

func _enter_tree() -> void:
	add_to_group("tr_player")

func _ready() -> void:
	if bus == null:
		bus = get_tree().get_first_node_in_group("tr_bus")
	if state == null:
		state = get_tree().get_first_node_in_group("tr_state")
	# own copy of the shape: growing/shrinking it must not touch other instances
	collider.shape = collider.shape.duplicate()
	interact_ray.target_position = Vector3(0.0, 0.0, -interaction_distance)
	flashlight.visible = flashlight_starts_on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _ui_locked():
			return
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		var limit: float = deg_to_rad(pitch_limit_deg)
		head.rotation.x = clampf(head.rotation.x, -limit, limit)
	elif event.is_action_pressed("tr_ui_close"):
		# Esc while no UI holds the lock: release / recapture the mouse.
		if _ui_locked():
			return
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var sprinting: bool = false
	if _ui_locked():
		# Terminal / bed / debug panel own the input: stop dead, keep gravity.
		_crouching = false
		_apply_horizontal(Vector3.ZERO, ground_friction, delta)
		_clear_prompt()
	else:
		_update_stance(delta)
		var direction: Vector3 = _read_direction()
		sprinting = _is_sprinting(direction)
		var speed: float = _current_speed(sprinting)
		var moving: bool = direction.length() > 0.01
		var rate: float = 0.0
		if moving:
			rate = ground_accel if is_on_floor() else air_accel
		else:
			rate = ground_friction if is_on_floor() else air_friction
		_apply_horizontal(direction * speed, rate, delta)
		if Input.is_action_just_pressed("tr_jump") and is_on_floor():
			velocity.y = jump_velocity
		_update_flashlight(delta)
		_update_interaction()

	_update_stamina(delta, sprinting)
	move_and_slide()

func _read_direction() -> Vector3:
	var input: Vector2 = Input.get_vector("tr_left", "tr_right", "tr_forward", "tr_back")
	if input.length() < 0.01:
		return Vector3.ZERO
	return (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()

func _is_sprinting(direction: Vector3) -> bool:
	if state == null or _crouching or direction.length() < 0.01:
		return false
	if not Input.is_action_pressed("tr_sprint"):
		return false
	return state.get_stat(&"stamina") > min_stamina_to_sprint

func _current_speed(sprinting: bool) -> float:
	if _crouching:
		return crouch_speed
	return sprint_speed if sprinting else walk_speed

func _apply_horizontal(target: Vector3, rate: float, delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var next: Vector3 = horizontal.move_toward(target, rate * delta)
	velocity.x = next.x
	velocity.z = next.z

func _update_stance(delta: float) -> void:
	var wants_crouch: bool = Input.is_action_pressed("tr_crouch")
	# Releasing Ctrl under the vent duct must not grow the capsule into it
	# (Jolt would shove the player out): stand up only when there is room.
	if not wants_crouch and _crouching and not _has_room_to_stand():
		wants_crouch = true
	_crouching = wants_crouch
	var shape: CapsuleShape3D = collider.shape as CapsuleShape3D
	var target_height: float = crouch_height if _crouching else stand_height
	var target_eye: float = crouch_eye if _crouching else stand_eye
	var weight: float = clampf(stance_lerp * delta, 0.0, 1.0)
	shape.height = lerpf(shape.height, target_height, weight)
	collider.position.y = shape.height * 0.5
	head.position.y = lerpf(head.position.y, target_eye, weight)

## Shape query for a standing capsule at the current spot, against layer 1 only
## (world geometry, station solids). The probe is lifted 3 cm so the floor the
## player already stands on is not counted as an obstacle.
func _has_room_to_stand() -> bool:
	var radius: float = (collider.shape as CapsuleShape3D).radius
	var probe := CapsuleShape3D.new()
	probe.radius = radius
	probe.height = stand_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis(), global_position + Vector3(0.0, stand_height * 0.5 + 0.03, 0.0))
	query.collision_mask = 1
	query.margin = 0.0
	query.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	return space.intersect_shape(query, 1).is_empty()

func _update_stamina(delta: float, sprinting: bool) -> void:
	if state == null:
		return
	if sprinting:
		_stamina_idle = 0.0
		state.add_stat(&"stamina", -sprint_drain_per_sec * delta)
	else:
		_stamina_idle += delta
		if _stamina_idle >= stamina_regen_delay:
			state.add_stat(&"stamina", stamina_regen_per_sec * delta)

func _update_flashlight(delta: float) -> void:
	if state == null:
		return
	if Input.is_action_just_pressed("tr_flashlight"):
		if not flashlight.visible and state.get_stat(&"battery") <= 0.0:
			_note("Батарея ліхтаря порожня", Color(1.0, 0.7, 0.3))
		else:
			flashlight.visible = not flashlight.visible
	if flashlight.visible:
		state.add_stat(&"battery", -flashlight_drain_per_sec * delta)
		if state.get_stat(&"battery") <= 0.0:
			flashlight.visible = false
			_note("Ліхтар вимкнувся: батарея сіла", Color(1.0, 0.6, 0.3))

func _update_interaction() -> void:
	_target = _resolve_station()
	var prompt: String = "" if _target == null else _target.get_prompt()
	if prompt != _last_prompt:
		_last_prompt = prompt
		if bus != null:
			bus.prompt_changed.emit(prompt)
	if _target != null and Input.is_action_just_pressed("tr_interact"):
		var station: TrInteractable = _target
		station.interact(self)
		if bus != null:
			bus.interaction_performed.emit(station.get_station_id())

## The ray can hit the station body itself (its prompt volume) or the physical
## "Solid" child body that TrInteractable creates for the real prop collision.
func _resolve_station() -> TrInteractable:
	if not interact_ray.is_colliding():
		return null
	var hit: Object = interact_ray.get_collider()
	if hit is TrInteractable:
		return hit as TrInteractable
	var node := hit as Node
	if node != null and node.get_parent() is TrInteractable:
		return node.get_parent() as TrInteractable
	return null

func _clear_prompt() -> void:
	if _target != null or _last_prompt != "":
		_target = null
		_last_prompt = ""
		if bus != null:
			bus.prompt_changed.emit("")

func _ui_locked() -> bool:
	return bus != null and bus.is_ui_locked()

func _note(text: String, color: Color) -> void:
	if bus != null:
		bus.note(text, color)
