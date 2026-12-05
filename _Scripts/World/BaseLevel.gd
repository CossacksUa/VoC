extends Node3D

## Base Level - Handles environment setup and material creation

@onready var ground: StaticBody3D = %Ground
@onready var ground_shape: CollisionShape3D = %GroundShape
@onready var ground_mesh: MeshInstance3D = %GroundMesh
@onready var base_building: Node3D = %BaseBuilding
@onready var environment: WorldEnvironment = %Environment
@onready var time_of_day: TimeOfDay = preload("res://_Scripts/Systems/TimeOfDay.gd").new()

func _ready() -> void:
	_setup_ground_collision()
	_setup_ground_mesh()
	_setup_ground_material()
	_setup_building_materials()
	_apply_time_of_day()

func _setup_ground_collision() -> void:
	if ground_shape:
		var shape = BoxShape3D.new()
		shape.size = Vector3(200, 1, 200)
		ground_shape.shape = shape

func _setup_ground_mesh() -> void:
	if ground_mesh:
		var mesh = PlaneMesh.new()
		mesh.size = Vector2(200, 200)
		mesh.subdivide_width = 20
		mesh.subdivide_depth = 20
		ground_mesh.mesh = mesh

func _setup_ground_material() -> void:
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
	if environment and environment.environment:
		# TimeOfDay.get_environment() returns a new Environment resource
		# Apply it to WorldEnvironment
		var env = time_of_day.get_environment()
		environment.environment = env