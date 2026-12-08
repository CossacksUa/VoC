extends CharacterBody3D
class_name PlayerController

## FPS Player Controller for Godot 4.7
## Features: walk/sprint/crouch/jump, head bob, lean, stamina, interaction raycast

## The project defines NO custom input actions (project.godot stays untouched), so
## every action this controller polls is registered here, in code, once at start-up.
const PHYSICAL_KEY_ACTIONS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"interact": KEY_E,
}
const KEYCODE_ACTIONS := {
	"sprint": KEY_SHIFT,
	"crouch": KEY_CTRL,
	"pause": KEY_ESCAPE,
}

static func ensure_input_actions() -> void:
	for action: String in PHYSICAL_KEY_ACTIONS:
		_register_action(action, PHYSICAL_KEY_ACTIONS[action], true)
	for action: String in KEYCODE_ACTIONS:
		_register_action(action, KEYCODE_ACTIONS[action], false)

static func _register_action(action: String, key: Key, physical: bool) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	if InputMap.action_get_events(action).is_empty():
		var event := InputEventKey.new()
		if physical:
			event.physical_keycode = key
		else:
			event.keycode = key
		InputMap.action_add_event(action, event)

@export_group("Movement")
@export var walk_speed: float = 4.0
@export var sprint_speed: float = 8.0
@export var crouch_speed: float = 2.0
@export var jump_velocity: float = 5.5
@export var gravity: float = 9.8 * 2.5
@export var accel: float = 20.0
@export var decel: float = 15.0
@export var air_accel: float = 5.0
@export var air_decel: float = 2.0

@export_group("Stamina")
@export var max_stamina: float = 100.0
@export var stamina: float = 100.0
@export var stamina_drain_rate: float = 25.0  # per second while sprinting
@export var stamina_regen_rate: float = 15.0  # per second when not sprinting
@export var stamina_regen_delay: float = 1.0  # seconds after sprint before regen

@export_group("Camera & Head Bob")
@export var camera: Camera3D
@export var head_bob_amount: float = 0.05
@export var head_bob_speed: float = 12.0
@export var head_bob_sprint_mult: float = 1.5
@export var lean_amount: float = 0.15
@export var lean_speed: float = 8.0

@export_group("Mouse Look")
@export var mouse_sensitivity: float = 0.0025
@export var max_pitch_degrees: float = 85.0

@export_group("Interaction")
@export var interaction_distance: float = 3.0
@export var interaction_layer_mask: int = 1  # Layer 1 = interactables

@export_group("References")
@export var player_stats: PlayerStats
@export var inventory: Inventory

# Internal state
var _velocity = Vector3.ZERO
var _target_velocity = Vector3.ZERO
var _is_sprinting = false
var _is_crouching = false
var _is_grounded = false
var _stamina_regen_timer = 0.0
var _head_bob_timer = 0.0
var _lean_target = 0.0
var _current_lean = 0.0
var _original_camera_y = 0.0
var _crouch_height = 1.0
var _stand_height = 1.8

# Components
var _interaction_raycast: RayCast3D
var _camera_pivot: Node3D
var _inventory_ui: Control = null

@onready var _game_manager = get_node("/root/GameManager")
@onready var _event_bus = get_node("/root/EventBus")
@onready var _save_system = get_node("/root/SaveSystem")

signal interacted(target: Node3D, action: String)
signal stamina_changed(current: float, max: float)

func _ready() -> void:
	# ItemPickup/TowerNode/AnomalyZone all test body.is_in_group("player"); the
	# player was never added to that group, so "player nearby" never triggered.
	add_to_group("player")
	ensure_input_actions()
	_setup_camera()
	_setup_interaction_raycast()
	_setup_collision()
	_setup_inventory()

	# Register with GameManager
	if _game_manager:
		_game_manager.player_node = self
		if player_stats:
			_game_manager.player_stats = player_stats
		else:
			player_stats = PlayerStats.new()
			_game_manager.player_stats = player_stats

	_original_camera_y = camera.position.y if camera else 0.0
	var col_shape_node = get_node_or_null("CollisionShape3D")
	var collision_shape = col_shape_node.shape if col_shape_node else null
	_stand_height = collision_shape.height if collision_shape else 1.8
	_crouch_height = _stand_height * 0.5

	_event_bus.connect("game_paused", _on_game_paused.bind())
	_event_bus.connect("game_loaded", _on_game_loaded.bind())

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # needed for mouse look

func _setup_camera() -> void:
	if not camera:
		var cam = get_node_or_null("Camera3D") or get_node_or_null("Pivot/Camera3D")
		if not cam:
			# Create camera if not exists
			cam = Camera3D.new()
			cam.name = "Camera3D"
			cam.position = Vector3(0, 1.7, 0)
			add_child(cam)
		camera = cam
	if camera:
		camera.make_current()

func _setup_interaction_raycast() -> void:
	_interaction_raycast = RayCast3D.new()
	# The ray is a child of the CAMERA, so its local -Z is the view direction.
	_interaction_raycast.target_position = Vector3(0, 0, -interaction_distance)
	_interaction_raycast.collision_mask = interaction_layer_mask
	_interaction_raycast.enabled = true
	_interaction_raycast.add_exception(self)  # never hit our own body
	if camera:
		camera.add_child(_interaction_raycast)
	else:
		add_child(_interaction_raycast)

func _setup_collision() -> void:
	# Ensure we have a CollisionShape3D (CapsuleShape3D)
	var col_shape_node = get_node_or_null("CollisionShape3D")
	if not col_shape_node:
		var capsule = CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.0
		var col_shape = CollisionShape3D.new()
		col_shape.shape = capsule
		add_child(col_shape)

func _setup_inventory() -> void:
	# Create inventory if not assigned
	if not inventory:
		inventory = Inventory.new()
		inventory.max_slots = 30
		inventory.max_weight = 50.0

	# Initialize ItemDatabase (singleton)
	ItemDatabase.get_instance()

	# Connect inventory signals
	inventory.inventory_changed.connect(_on_inventory_changed.bind())
	inventory.weight_changed.connect(_on_weight_changed.bind())

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		var is_paused = _game_manager.get_flag("game_paused", false) if _game_manager else false
		_event_bus.emit_signal("game_paused", not is_paused)

	_handle_movement_input(delta)
	_handle_stamina(delta)
	_apply_movement(delta)
	_update_head_bob(delta)
	_update_lean(delta)
	_check_interaction()

func _handle_movement_input(delta: float) -> void:
	var input_dir = Vector3.ZERO
	if Input.is_action_pressed("move_forward"):
		input_dir.z -= 1
	if Input.is_action_pressed("move_back"):
		input_dir.z += 1
	if Input.is_action_pressed("move_left"):
		input_dir.x -= 1
	if Input.is_action_pressed("move_right"):
		input_dir.x += 1

	input_dir = input_dir.normalized() if input_dir.length() > 0 else Vector3.ZERO

	# Determine movement state
	var was_sprinting = _is_sprinting
	var was_crouching = _is_crouching

	_is_crouching = Input.is_action_pressed("crouch")
	_is_sprinting = Input.is_action_pressed("sprint") and not _is_crouching and input_dir.length() > 0 and stamina > 10.0

	# Calculate target speed
	var target_speed = walk_speed
	if _is_sprinting:
		target_speed = sprint_speed
	elif _is_crouching:
		target_speed = crouch_speed

	# Apply stats modifiers
	if player_stats:
		target_speed *= player_stats.get_movement_speed_multiplier()

	_target_velocity = (global_transform.basis * input_dir * target_speed)

	# Jump
	if Input.is_action_just_pressed("jump") and is_on_floor():
		_velocity.y = jump_velocity

	# Crouch/stand height adjustment
	_target_crouch_height()

	# Lean input
	_lean_target = 0.0
	if Input.is_action_pressed("move_left") and not Input.is_action_pressed("move_right"):
		_lean_target = 1.0   # Lean right when moving left (into turn)
	elif Input.is_action_pressed("move_right") and not Input.is_action_pressed("move_left"):
		_lean_target = -1.0  # Lean left when moving right (into turn)

func _target_crouch_height() -> void:
	var target_height = _crouch_height if _is_crouching else _stand_height
	var col_shape_node = get_node_or_null("CollisionShape3D")
	var collision_shape = col_shape_node.shape if col_shape_node else null
	if collision_shape and abs(collision_shape.height - target_height) > 0.01:
		collision_shape.height = lerp(collision_shape.height, target_height, 0.2)
		# Adjust camera height
		if camera:
			var cam_target_y = _original_camera_y * (collision_shape.height / _stand_height)
			camera.position.y = lerp(camera.position.y, cam_target_y, 0.2)

func _handle_stamina(delta: float) -> void:
	if _is_sprinting and _target_velocity.length() > 0.1:
		stamina = max(0.0, stamina - stamina_drain_rate * delta)
		_stamina_regen_timer = 0.0
	else:
		_stamina_regen_timer += delta
		if _stamina_regen_timer >= stamina_regen_delay:
			stamina = min(max_stamina, stamina + stamina_regen_rate * delta)

	stamina_changed.emit(stamina, max_stamina)

	# Force stop sprint if no stamina
	if stamina <= 0.0:
		_is_sprinting = false

func _apply_movement(delta: float) -> void:
	# Gravity
	if not is_on_floor():
		_velocity.y -= gravity * delta
	else:
		_velocity.y = 0.0

	# Horizontal movement with acceleration
	var accel_rate = accel if is_on_floor() else air_accel
	var decel_rate = decel if is_on_floor() else air_decel

	var horizontal_vel = Vector3(_velocity.x, 0, _velocity.z)
	var target_horizontal = _target_velocity

	if target_horizontal.length() > 0.01:
		horizontal_vel = horizontal_vel.lerp(target_horizontal, accel_rate * delta)
	else:
		horizontal_vel = horizontal_vel.lerp(Vector3.ZERO, decel_rate * delta)

	_velocity.x = horizontal_vel.x
	_velocity.z = horizontal_vel.z

	velocity = _velocity
	move_and_slide()

	_is_grounded = is_on_floor()

func _update_head_bob(delta: float) -> void:
	if not camera or velocity.length() < 0.5:
		_head_bob_timer = 0.0
		return

	var speed_mult = head_bob_sprint_mult if _is_sprinting else 1.0
	var bob_speed = head_bob_speed * speed_mult * (velocity.length() / sprint_speed)
	_head_bob_timer += delta * bob_speed

	var bob_y = sin(_head_bob_timer) * head_bob_amount * speed_mult
	var bob_x = sin(_head_bob_timer * 0.5) * head_bob_amount * 0.3 * speed_mult

	camera.position.y = lerp(camera.position.y, _original_camera_y + bob_y, 0.15)
	camera.position.x = lerp(camera.position.x, bob_x, 0.15)

func _update_lean(delta: float) -> void:
	if not camera:
		return

	_current_lean = lerp(_current_lean, _lean_target * lean_amount, lean_speed * delta)
	camera.rotation.z = _current_lean

func _apply_mouse_look(relative: Vector2) -> void:
	rotate_y(-relative.x * mouse_sensitivity)
	if camera:
		var pitch := camera.rotation.x - relative.y * mouse_sensitivity
		var limit := deg_to_rad(max_pitch_degrees)
		camera.rotation.x = clamp(pitch, -limit, limit)

func _check_interaction() -> void:
	if _interaction_raycast == null or camera == null:
		return
	# The ray now rides along with the camera. Before it was a child of the body
	# while being re-aimed from the camera's GLOBAL basis, which applied the yaw
	# twice: it only pointed where the player looked while facing exactly -Z.

	# Visual debug (editor only)
	# if Engine.is_editor_hint(): ...

	var interactable = null
	var prompt = ""

	if _interaction_raycast.is_colliding():
		var collider = _interaction_raycast.get_collider()
		if collider and collider.has_method("get_interaction_prompt"):
			interactable = collider
			prompt = collider.get_interaction_prompt()
		elif collider and collider.get_class() in ["RigidBody3D", "CharacterBody3D", "StaticBody3D"]:
			# Check for IInteractable pattern (has method or script with interface)
			if collider.has_method("interact"):
				interactable = collider
				prompt = collider.get_interaction_prompt() if collider.has_method("get_interaction_prompt") else "[E] Interact"

	if interactable:
		_event_bus.emit_signal("interaction_available", interactable, prompt)
		if Input.is_action_just_pressed("interact"):
			interactable.interact(self)
			interacted.emit(interactable, "use")
	else:
		_event_bus.emit_signal("interaction_unavailable", null)

func _unhandled_input(event: InputEvent) -> void:
	# Mouse look (only while the cursor is captured, i.e. no UI is open)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_mouse_look(event.relative)

	# Terminal toggle
	if event is InputEventKey and event.pressed and event.keycode == KEY_T:
		_event_bus.emit_signal("terminal_command_entered", "toggle", [])

	# Inventory toggle
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		_toggle_inventory()

	# Quick save/load
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_F5:
			_save_system.quick_save()
		elif event.keycode == KEY_F9:
			_save_system.quick_load()

func _on_game_paused(paused: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not paused else Input.MOUSE_MODE_VISIBLE
	get_tree().paused = paused

func _on_game_loaded(slot: int) -> void:
	# Player stats restored by GameManager, just reset physics state
	_velocity = Vector3.ZERO
	stamina = max_stamina

func get_save_data() -> Dictionary:
	return {
		"position": global_position,
		"rotation": global_rotation,
		"stamina": stamina,
		"stats": {
			"health": player_stats.health,
			"hunger": player_stats.hunger,
			"thirst": player_stats.thirst,
			"sleep": player_stats.sleep,
			"stress": player_stats.stress,
			"sanity": player_stats.sanity
		} if player_stats else {}
	}

func apply_save_data(data: Dictionary) -> void:
	if data.has("position"):
		global_position = data["position"]
	if data.has("rotation"):
		global_rotation = data["rotation"]
	if data.has("stamina"):
		stamina = data["stamina"]
	if data.has("stats") and player_stats:
		var s = data["stats"]
		player_stats.health = s.get("health", player_stats.health)
		player_stats.hunger = s.get("hunger", player_stats.hunger)
		player_stats.thirst = s.get("thirst", player_stats.thirst)
		player_stats.sleep = s.get("sleep", player_stats.sleep)
		player_stats.stress = s.get("stress", player_stats.stress)
		player_stats.sanity = s.get("sanity", player_stats.sanity)

# ===== INVENTORY =====
func get_inventory() -> Inventory:
	return inventory

## Used by Inventory.use_item() and ItemPickup: without it, consuming a medkit or
## eating a ration reported "Missing method" and applied no effect.
func get_player_stats() -> PlayerStats:
	return player_stats

func _toggle_inventory() -> void:
	var inv_ui := _get_inventory_ui()
	if inv_ui == null:
		return
	if inv_ui.visible:
		_close_inventory()
	else:
		_open_inventory(inv_ui)

## Returns the inventory screen, creating it on first use. Levels also contain a
## stray Node3D called "InventoryUI": only a Control is accepted here. The old code
## fed that Node3D into _open_inventory(inv_ui: Control) and raised a type error.
func _get_inventory_ui() -> Control:
	if _inventory_ui != null and is_instance_valid(_inventory_ui):
		return _inventory_ui

	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		return null

	for child in scene_root.get_children():
		if child is Control and child.name.begins_with("InventoryUI"):
			_inventory_ui = child
			_inventory_ui.process_mode = Node.PROCESS_MODE_ALWAYS  # input while paused
			return _inventory_ui

	var inv_scene: PackedScene = preload("res://_Scenes/InventoryUI.tscn")
	var instance: Node = inv_scene.instantiate()
	if instance is Control:
		_inventory_ui = instance
		_inventory_ui.name = "InventoryUIScreen"
		_inventory_ui.visible = false
		_inventory_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		scene_root.add_child(_inventory_ui)
	return _inventory_ui

func _open_inventory(inv_ui: Control) -> void:
	if not inventory or inv_ui == null:
		return

	if inv_ui.has_method("set_inventory"):
		inv_ui.call("set_inventory", inventory)
	inv_ui.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

	# Emit signal for other systems
	EventBus.emit_signal("inventory_opened")

func _close_inventory() -> void:
	if _inventory_ui != null and is_instance_valid(_inventory_ui):
		_inventory_ui.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	EventBus.emit_signal("inventory_closed")

func _on_inventory_changed() -> void:
	# Could trigger UI refresh, save dirty flag, etc.
	pass

func _on_weight_changed(current: float, max_w: float) -> void:
	# Could trigger UI warning at high weight
	if current / max_w > 0.9:
		EventBus.show_notification("Inventory nearly full!", 3.0, "warning")