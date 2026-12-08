extends Node3D

## Base Level - Handles environment setup, material creation, and player spawning

@onready var environment: WorldEnvironment = get_node("Environment")
@onready var ground: StaticBody3D = get_node("Ground")
@onready var base_building: Node3D = get_node("BaseBuilding")

var time_of_day: TimeOfDay

func _ready() -> void:
	# Initialize ItemDatabase (singleton)
	preload("res://_Data/Inventory/ItemDatabase.gd").get_instance()

	time_of_day = preload("res://_Scripts/Systems/TimeOfDay.gd").new()

	# Get nested nodes via paths
	var ground_shape: CollisionShape3D = ground.get_node("GroundShape")
	var ground_mesh: MeshInstance3D = ground.get_node("GroundMesh")

	_setup_ground_collision(ground_shape)
	_setup_ground_mesh(ground_mesh)
	_setup_ground_material(ground_mesh)
	_setup_building_materials()
	_apply_time_of_day()

	# Spawn test items
	_spawn_test_items()

	# Spawn player
	_spawn_player()

func _spawn_player() -> void:
	print("BaseLevel: _spawn_player() called")
	var player_script = preload("res://_Scripts/Player/PlayerController.gd")
	print("BaseLevel: player_script = ", player_script)
	if player_script:
		var player = player_script.new()
		print("BaseLevel: player = ", player)
		player.name = "Player"
		player.position = Vector3(0, 2, 0)  # Use local position to avoid "not in tree" warning
		add_child(player)
		print("BaseLevel: player added as child")

		# PlayerController._setup_camera() creates camera if missing
		# PlayerController._setup_collision() creates collision if missing
		# PlayerController._setup_interaction_raycast() creates raycast if missing

		# Set player reference in GameManager
		var gm = get_node("/root/GameManager")
		if gm:
			gm.player_node = player

		# Share ONE PlayerStats instance between the player and GameManager, so item
		# effects (heal/food/water) change the very stats the terminal prints.
		var stats: PlayerStats = gm.player_stats
		if stats == null:
			stats = preload("res://_Scripts/Player/PlayerStats.gd").new()
			gm.player_stats = stats
		player.player_stats = stats

func _setup_ground_collision(ground_shape: CollisionShape3D) -> void:
	if ground_shape:
		var shape = BoxShape3D.new()
		shape.size = Vector3(200, 1, 200)
		ground_shape.shape = shape

func _setup_ground_mesh(ground_mesh: MeshInstance3D) -> void:
	if ground_mesh:
		var mesh = PlaneMesh.new()
		mesh.size = Vector2(200, 200)
		mesh.subdivide_width = 20
		mesh.subdivide_depth = 20
		ground_mesh.mesh = mesh

func _setup_ground_material(ground_mesh: MeshInstance3D) -> void:
	if ground_mesh:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.25, 0.15, 1)
		mat.roughness = 0.9
		ground_mesh.material_override = mat

func _setup_building_materials() -> void:
	if not base_building:
		return

	var wall_mat = StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.12, 0.12, 0.15, 1)
	wall_mat.roughness = 0.7

	var floor_mat = StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.15, 0.15, 0.18, 1)
	floor_mat.roughness = 0.8

	var roof_mat = StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.1, 0.1, 0.12, 1)
	roof_mat.roughness = 0.9

	var table_mat = StandardMaterial3D.new()
	table_mat.albedo_color = Color(0.18, 0.18, 0.2, 1)
	table_mat.roughness = 0.6

	for child in base_building.get_children():
		if child is CSGBox3D:
			match child.name:
				"Floor":
					child.material = floor_mat
				"Wall_Back", "Wall_Left", "Wall_Right", "Wall_Front":
					child.material = wall_mat
				"Roof":
					child.material = roof_mat
				"TerminalTable":
					child.material = table_mat

func _apply_time_of_day() -> void:
	# The WorldEnvironment node in Base.tscn ships with an EMPTY environment slot,
	# so the old guard ("if environment and environment.environment") was never
	# true: the sky, ambient light, fog and tonemap were never applied and the
	# level rendered as an unlit grey void.
	if environment == null or time_of_day == null:
		return
	environment.environment = time_of_day.get_environment()

func _spawn_test_items() -> void:
	var test_items_node = get_node_or_null("TestItems")
	if not test_items_node:
		return

	var item_db = ItemDatabase.get_instance()
	if not item_db:
		return

	# Spawn a few test items around the base
	var test_items = [
		{"item_id": "item_ration_standard", "pos": Vector3(5, 1, 5)},
		{"item_id": "item_water_bottle", "pos": Vector3(6, 1, 5)},
		{"item_id": "item_medkit_basic", "pos": Vector3(7, 1, 5)},
		{"item_id": "comp_electronic", "pos": Vector3(5, 1, 6)},
		{"item_id": "comp_mechanical", "pos": Vector3(6, 1, 6)},
		{"item_id": "item_battery", "pos": Vector3(7, 1, 6)},
		{"item_id": "item_filter", "pos": Vector3(5, 1, 7)},
		{"item_id": "item_antipsychotics", "pos": Vector3(6, 1, 7)},
	]

	for item_info in test_items:
		var item_data: ItemData = item_db.create_item_instance(item_info.item_id)
		if item_data:
			var pickup_scene: PackedScene = preload("res://_Art/_Prefabs/ItemPickup.tscn")
			var pickup: Node3D = pickup_scene.instantiate()
			pickup.item_data = item_data
			test_items_node.add_child(pickup)       # add_first: global_position on
			pickup.global_position = item_info.pos  # a node outside the tree is ignored
