class_name TrRoomBuilder
extends Node3D

## Greybox test room: environment, lights and every collision prop, all built from
## CSG primitives with use_collision = true (no external assets, no materials on disk).
##
## Layout (metres, origin in the middle of the floor):
##   floor 24 x 18, walls 4.5 high, closed ceiling  -> dim room, flashlight matters
##   steps + platform + ramp  -> jump / slope / collision test
##   crates + pillar          -> blocking collision test
##   vent duct at 1.2 m       -> crouch test (standing capsule is 1.8 high)

const FLOOR_SIZE := Vector3(24.0, 0.5, 18.0)
const ROOM_HEIGHT := 4.5
const WALL_THICKNESS := 0.5
## Clearance under the duct: crouch height is 1.0, so 1.2 lets the player through.
const DUCT_CLEARANCE := 1.2

func _ready() -> void:
	_build_environment()
	_build_lights()
	_build_shell()
	_build_steps()
	_build_props()

# ---------------------------------------------------------------- environment
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.46, 0.55)
	env.ambient_light_energy = 0.22
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

func _build_lights() -> void:
	# Weak "moonlight" through the ceiling: keeps the room readable but dim.
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-55.0, -40.0, 0.0)
	sun.light_energy = 0.35
	sun.shadow_enabled = true
	add_child(sun)

	# Two weak fill lights so the greybox does not read as pure black.
	_omni("FillLightA", Vector3(-4.0, 3.6, 4.0), Color(0.75, 0.8, 1.0), 0.9, 12.0)
	_omni("FillLightB", Vector3(5.0, 3.6, -4.0), Color(0.8, 0.85, 0.9), 0.8, 12.0)

func _omni(node_name: String, at: Vector3, color: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = false
	add_child(light)

# --------------------------------------------------------------------- shell
func _build_shell() -> void:
	var half_x: float = FLOOR_SIZE.x * 0.5
	var half_z: float = FLOOR_SIZE.z * 0.5
	var wall_inner_x: float = half_x - WALL_THICKNESS * 0.5
	var wall_inner_z: float = half_z - WALL_THICKNESS * 0.5

	_box("Floor", FLOOR_SIZE, Vector3(0.0, -FLOOR_SIZE.y * 0.5, 0.0), Color(0.22, 0.23, 0.26))
	_box("Ceiling", FLOOR_SIZE, Vector3(0.0, ROOM_HEIGHT + 0.25, 0.0), Color(0.16, 0.17, 0.19))
	_box("WallNorth", Vector3(FLOOR_SIZE.x, ROOM_HEIGHT, WALL_THICKNESS), Vector3(0.0, ROOM_HEIGHT * 0.5, -wall_inner_z), Color(0.42, 0.44, 0.48))
	_box("WallSouth", Vector3(FLOOR_SIZE.x, ROOM_HEIGHT, WALL_THICKNESS), Vector3(0.0, ROOM_HEIGHT * 0.5, wall_inner_z), Color(0.42, 0.44, 0.48))
	_box("WallWest", Vector3(WALL_THICKNESS, ROOM_HEIGHT, FLOOR_SIZE.z), Vector3(-wall_inner_x, ROOM_HEIGHT * 0.5, 0.0), Color(0.38, 0.40, 0.44))
	_box("WallEast", Vector3(WALL_THICKNESS, ROOM_HEIGHT, FLOOR_SIZE.z), Vector3(wall_inner_x, ROOM_HEIGHT * 0.5, 0.0), Color(0.38, 0.40, 0.44))

# --------------------------------------------------------------------- stairs
func _build_steps() -> void:
	var step_color := Color(0.36, 0.38, 0.42)
	# 3 steps of 0.4 m (jump test) leading to a 1.2 m platform in the north-east corner.
	_box("Step1", Vector3(0.9, 0.4, 3.0), Vector3(5.4, 0.2, -6.0), step_color)
	_box("Step2", Vector3(0.9, 0.8, 3.0), Vector3(6.3, 0.4, -6.0), step_color)
	_box("Step3", Vector3(0.9, 1.2, 3.0), Vector3(7.2, 0.6, -6.0), step_color)
	# The platform starts exactly where step 3 ends (7.65 m): no slot to stumble into.
	_box("Platform", Vector3(3.2, 1.2, 3.0), Vector3(9.25, 0.6, -6.0), Color(0.32, 0.35, 0.40))

	# Walkable ramp up to the same platform (slope test), tilted around X so that
	# the far (-Z) end sits at the platform edge.
	var ramp_angle: float = atan2(1.2, 3.0)
	_box("Ramp", Vector3(3.0, 0.3, 3.4), Vector3(9.3, 0.6, -3.0), Color(0.34, 0.33, 0.30), Vector3(rad_to_deg(ramp_angle), 0.0, 0.0))

# ---------------------------------------------------------------------- props
func _build_props() -> void:
	var crate := Color(0.55, 0.42, 0.26)
	_box("Crate1", Vector3(0.9, 0.9, 0.9), Vector3(3.2, 0.45, 3.6), crate)
	_box("Crate2", Vector3(0.9, 0.9, 0.9), Vector3(4.1, 0.45, 3.9), crate)
	_box("Crate3", Vector3(0.9, 0.9, 0.9), Vector3(3.65, 1.35, 3.75), crate.darkened(0.12))
	_box("Crate4", Vector3(1.2, 1.2, 1.2), Vector3(-5.5, 0.6, 1.5), crate.darkened(0.2))
	_box("Pillar", Vector3(0.6, ROOM_HEIGHT, 0.6), Vector3(-6.5, ROOM_HEIGHT * 0.5, -2.0), Color(0.30, 0.31, 0.34))

	# Low duct: passable only while crouching.
	var duct_y: float = DUCT_CLEARANCE + 0.3
	_box("Duct", Vector3(5.0, 0.6, 2.0), Vector3(0.0, duct_y, 6.0), Color(0.46, 0.34, 0.24))
	_box("DuctPostWest", Vector3(0.4, DUCT_CLEARANCE, 2.0), Vector3(-2.3, DUCT_CLEARANCE * 0.5, 6.0), Color(0.36, 0.34, 0.32))
	_box("DuctPostEast", Vector3(0.4, DUCT_CLEARANCE, 2.0), Vector3(2.3, DUCT_CLEARANCE * 0.5, 6.0), Color(0.36, 0.34, 0.32))

# --------------------------------------------------------------------- helper
func _box(node_name: String, size: Vector3, at: Vector3, color: Color, rotation_deg: Vector3 = Vector3.ZERO) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = node_name
	box.size = size
	box.position = at
	box.rotation_degrees = rotation_deg
	# CSG generates the collision shape itself, on layer 1 (world).
	box.use_collision = true
	box.collision_layer = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	box.material = material
	add_child(box)
	return box
