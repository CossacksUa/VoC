extends RigidBody3D
class_name ItemPickup

## World Item Pickup - Physical item in world that can be picked up

@export var item_data: ItemData
@export var pickup_distance: float = 2.0
@export var bob_amount: float = 0.15
@export var bob_speed: float = 1.5
@export var rotation_speed: float = 0.5
@export var auto_pickup: bool = false

# Plain node paths: ItemPickup.tscn has no unique names (%Name) set up, so the
# old "%MeshInstance" references raised "Node not found" and crashed _setup_visuals().
@onready var mesh_instance: MeshInstance3D = $MeshInstance
@onready var interaction_area: Area3D = $InteractionArea
@onready var collision_shape: CollisionShape3D = $InteractionArea/CollisionShape
@onready var label: Label3D = $Label

var _original_y: float = 0.0
var _bob_timer: float = 0.0
var _is_player_near: bool = false

func _ready() -> void:
	_setup_visuals()
	_setup_interaction()

	_original_y = global_position.y
	interaction_area.body_entered.connect(_on_body_entered.bind())
	interaction_area.body_exited.connect(_on_body_exited.bind())

func _setup_visuals() -> void:
	# Create default mesh if none exists
	if not mesh_instance.mesh:
		mesh_instance.mesh = BoxMesh.new()
		mesh_instance.mesh.size = Vector3(0.3, 0.3, 0.3)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.8, 0.6, 0.2, 1)
		mat.roughness = 0.4
		mat.metallic = 0.1
		mesh_instance.material_override = mat

	if item_data:
		# Set mesh from item data
		if item_data.world_scene:
			var instance = item_data.world_scene.instantiate()
			if instance is MeshInstance3D:
				mesh_instance.mesh = instance.mesh
				mesh_instance.material_override = instance.material_override
			else:
				# If it's a scene, add as child
				add_child(instance)
				mesh_instance.queue_free()
				mesh_instance = instance
		elif item_data.preview_mesh:
			var instance = item_data.preview_mesh.instantiate()
			if instance is MeshInstance3D:
				mesh_instance.mesh = instance.mesh

		# Update label
		if label:
			label.text = item_data.display_name
			label.visible = false  # Show only when near

		# Scale the VISUAL, not the body: Jolt rejects non-uniform scale on collision
		# shapes ("a scale of (0.4, 0.6, 0.4) is not supported by Jolt"), so scaling
		# the whole pickup distorted its interaction area.
		var item_scale := Vector3(0.6, 0.6, 0.6)
		match item_data.item_type:
			ItemData.ItemType.FOOD:
				item_scale = Vector3(0.5, 0.5, 0.5)
			ItemData.ItemType.WATER:
				item_scale = Vector3(0.4, 0.6, 0.4)
			ItemData.ItemType.DATA_DISK:
				item_scale = Vector3(0.3, 0.1, 0.3)
		if mesh_instance:
			mesh_instance.scale = item_scale

func _setup_interaction() -> void:
	if not interaction_area:
		interaction_area = Area3D.new()
		interaction_area.name = "InteractionArea"
		interaction_area.collision_layer = 0
		interaction_area.collision_mask = 1
		add_child(interaction_area)

	if collision_shape:
		var sphere = SphereShape3D.new()
		sphere.radius = pickup_distance
		collision_shape.shape = sphere

	interaction_area.monitorable = true
	interaction_area.monitoring = true

func _process(delta: float) -> void:
	# Bobbing animation
	_bob_timer += delta * bob_speed
	var bob_y = sin(_bob_timer) * bob_amount
	global_position.y = _original_y + bob_y

	# Slow rotation
	rotate_y(rotation_speed * delta)

	# Show label when player near
	if label:
		label.visible = _is_player_near
		if _is_player_near:
			# Face camera
			if get_viewport().get_camera_3d():
				label.look_at(get_viewport().get_camera_3d().global_position, Vector3.UP)
				label.rotate_y(PI)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_is_player_near = true
		if item_data == null:
			return
		# "%{name}" is not a valid format string (Godot uses %s / %(name)s):
		# it printed "String formatting error" and no prompt at all.
		var count_text := " x1" if item_data.max_stack > 1 else ""
		EventBus.emit_signal("interaction_available", self, "[E] Pick up %s%s" % [item_data.display_name, count_text])

		if auto_pickup:
			_try_pickup(body)

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_is_player_near = false
		EventBus.emit_signal("interaction_unavailable", self)

func get_interaction_prompt() -> String:
	var count_text = " x1" if item_data.max_stack > 1 else ""
	return "[E] Pick up %s%s" % [item_data.display_name, count_text]

func interact(player: Node3D) -> void:
	_try_pickup(player)

func _try_pickup(player: Node3D) -> void:
	if not item_data:
		return

	var inventory = player.get_inventory() if player.has_method("get_inventory") else null
	if inventory:
		var added = inventory.add_item(item_data, 1)
		if added:
			EventBus.emit_signal("play_sfx", "pickup_item", global_position)
			EventBus.emit_signal("hud_show_notification", "Picked up: %s" % item_data.display_name, 2.0, "info")
			queue_free()
		else:
			EventBus.emit_signal("hud_show_notification", "Inventory full!", 2.0, "error")
	else:
		# Fallback: just add to player stats if consumable
		if player.has_method("get_player_stats"):
			var stats = player.get_player_stats()
			if stats and item_data.is_consumable():
				stats.consume_food(item_data.hunger_restore)
				stats.consume_water(item_data.thirst_restore)
				stats.consume_medicine(item_data.health_restore, item_data.stress_reduce)
				EventBus.emit_signal("play_sfx", "consume_item", global_position)
				queue_free()

func get_save_data() -> Dictionary:
	return {
		"item_id": item_data.item_id if item_data else "",
		"position": global_position,
		"rotation": global_rotation
	}

func spawn_item(data: ItemData, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> ItemPickup:
	# ItemPickup.new() has no MeshInstance/Label children: instance the prefab.
	var scene_root: Node = get_tree().current_scene if is_inside_tree() else null
	if scene_root == null or data == null:
		return null
	var pickup: ItemPickup = (preload("res://_Art/_Prefabs/ItemPickup.tscn") as PackedScene).instantiate()
	pickup.item_data = data
	scene_root.add_child(pickup)   # add first: an out-of-tree node ignores
	pickup.global_position = pos  # global_position / global_rotation
	pickup.global_rotation = rot
	return pickup