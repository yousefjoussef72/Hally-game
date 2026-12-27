extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const ControlsScript = preload("res://scripts/mobile_controls.gd")
const ValveScript = preload("res://scripts/valve.gd")

const PUZZLE_ORDER: Array[String] = ["moon", "eye", "wave"]
const SAVE_PATH := "user://the_still_hour_campaign_save.cfg"
const ZONE_NAMES: Array[String] = [
	"AWAKENING POOL", "YELLOW COMPLEX", "DEAD MALL",
	"ENDLESS HOTEL", "FORGOTTEN SCHOOL", "ARRIVAL TERMINAL"
]
const ZONE_CENTERS: Array[float] = [0.0, -262.0, -309.0, -356.0, -403.0, -450.0]
const MAZE_COLUMNS := 11
const MAZE_ROWS := 13
const MAZE_CELL_SIZE := 14.0
const MAZE_FIRST_ROW_Z := -54.0
const PUZZLE_ORDERS: Dictionary = {
	0: ["moon", "eye", "wave"],
	1: ["yellow_three", "yellow_one", "yellow_two"],
	2: ["mall_four", "mall_two", "mall_three"],
	3: ["207", "913", "404"],
	4: ["bell_two", "bell_four", "bell_one", "bell_three"],
	5: ["north", "empty", "return", "wait"]
}
const PUZZLE_CLUES: Array[String] = [
	"MOON  >  EYE  >  WAVE",
	"THE CARPET KEEPS TIME\nTHREE SHORT / ONE LONG / TWO SHORT",
	"THE CLOSED STORES STILL REMEMBER\nFOUR  —  TWO  —  THREE",
	"ROOM SERVICE\n207  /  913  /  404",
	"THE BELL RINGS\n2  —  4  —  1  —  3",
	"THE LAST ANNOUNCEMENT\nNORTH  /  EMPTY  /  RETURN  /  WAIT"
]

var player: CharacterBody3D
var ui: Control
var gate: StaticBody3D
var gate_open: bool = false
var puzzle_step: int = 0
var valves: Dictionary = {}
var reflection: Node3D
var ambient_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var gate_sfx_player: AudioStreamPlayer
var ending_reached: bool = false
var _status_clock: float = 0.0
var _reflection_origin: Vector3 = Vector3(0, 0, -10.5)
var current_zone: int = 0
var zone_steps: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
var zone_gates: Dictionary = {}
var zone_roots: Dictionary = {}
var zone_props: Dictionary = {}
var memory_found: Dictionary = {}
var memory_texts: Dictionary = {}
var loop_unlocked: bool = false
var ending_kind: String = ""
var watcher: Node3D
var watcher_clock: float = 0.0
var flicker_clock: float = 0.0
var flicker_lights: Array[Light3D] = []
var _tube_batches: Dictionary = {}
var maze_step: int = 0
var maze_solved: bool = false
var maze_gate: StaticBody3D
var maze_solution_path: Array[Vector2i] = []

func _ready() -> void:
	add_to_group("game_controller")
	_setup_input_actions()
	_setup_world_environment()
	_build_architecture()
	_build_player()
	_build_lighting_and_details()
	_build_valves()
	_build_exit()
	_build_first_maze()
	_build_full_campaign()
	_build_campaign_detail_pass()
	_build_memories()
	_build_ui()
	_load_progress()
	_update_zone_visibility()
	_build_watcher()
	_start_ambience()
	_update_zone_ui()
	show_status("9:00 PM     —     Find a way out.", 8.0)
	add_child(load("res://scripts/overhaul.gd").new())

func _process(delta: float) -> void:
	if reflection:
		var t := Time.get_ticks_msec() * 0.001
		reflection.position = _reflection_origin + Vector3(sin(t * 0.24) * 1.4, sin(t * 0.8) * 0.035, 0)
	if player and not get_tree().paused and not ending_reached:
		_update_interaction_hint()
		if bool(player.call("consume_interact")):
			_try_nearest_interactable()
		_update_watcher(delta)
		_update_environment_events(delta)
	if _status_clock > 0.0:
		_status_clock = maxf(0.0, _status_clock - delta)

func _unhandled_input(event: InputEvent) -> void:
	if ending_reached:
		return
	if event.is_action_pressed("pause_game"):
		_toggle_pause()

func _setup_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_forward", KEY_UP)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_back", KEY_DOWN)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_left", KEY_LEFT)
	_add_key_action("move_right", KEY_D)
	_add_key_action("move_right", KEY_RIGHT)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("run", KEY_SHIFT)
	_add_key_action("interact", KEY_E)
	_add_key_action("interact", KEY_ENTER)
	_add_key_action("swim_down", KEY_C)
	_add_key_action("pause_game", KEY_ESCAPE)

func _add_key_action(action_name: String, keycode: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	if not InputMap.action_has_event(action_name, event):
		InputMap.action_add_event(action_name, event)

func _setup_world_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.018, 0.032, 0.047)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.62, 0.65)
	env.ambient_light_energy = 0.48
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.31, 0.48, 0.53)
	env.fog_density = 0.015
	env.fog_sky_affect = 0.24
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.03
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.78
	world.environment = env
	add_child(world)

func _make_material(color: Color, roughness: float = 0.82, metallic: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.55
	return material

func _make_box(box_name: String, box_size: Vector3, box_position: Vector3, material: Material, parent: Node = null, collision: bool = true) -> Node3D:
	# The collision remains a simple box for stable mobile physics; the visible
	# surface is a rounded, bevelled architectural mesh, never a raw BoxMesh.
	var destination: Node = self if parent == null else parent
	var root: Node3D
	if collision:
		root = StaticBody3D.new()
		var collision_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box_size
		collision_node.shape = shape
		root.add_child(collision_node)
	else:
		root = Node3D.new()
	root.name = box_name
	root.position = box_position
	destination.add_child(root)
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = "Mesh"
	var plane_shell := _uses_architecture_plane(box_name, box_size)
	mesh_node.mesh = _make_architecture_plane_mesh(box_size, box_name, box_position) if plane_shell else _make_beveled_box_mesh(box_size)
	mesh_node.set_meta("architectural_size", box_size)
	if plane_shell and material is StandardMaterial3D:
		var plane_material := (material as StandardMaterial3D).duplicate() as StandardMaterial3D
		plane_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh_node.material_override = plane_material
	else:
		mesh_node.material_override = material
	root.add_child(mesh_node)
	return root

func _uses_architecture_plane(box_name: String, box_size: Vector3) -> bool:
	var largest := maxf(box_size.x, maxf(box_size.y, box_size.z))
	var smallest := minf(box_size.x, minf(box_size.y, box_size.z))
	if largest < 10.0 or smallest > 0.8:
		return false
	return box_name.contains("Wall") or box_name.contains("Floor") or box_name.contains("Slab") or box_name.contains("Ceiling") or box_name.contains("Skirting") or box_name.contains("WallBand") or box_name.contains("Cove") or box_name.contains("ConnectorWest") or box_name.contains("ConnectorEast") or box_name.contains("FinalCorridorWest") or box_name.contains("FinalCorridorEast")

func _make_architecture_plane_mesh(box_size: Vector3, box_name: String, box_position: Vector3) -> ArrayMesh:
	var half := box_size * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p0: Vector3
	var p1: Vector3
	var p2: Vector3
	var p3: Vector3
	var normal := Vector3.UP
	if box_size.y <= box_size.x and box_size.y <= box_size.z:
		var plane_y := -half.y if box_name.contains("Ceiling") else half.y
		p0 = Vector3(-half.x, plane_y, -half.z)
		p1 = Vector3(half.x, plane_y, -half.z)
		p2 = Vector3(half.x, plane_y, half.z)
		p3 = Vector3(-half.x, plane_y, half.z)
		normal = Vector3.DOWN if box_name.contains("Ceiling") else Vector3.UP
	elif box_size.x <= box_size.y and box_size.x <= box_size.z:
		p0 = Vector3(0, -half.y, -half.z)
		p1 = Vector3(0, half.y, -half.z)
		p2 = Vector3(0, half.y, half.z)
		p3 = Vector3(0, -half.y, half.z)
		normal = Vector3.RIGHT if box_position.x < 0.0 else Vector3.LEFT
	else:
		p0 = Vector3(-half.x, -half.y, 0)
		p1 = Vector3(half.x, -half.y, 0)
		p2 = Vector3(half.x, half.y, 0)
		p3 = Vector3(-half.x, half.y, 0)
		normal = Vector3.FORWARD if box_name.contains("EntryWall") or box_name.contains("RearWall") else Vector3.BACK
	# Winding is selected to match the face normal so the PBR material shades correctly.
	var vertices := PackedVector3Array()
	if normal == Vector3.UP:
		vertices = PackedVector3Array([p0, p3, p1, p1, p3, p2])
	elif normal == Vector3.DOWN:
		vertices = PackedVector3Array([p0, p1, p3, p1, p2, p3])
	elif normal == Vector3.RIGHT:
		vertices = PackedVector3Array([p0, p1, p2, p0, p2, p3])
	elif normal == Vector3.LEFT:
		vertices = PackedVector3Array([p0, p2, p1, p0, p3, p2])
	elif normal == Vector3.FORWARD:
		vertices = PackedVector3Array([p0, p2, p1, p0, p3, p2])
	else:
		vertices = PackedVector3Array([p0, p1, p2, p0, p2, p3])
	for vertex in vertices:
		surface.set_normal(normal)
		surface.add_vertex(vertex)
	return surface.commit()

func _make_beveled_box_mesh(box_size: Vector3) -> ArrayMesh:
	var half := box_size * 0.5
	var bevel := minf(0.16, minf(half.x, minf(half.y, half.z)) * 0.24)
	bevel = maxf(bevel, 0.001)
	var inner := Vector3(maxf(0.001, half.x - bevel), maxf(0.001, half.y - bevel), maxf(0.001, half.z - bevel))
	var faces: Array[Dictionary] = [
		{"origin":Vector3(half.x, -half.y, -half.z), "u":Vector3(0, box_size.y, 0), "v":Vector3(0, 0, box_size.z), "normal":Vector3.RIGHT},
		{"origin":Vector3(-half.x, -half.y, half.z), "u":Vector3(0, box_size.y, 0), "v":Vector3(0, 0, -box_size.z), "normal":Vector3.LEFT},
		{"origin":Vector3(-half.x, half.y, half.z), "u":Vector3(box_size.x, 0, 0), "v":Vector3(0, 0, -box_size.z), "normal":Vector3.UP},
		{"origin":Vector3(-half.x, -half.y, -half.z), "u":Vector3(box_size.x, 0, 0), "v":Vector3(0, 0, box_size.z), "normal":Vector3.DOWN},
		{"origin":Vector3(-half.x, -half.y, half.z), "u":Vector3(box_size.x, 0, 0), "v":Vector3(0, box_size.y, 0), "normal":Vector3.BACK},
		{"origin":Vector3(half.x, -half.y, -half.z), "u":Vector3(-box_size.x, 0, 0), "v":Vector3(0, box_size.y, 0), "normal":Vector3.FORWARD}
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertex_count := 0
	for face in faces:
		var base_index := vertex_count
		var origin: Vector3 = face["origin"]
		var axis_u: Vector3 = face["u"]
		var axis_v: Vector3 = face["v"]
		var face_normal: Vector3 = face["normal"]
		# Put extra vertices exactly at the start/end of the bevel band so the
		# bevel stays narrow instead of turning half the wall into a slope.
		var u_margin := clampf(bevel / axis_u.length(), 0.001, 0.24)
		var v_margin := clampf(bevel / axis_v.length(), 0.001, 0.24)
		var u_samples: Array[float] = [0.0, u_margin, 0.25, 0.5, 0.75, 1.0 - u_margin, 1.0]
		var v_samples: Array[float] = [0.0, v_margin, 0.25, 0.5, 0.75, 1.0 - v_margin, 1.0]
		for y in range(v_samples.size()):
			for x in range(u_samples.size()):
				var p := origin + axis_u * u_samples[x] + axis_v * v_samples[y]
				var clamped := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
				var delta := p - clamped
				var n := face_normal
				var rounded := p
				if delta.length_squared() > 0.000001:
					n = delta.normalized()
					rounded = clamped + n * bevel
				surface.set_normal(n)
				surface.set_uv(Vector2(u_samples[x], v_samples[y]))
				surface.add_vertex(rounded)
		for y in range(v_samples.size() - 1):
			for x in range(u_samples.size() - 1):
				var a := base_index + y * u_samples.size() + x
				var b := a + 1
				var c := a + u_samples.size()
				var d := c + 1
				# Godot treats clockwise triangles as front-facing.
				surface.add_index(a)
				surface.add_index(c)
				surface.add_index(b)
				surface.add_index(b)
				surface.add_index(c)
				surface.add_index(d)
		vertex_count += u_samples.size() * v_samples.size()
	return surface.commit()

func _make_column(column_name: String, position: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = column_name
	body.position = position
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.48
	shape.height = 6.5
	collision.shape = shape
	collision.position.y = 3.25
	body.add_child(collision)
	var mesh_node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.48
	mesh.bottom_radius = 0.58
	mesh.height = 6.5
	mesh.radial_segments = 16
	mesh_node.mesh = mesh
	mesh_node.position.y = 3.25
	mesh_node.material_override = material
	body.add_child(mesh_node)
	_make_box(column_name + "Cap", Vector3(1.18, 0.22, 1.18), position + Vector3(0, 6.42, 0), material, self, false)

func _build_architecture() -> void:
	var floor_mat := _make_material(Color(0.61, 0.68, 0.65), 0.72)
	var wall_mat := _make_material(Color(0.69, 0.75, 0.71), 0.88)
	var ceiling_mat := _make_material(Color(0.35, 0.43, 0.43), 0.9)
	var trim_mat := _make_material(Color(0.42, 0.55, 0.55), 0.65, 0.08)
	# Five large floor slabs leave two clean, precisely cut pool openings.
	_make_box("RearFloorSlab", Vector3(36.0, 0.5, 10.35), Vector3(0, -0.25, -9.825), floor_mat)
	_make_box("FrontFloorSlab", Vector3(36.0, 0.5, 13.35), Vector3(0, -0.25, 8.325), floor_mat)
	_make_box("WestMiddleSlab", Vector3(7.35, 0.5, 6.25), Vector3(-14.325, -0.25, -1.5), floor_mat)
	_make_box("CenterMiddleSlab", Vector3(8.75, 0.5, 6.25), Vector3(0, -0.25, -1.5), floor_mat)
	_make_box("EastMiddleSlab", Vector3(7.35, 0.5, 6.25), Vector3(14.325, -0.25, -1.5), floor_mat)
	# Room walls and ceiling.
	_make_box("WestWall", Vector3(0.55, 7.0, 30.0), Vector3(-18.0, 3.5, 0), wall_mat)
	_make_box("EastWall", Vector3(0.55, 7.0, 30.0), Vector3(18.0, 3.5, 0), wall_mat)
	_make_box("EntryWall", Vector3(36.0, 7.0, 0.55), Vector3(0, 3.5, 15.0), wall_mat)
	_make_box("BackWallLeft", Vector3(15.4, 7.0, 0.55), Vector3(-10.3, 3.5, -15.0), wall_mat)
	_make_box("BackWallRight", Vector3(15.4, 7.0, 0.55), Vector3(10.3, 3.5, -15.0), wall_mat)
	_make_box("BackWallAboveGate", Vector3(5.2, 2.4, 0.55), Vector3(0, 5.8, -15.0), wall_mat)
	_make_box("Ceiling", Vector3(36.0, 0.35, 30.0), Vector3(0, 7.05, 0), ceiling_mat)
	_make_box("WestPoolFrontRim", Vector3(6.45, 0.18, 0.22), Vector3(-7.5, 0.04, -4.65), trim_mat, self, false)
	_make_box("EastPoolFrontRim", Vector3(6.45, 0.18, 0.22), Vector3(7.5, 0.04, -4.65), trim_mat, self, false)
	_make_box("WestPoolBackRim", Vector3(6.45, 0.18, 0.22), Vector3(-7.5, 0.04, 1.65), trim_mat, self, false)
	_make_box("EastPoolBackRim", Vector3(6.45, 0.18, 0.22), Vector3(7.5, 0.04, 1.65), trim_mat, self, false)
	# Broad, quiet columns create the long sightlines and occlusion of a liminal pool hall.
	for x in [-14.0, -3.0, 3.0, 14.0]:
		for z in [-10.3, 5.0]:
			_make_column("Pillar", Vector3(x, 0, z), wall_mat)
	# Continuous skirting, recessed wall bands and ceiling coves add scale and finish.
	for side_x in [-17.55, 17.55]:
		_make_box("PoolHallSkirting", Vector3(0.12, 0.32, 29.0), Vector3(side_x, 0.18, 0.0), trim_mat, self, false)
		_make_box("PoolHallWallBand", Vector3(0.10, 0.16, 29.0), Vector3(side_x, 3.55, 0.0), trim_mat, self, false)
	for z in [-13.8, -6.0, 5.6, 13.8]:
		_make_box("CeilingCove", Vector3(35.0, 0.12, 0.16), Vector3(0, 6.82, z), trim_mat, self, false)
	# Two recessed pools with real collision at the bottom and side walls.
	_build_pool_basin("WestPool", Vector3(-7.5, 0, -1.5), floor_mat, trim_mat)
	_build_pool_basin("EastPool", Vector3(7.5, 0, -1.5), floor_mat, trim_mat)
	# The locked threshold and the corridor beyond it.
	gate = _make_box("ThresholdGate", Vector3(5.0, 3.8, 0.38), Vector3(0, 1.9, -14.55), trim_mat) as StaticBody3D
	_make_box("CorridorFloor", Vector3(7.0, 0.5, 19.0), Vector3(0, -0.25, -24.0), floor_mat)
	_make_box("CorridorWestWall", Vector3(0.45, 6.5, 19.0), Vector3(-3.5, 3.25, -24.0), wall_mat)
	_make_box("CorridorEastWall", Vector3(0.45, 6.5, 19.0), Vector3(3.5, 3.25, -24.0), wall_mat)
	_make_box("CorridorCeiling", Vector3(7.0, 0.25, 19.0), Vector3(0, 6.5, -24.0), ceiling_mat)
	for z in [-19.5, -25.5, -30.5]:
		_make_box("PassageArchLeft", Vector3(0.28, 6.0, 0.28), Vector3(-3.0, 3.0, z), trim_mat, self, false)
		_make_box("PassageArchRight", Vector3(0.28, 6.0, 0.28), Vector3(3.0, 3.0, z), trim_mat, self, false)
		_make_box("PassageArchTop", Vector3(6.0, 0.28, 0.28), Vector3(0, 5.9, z), trim_mat, self, false)

func _build_pool_basin(pool_name: String, center: Vector3, floor_mat: Material, rim_mat: Material) -> void:
	var x := center.x
	var z := center.z
	_make_box(pool_name + "Bottom", Vector3(6.25, 0.5, 6.25), Vector3(x, -2.45, z), floor_mat)
	_make_box(pool_name + "WallL", Vector3(0.35, 2.25, 6.4), Vector3(x - 3.08, -1.25, z), rim_mat)
	_make_box(pool_name + "WallR", Vector3(0.35, 2.25, 6.4), Vector3(x + 3.08, -1.25, z), rim_mat)
	_make_box(pool_name + "WallFront", Vector3(6.4, 2.25, 0.35), Vector3(x, -1.25, z + 3.08), rim_mat)
	_make_box(pool_name + "WallBack", Vector3(6.4, 2.25, 0.35), Vector3(x, -1.25, z - 3.08), rim_mat)
	var water := MeshInstance3D.new()
	water.name = pool_name + "WaterSurface"
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(5.95, 5.95)
	water.mesh = water_mesh
	water.position = Vector3(x, -0.16, z)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled;
uniform vec4 deep_tone : source_color = vec4(0.035, 0.22, 0.29, 0.82);
uniform vec4 light_tone : source_color = vec4(0.11, 0.42, 0.48, 0.78);
void fragment() {
 float a = sin(UV.x * 31.0 + TIME * 0.62) * 0.5 + 0.5;
 float b = cos(UV.y * 25.0 - TIME * 0.48) * 0.5 + 0.5;
 float ripple = clamp(a * 0.28 + b * 0.24, 0.0, 1.0);
 ALBEDO = mix(deep_tone.rgb, light_tone.rgb, ripple);
 ROUGHNESS = 0.18;
 METALLIC = 0.08;
 ALPHA = 0.84;
}
"""
	var water_material := ShaderMaterial.new()
	water_material.shader = shader
	water.mesh.surface_set_material(0, water_material)
	add_child(water)
	var area := Area3D.new()
	area.name = pool_name + "WaterZone"
	area.position = Vector3(x, -0.82, z)
	area.collision_layer = 0
	area.collision_mask = 1
	var area_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.75, 2.2, 5.75)
	area_shape.shape = box
	area.add_child(area_shape)
	add_child(area)
	area.body_entered.connect(_on_water_body_entered)
	area.body_exited.connect(_on_water_body_exited)
	# A faint ladder-like ledge makes the pool rim readable without a glowing waypoint.
	var underwater_light := OmniLight3D.new()
	underwater_light.position = Vector3(x, -1.55, z)
	underwater_light.light_color = Color(0.18, 0.62, 0.72)
	underwater_light.light_energy = 0.34
	underwater_light.omni_range = 5.2
	underwater_light.shadow_enabled = false
	add_child(underwater_light)
	for step in range(3):
		_make_box(pool_name + "Step", Vector3(0.8, 0.22, 0.42), Vector3(x - 2.42, -0.26 - float(step) * 0.42, z + 2.6 - float(step) * 0.46), rim_mat, self, false)

func _on_water_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("enter_water"):
		body.call("enter_water")
		show_status("The water is warmer than the air.", 3.0)

func _on_water_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("exit_water"):
		body.call("exit_water")

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PlayerScript)
	player.position = Vector3(0, 0.04, 10.5)
	add_child(player)

func _build_lighting_and_details() -> void:
	var lamp_mat := _make_material(Color(0.78, 0.91, 0.87), 0.28, 0.0, Color(0.55, 0.87, 0.81))
	var warm_lamp_mat := _make_material(Color(0.9, 0.72, 0.48), 0.3, 0.0, Color(0.9, 0.46, 0.22))
	for x in [-12.0, 0.0, 12.0]:
		for z in [-10.5, 0.5, 10.5]:
			_make_box("CeilingLight", Vector3(2.4, 0.12, 0.65), Vector3(x, 6.78, z), lamp_mat, self, false)
			var light := OmniLight3D.new()
			light.position = Vector3(x, 6.1, z)
			light.light_color = Color(0.55, 0.78, 0.79)
			light.light_energy = 0.7
			light.omni_range = 11.5
			light.shadow_enabled = false
			add_child(light)
	_make_box("ExitLamp", Vector3(1.5, 0.13, 0.35), Vector3(0, 5.5, -14.15), warm_lamp_mat, self, false)
	var exit_light := OmniLight3D.new()
	exit_light.position = Vector3(0, 4.5, -13.2)
	exit_light.light_color = Color(0.95, 0.55, 0.28)
	exit_light.light_energy = 0.8
	exit_light.omni_range = 7.0
	exit_light.shadow_enabled = false
	add_child(exit_light)
	_add_label("ClockNine", "9:00 PM", Vector3(0, 5.6, 14.52), 82, Color(0.82, 0.91, 0.87))
	_add_label("OrderClue", "THE ORDER OF RETURN\nMOON   >   EYE   >   WAVE", Vector3(0, 2.8, 12.4), 37, Color(0.38, 0.62, 0.62))
	var wall_note := _add_label("WallNote", "PLEASE WAIT\nFOR THE LAST ARRIVAL", Vector3(-15.6, 3.0, -14.65), 27, Color(0.57, 0.68, 0.65))
	wall_note.rotation.y = PI
	# A nearly imperceptible figure beyond the pools. It never attacks in this chapter.
	reflection = Node3D.new()
	reflection.name = "DistantReflection"
	reflection.position = _reflection_origin
	add_child(reflection)
	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.albedo_color = Color(0.045, 0.075, 0.085, 0.42)
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ghost_body := MeshInstance3D.new()
	var ghost_capsule := CapsuleMesh.new()
	ghost_capsule.radius = 0.29
	ghost_capsule.height = 1.9
	ghost_body.mesh = ghost_capsule
	ghost_body.material_override = ghost_mat
	ghost_body.position.y = 1.0
	reflection.add_child(ghost_body)
	var ghost_head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.25
	head_mesh.height = 0.5
	ghost_head.mesh = head_mesh
	ghost_head.material_override = ghost_mat
	ghost_head.position.y = 2.03
	reflection.add_child(ghost_head)
	# An empty bench and a chair that appears to have been left mid-conversation.
	var bench_mat := _make_material(Color(0.22, 0.28, 0.27), 0.9)
	_make_box("BenchSeat", Vector3(2.3, 0.18, 0.55), Vector3(-13.2, 0.72, 7.0), bench_mat)
	_make_box("BenchBack", Vector3(2.3, 0.85, 0.16), Vector3(-13.2, 1.15, 7.24), bench_mat)
	_make_box("BenchLegA", Vector3(0.14, 0.72, 0.14), Vector3(-14.0, 0.35, 7.0), bench_mat)
	_make_box("BenchLegB", Vector3(0.14, 0.72, 0.14), Vector3(-12.4, 0.35, 7.0), bench_mat)

func _add_label(label_name: String, text: String, position: Vector3, font_size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.004
	label.modulate = color
	label.outline_size = 8
	label.outline_modulate = Color(0.012, 0.025, 0.03, 0.92)
	label.position = position
	add_child(label)
	return label

func _build_valves() -> void:
	_create_valve("moon", "MOON", Vector3(-14.0, 0.0, -7.0), Vector3(0.0, 0.0, 0.0))
	_create_valve("eye", "EYE", Vector3(14.0, 0.0, -7.0), Vector3(0.0, PI, 0.0))
	_create_valve("wave", "WAVE", Vector3(-7.5, -0.12, -1.5), Vector3(0.0, 0.0, 0.0))

func _create_valve(valve_id: String, display_name: String, position: Vector3, rotation_value: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Valve_" + valve_id
	root.position = position
	root.rotation = rotation_value
	root.set_script(ValveScript)
	root.set("valve_id", valve_id)
	add_child(root)
	root.add_to_group("interactables")
	var metal := _make_material(Color(0.18, 0.28, 0.29), 0.32, 0.55)
	var inactive := _make_material(Color(0.28, 0.39, 0.39), 0.4, 0.3)
	var active := _make_material(Color(0.2, 0.82, 0.75), 0.25, 0.2, Color(0.1, 0.8, 0.68))
	_make_box("ValveBase", Vector3(0.72, 0.25, 0.72), Vector3(0, 0.12, 0), metal, root, false)
	_make_box("ValveStem", Vector3(0.19, 0.8, 0.19), Vector3(0, 0.58, 0), metal, root, false)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, 1.12, 0)
	root.add_child(wheel)
	root.set("wheel", wheel)
	var ring_node := MeshInstance3D.new()
	ring_node.name = "Ring"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.28
	ring_mesh.outer_radius = 0.39
	ring_mesh.rings = 22
	ring_mesh.ring_segments = 8
	ring_node.mesh = ring_mesh
	ring_node.material_override = inactive
	ring_node.set_meta("inactive_material", inactive)
	ring_node.set_meta("active_material", active)
	wheel.add_child(ring_node)
	var bar_a := MeshInstance3D.new()
	var bar_mesh := CylinderMesh.new()
	bar_mesh.top_radius = 0.055
	bar_mesh.bottom_radius = 0.055
	bar_mesh.height = 0.76
	bar_mesh.radial_segments = 16
	bar_a.mesh = bar_mesh
	bar_a.rotation.z = PI * 0.5
	bar_a.material_override = inactive
	bar_a.set_meta("inactive_material", inactive)
	bar_a.set_meta("active_material", active)
	wheel.add_child(bar_a)
	var bar_b := bar_a.duplicate() as MeshInstance3D
	bar_b.rotation.z = 0.0
	bar_b.set_meta("inactive_material", inactive)
	bar_b.set_meta("active_material", active)
	wheel.add_child(bar_b)
	var label := _add_label("ValveLabel", display_name, position + Vector3(0, 2.0, 0), 34, Color(0.7, 0.82, 0.78))
	label.rotation.y = rotation_value.y
	valves[valve_id] = root

func _build_exit() -> void:
	var area := Area3D.new()
	area.name = "MazeChapterExit"
	area.position = Vector3(0.0, 1.0, MAZE_FIRST_ROW_Z - float(MAZE_ROWS - 1) * MAZE_CELL_SIZE - 11.0)
	area.collision_layer = 0
	area.collision_mask = 1
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(MAZE_CELL_SIZE, 4.0, 2.2)
	shape_node.shape = shape
	area.add_child(shape_node)
	add_child(area)
	area.body_entered.connect(_on_chapter_exit_entered)


func _build_first_maze() -> void:
	# A sprawling 11 x 13-cell labyrinth. Each cell is 14 metres wide.
	# This replaces the short connector with a continuous, explorable maze.
	for node_name in ["CorridorWestWall", "CorridorEastWall", "CorridorCeiling",
			"PassageArchLeft", "PassageArchRight", "PassageArchTop"]:
		for old_node in find_children(node_name, "Node3D", true, false):
			old_node.visible = false
			if old_node is StaticBody3D:
				var old_shape := old_node.get_node_or_null("CollisionShape3D") as CollisionShape3D
				if old_shape:
					old_shape.disabled = true

	var maze_width := float(MAZE_COLUMNS) * MAZE_CELL_SIZE
	var maze_length := float(MAZE_ROWS) * MAZE_CELL_SIZE
	var top_boundary_z := MAZE_FIRST_ROW_Z + MAZE_CELL_SIZE * 0.5
	var bottom_boundary_z := MAZE_FIRST_ROW_Z - float(MAZE_ROWS - 1) * MAZE_CELL_SIZE - MAZE_CELL_SIZE * 0.5
	var maze_center_z := (top_boundary_z + bottom_boundary_z) * 0.5

	var stone := _make_material(Color(0.16, 0.21, 0.24), 0.92, 0.04)
	var edge := _make_material(Color(0.34, 0.43, 0.46), 0.34, 0.72, Color(0.035, 0.075, 0.09))
	var dark_metal := _make_material(Color(0.035, 0.055, 0.065), 0.48, 0.78)
	var amber := _make_material(Color(0.62, 0.31, 0.12), 0.32, 0.18, Color(0.42, 0.12, 0.025))
	var floor_mat := _make_material(Color(0.19, 0.25, 0.28), 0.36, 0.12)

	# One uninterrupted floor surface joins the entrance, every passage and the exit.
	_make_box("MazeGrandFloor", Vector3(maze_width, 0.5, maze_length),
		Vector3(0.0, -0.25, maze_center_z), floor_mat)
	_make_box("MazeEntryApron", Vector3(18.0, 0.5, 15.0),
		Vector3(0.0, -0.25, (top_boundary_z - 32.0) * 0.5), floor_mat)
	_make_box("MazeExitApproach", Vector3(12.0, 0.5, 18.0),
		Vector3(0.0, -0.25, (bottom_boundary_z + ZONE_CENTERS[1] + 15.0) * 0.5), floor_mat)

	# Start with every cell sealed, then carve a continuous depth-first labyrinth.
	var cell_walls: Array = []
	for row in range(MAZE_ROWS):
		var row_data: Array = []
		for col in range(MAZE_COLUMNS):
			row_data.append({"N": true, "E": true, "S": true, "W": true})
		cell_walls.append(row_data)

	var start_cell := Vector2i(int(MAZE_COLUMNS / 2), 0)
	var end_cell := Vector2i(int(MAZE_COLUMNS / 2), MAZE_ROWS - 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	var visited: Dictionary = {start_cell: true}
	var stack: Array[Vector2i] = [start_cell]
	var directions: Array[Dictionary] = [
		{"delta": Vector2i(0, -1), "wall": "N", "opposite": "S"},
		{"delta": Vector2i(1, 0), "wall": "E", "opposite": "W"},
		{"delta": Vector2i(0, 1), "wall": "S", "opposite": "N"},
		{"delta": Vector2i(-1, 0), "wall": "W", "opposite": "E"}
	]
	while not stack.is_empty():
		var current: Vector2i = stack[stack.size() - 1]
		var choices: Array[Dictionary] = []
		for direction in directions:
			var delta: Vector2i = direction["delta"]
			var next_cell := current + delta
			if next_cell.x < 0 or next_cell.x >= MAZE_COLUMNS:
				continue
			if next_cell.y < 0 or next_cell.y >= MAZE_ROWS:
				continue
			if not visited.has(next_cell):
				choices.append({
					"cell": next_cell,
					"wall": String(direction["wall"]),
					"opposite": String(direction["opposite"])
				})
		if choices.is_empty():
			stack.pop_back()
		else:
			var choice: Dictionary = choices[rng.randi_range(0, choices.size() - 1)]
			var next_cell: Vector2i = choice["cell"]
			var current_walls: Dictionary = cell_walls[current.y][current.x]
			current_walls[String(choice["wall"])] = false
			cell_walls[current.y][current.x] = current_walls
			var next_walls: Dictionary = cell_walls[next_cell.y][next_cell.x]
			next_walls[String(choice["opposite"])] = false
			cell_walls[next_cell.y][next_cell.x] = next_walls
			visited[next_cell] = true
			stack.append(next_cell)

	# Cross-links make the route less linear and create loops, backtracking and dead ends.
	for row in range(MAZE_ROWS):
		for col in range(MAZE_COLUMNS):
			if col < MAZE_COLUMNS - 1 and rng.randf() < 0.105:
				_open_maze_edge(cell_walls, Vector2i(col, row), "E")
			if row < MAZE_ROWS - 1 and rng.randf() < 0.105:
				_open_maze_edge(cell_walls, Vector2i(col, row), "S")

	# Break the rhythm with three large 28-metre atria carved into the maze.
	var atrium_starts: Array[Vector2i] = [
		Vector2i(1, 3), Vector2i(7, 6), Vector2i(2, 9)
	]
	for atrium in atrium_starts:
		for dy in range(2):
			for dx in range(2):
				var cell := Vector2i(atrium.x + dx, atrium.y + dy)
				if dx == 0:
					_open_maze_edge(cell_walls, cell, "E")
				if dy == 0:
					_open_maze_edge(cell_walls, cell, "S")
		_open_maze_edge(cell_walls, atrium, "N")

	# The start and the far exit are the only perimeter openings.
	var start_walls: Dictionary = cell_walls[start_cell.y][start_cell.x]
	start_walls["N"] = false
	cell_walls[start_cell.y][start_cell.x] = start_walls
	var end_walls: Dictionary = cell_walls[end_cell.y][end_cell.x]
	end_walls["S"] = false
	cell_walls[end_cell.y][end_cell.x] = end_walls

	# Wall heights vary from 9 to 17 metres. The maze has no low room ceiling:
	# its tall walls, open voids and distant beams make the area feel enormous.
	for row in range(MAZE_ROWS):
		for col in range(MAZE_COLUMNS):
			var cell_position := _maze_cell_position(col, row)
			var walls: Dictionary = cell_walls[row][col]
			var wall_height := 9.2 + float((row * 5 + col * 3) % 5) * 1.35
			var north_height := 17.0 if row == 0 else wall_height
			var west_height := 17.0 if col == 0 else wall_height
			if bool(walls["N"]):
				_create_maze_wall_segment(
					"MazeWall_N_%02d_%02d" % [row, col],
					Vector3(MAZE_CELL_SIZE, north_height, 0.72),
					Vector3(cell_position.x, north_height * 0.5, cell_position.z + MAZE_CELL_SIZE * 0.5),
					stone, edge
				)
			if bool(walls["W"]):
				_create_maze_wall_segment(
					"MazeWall_W_%02d_%02d" % [row, col],
					Vector3(0.72, west_height, MAZE_CELL_SIZE),
					Vector3(cell_position.x - MAZE_CELL_SIZE * 0.5, west_height * 0.5, cell_position.z),
					stone, edge
				)
			if col == MAZE_COLUMNS - 1 and bool(walls["E"]):
				_create_maze_wall_segment(
					"MazeWall_E_%02d" % row,
					Vector3(0.72, 17.0, MAZE_CELL_SIZE),
					Vector3(cell_position.x + MAZE_CELL_SIZE * 0.5, 8.5, cell_position.z),
					stone, edge
				)
			if row == MAZE_ROWS - 1 and bool(walls["S"]):
				_create_maze_wall_segment(
					"MazeWall_S_%02d" % col,
					Vector3(MAZE_CELL_SIZE, 17.0, 0.72),
					Vector3(cell_position.x, 8.5, cell_position.z - MAZE_CELL_SIZE * 0.5),
					stone, edge
				)

	# Oversized service ducts follow the perimeter far above the player's head.
	for side in [-1.0, 1.0]:
		var duct_x := side * (maze_width * 0.5 - 1.8)
		var duct_points := PackedVector3Array([
			Vector3(duct_x, 15.2, top_boundary_z),
			Vector3(duct_x, 15.2, maze_center_z),
			Vector3(duct_x, 15.2, bottom_boundary_z)
		])
		_add_tube_path("MazeOuterServiceDuct", duct_points, 0.38, dark_metal, self)
		for row in range(1, MAZE_ROWS, 3):
			var bracket_cell := _maze_cell_position(0 if side < 0.0 else MAZE_COLUMNS - 1, row)
			_add_tube_path("MazeDuctBracket", PackedVector3Array([
				Vector3(duct_x, 15.2, bracket_cell.z),
				Vector3(duct_x, 9.0, bracket_cell.z)
			]), 0.12, edge, self)

	# Every atrium gets huge structural ribs, pylons, a suspended crown and light.
	for i in range(atrium_starts.size()):
		var atrium_start := atrium_starts[i]
		var corner_a := _maze_cell_position(atrium_start.x, atrium_start.y)
		var corner_b := _maze_cell_position(atrium_start.x + 1, atrium_start.y + 1)
		var atrium_center := (corner_a + corner_b) * 0.5
		var ring_points := PackedVector3Array()
		for point_index in range(49):
			var angle := TAU * float(point_index) / 48.0
			ring_points.append(atrium_center + Vector3(cos(angle) * 11.8, 0.055, sin(angle) * 11.8))
		_add_tube_path("MazeAtriumFloorRing_%02d" % i, ring_points, 0.075, amber if i == 1 else edge, self)
		_add_arch_rib("MazeAtriumVault_%02d" % i, atrium_center, 28.0, 21.0, 0.9, edge, self)
		for side_x in [-1.0, 1.0]:
			for side_z in [-1.0, 1.0]:
				var pillar_position := atrium_center + Vector3(side_x * 12.3, 9.0, side_z * 12.3)
				_make_box("MazeAtriumPylon_%02d" % i, Vector3(1.35, 18.0, 1.35),
					pillar_position, dark_metal, self, false)
				_make_box("MazeAtriumPylonCap", Vector3(1.9, 0.28, 1.9),
					pillar_position + Vector3(0, 9.1, 0), edge, self, false)
		var crown := MeshInstance3D.new()
		crown.name = "MazeAtriumCrown_%02d" % i
		var crown_mesh := TorusMesh.new()
		crown_mesh.inner_radius = 0.24
		crown_mesh.outer_radius = 0.38
		crown_mesh.rings = 36
		crown_mesh.ring_segments = 12
		crown.mesh = crown_mesh
		crown.position = atrium_center + Vector3(0, 17.5, 0)
		crown.scale = Vector3(11.5, 11.5, 11.5)
		crown.material_override = amber if i == 1 else edge
		add_child(crown)
		if i == 1:
			var puddle := MeshInstance3D.new()
			puddle.name = "MazeFloodedAtriumSurface"
			var puddle_mesh := PlaneMesh.new()
			puddle_mesh.size = Vector2(17.5, 17.5)
			puddle_mesh.subdivide_width = 36
			puddle_mesh.subdivide_depth = 36
			puddle.mesh = puddle_mesh
			puddle.position = atrium_center + Vector3(0, 0.035, 0)
			var water_shader := Shader.new()
			water_shader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 1.7 + TIME * 0.5) * 0.018;
	VERTEX.y += cos(VERTEX.z * 2.1 - TIME * 0.42) * 0.016;
}
void fragment() {
	float wave_a = sin(UV.x * 38.0 + TIME * 0.42);
	float wave_b = cos(UV.y * 31.0 - TIME * 0.34);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.018, 0.085, 0.105), vec3(0.12, 0.29, 0.32), 0.25 + fresnel * 0.4 + abs(wave_a * wave_b) * 0.08);
	ROUGHNESS = 0.08;
	METALLIC = 0.28;
	ALPHA = 0.62;
}
"""
			var puddle_material := ShaderMaterial.new()
			puddle_material.shader = water_shader
			puddle.material_override = puddle_material
			add_child(puddle)
		var practical := OmniLight3D.new()
		practical.name = "MazeAtriumLight_%02d" % i
		practical.position = atrium_center + Vector3(0, 15.4, 0)
		practical.light_color = Color(0.62, 0.77, 0.83) if i != 1 else Color(0.9, 0.48, 0.24)
		practical.light_energy = 1.0 if i == 0 else 0.72
		practical.omni_range = 30.0
		practical.shadow_enabled = false
		add_child(practical)
		var atrium_names: Array[String] = ["THE SILENT ROTUNDA", "THE FLOODED CROSSING", "THE EMPTY HANGAR"]
		_add_label("MazeAtriumName_%02d" % i, atrium_names[i],
			atrium_center + Vector3(0, 6.0, 0), 28,
			Color(0.72, 0.82, 0.85) if i != 1 else Color(0.92, 0.68, 0.46))

	# Sparse fixtures disappear into the huge overhead void between the atria.
	for row in range(1, MAZE_ROWS, 2):
		var target_col := (row * 3 + 2) % MAZE_COLUMNS
		var lamp_position := _maze_cell_position(target_col, row)
		var lamp_mesh := BoxMesh.new()
		lamp_mesh.size = Vector3(2.4, 0.12, 0.42)
		var lamp := MeshInstance3D.new()
		lamp.name = "MazeCeilingFixture_%02d" % row
		lamp.mesh = lamp_mesh
		lamp.position = lamp_position + Vector3(0, 8.8, 0)
		lamp.material_override = amber if row in [3, 7, 11] else edge
		add_child(lamp)
		if row in [3, 7, 11]:
			var light := OmniLight3D.new()
			light.position = lamp_position + Vector3(0, 8.2, 0)
			light.light_color = Color(0.85, 0.45, 0.22)
			light.light_energy = 0.3
			light.omni_range = 10.0
			light.shadow_enabled = false
			add_child(light)

	# Solve the graph first, then put the three relays far apart along that path.
	maze_solution_path = _find_maze_solution(cell_walls, start_cell, end_cell)
	if maze_solution_path.size() < 12:
		push_warning("Maze solution path is unexpectedly short.")
	var path_size := maze_solution_path.size()
	var first_index := clampi(int(path_size * 0.22), 1, path_size - 3)
	var second_index := clampi(int(path_size * 0.52), first_index + 2, path_size - 2)
	var third_index := clampi(int(path_size * 0.82), second_index + 2, path_size - 1)
	var station_indices: Array[int] = [first_index, second_index, third_index]
	var station_ids: Array[String] = ["echo", "tide", "still"]
	var station_labels: Array[String] = ["RELAY 01", "RELAY 02", "RELAY 03"]
	var station_clues: Array[String] = [
		"THE FIRST VOICE HAS NO MOUTH",
		"THE CURRENT MOVES WITHOUT WATER",
		"STILLNESS IS THE LAST SIGNAL"
	]
	for station in range(3):
		var path_cell: Vector2i = maze_solution_path[station_indices[station]]
		var station_position := _maze_cell_position(path_cell.x, path_cell.y)
		_create_maze_switch(station_ids[station], station_labels[station], station_position, edge)
		_add_label("MazeRelayClue_%02d" % station, station_clues[station],
			station_position + Vector3(0, 3.25, -3.0), 18, Color(0.78, 0.82, 0.78))
		var plinth := _make_box("MazeRelayPlinth_%02d" % station,
			Vector3(1.7, 0.24, 1.7), station_position + Vector3(2.5, 0.12, 0.0),
			dark_metal, self, false)
		plinth.rotation.y = deg_to_rad(45.0)
		_make_box("MazeRelayPlinthLight_%02d" % station,
			Vector3(1.3, 0.055, 1.3), station_position + Vector3(2.5, 0.27, 0.0),
			amber if station == 2 else edge, self, false)

	# A monumental exit door closes the far edge of the labyrinth.
	maze_gate = _make_box("MazeExitGate", Vector3(13.6, 5.6, 0.7),
		Vector3(0.0, 2.8, bottom_boundary_z), stone) as StaticBody3D
	_add_label("MazeExitLabel", "THE WAY OUT IS NEVER THE WAY BACK",
		Vector3(0.0, 6.8, bottom_boundary_z + 0.8), 24, Color(0.72, 0.80, 0.84))
	_add_label("MazeWarning", "THE DISTANCE BETWEEN TWO LIGHTS IS NOT EMPTY",
		Vector3(-maze_width * 0.5 + 3.0, 4.2, maze_center_z), 18, Color(0.76, 0.54, 0.40))

func _maze_cell_position(col: int, row: int) -> Vector3:
	var x := (float(col) - float(MAZE_COLUMNS - 1) * 0.5) * MAZE_CELL_SIZE
	var z := MAZE_FIRST_ROW_Z - float(row) * MAZE_CELL_SIZE
	return Vector3(x, 0.0, z)

func _open_maze_edge(cell_walls: Array, cell: Vector2i, direction: String) -> void:
	var delta := Vector2i.ZERO
	var opposite := ""
	match direction:
		"N":
			delta = Vector2i(0, -1)
			opposite = "S"
		"E":
			delta = Vector2i(1, 0)
			opposite = "W"
		"S":
			delta = Vector2i(0, 1)
			opposite = "N"
		"W":
			delta = Vector2i(-1, 0)
			opposite = "E"
		_:
			return
	var next_cell := cell + delta
	if next_cell.x < 0 or next_cell.x >= MAZE_COLUMNS or next_cell.y < 0 or next_cell.y >= MAZE_ROWS:
		return
	var current_walls: Dictionary = cell_walls[cell.y][cell.x]
	current_walls[direction] = false
	cell_walls[cell.y][cell.x] = current_walls
	var next_walls: Dictionary = cell_walls[next_cell.y][next_cell.x]
	next_walls[opposite] = false
	cell_walls[next_cell.y][next_cell.x] = next_walls

func _find_maze_solution(cell_walls: Array, start_cell: Vector2i, end_cell: Vector2i) -> Array[Vector2i]:
	var directions: Array[Dictionary] = [
		{"delta": Vector2i(0, -1), "wall": "N"},
		{"delta": Vector2i(1, 0), "wall": "E"},
		{"delta": Vector2i(0, 1), "wall": "S"},
		{"delta": Vector2i(-1, 0), "wall": "W"}
	]
	var queue: Array[Vector2i] = [start_cell]
	var parents: Dictionary = {start_cell: Vector2i(-1, -1)}
	var cursor := 0
	while cursor < queue.size():
		var current: Vector2i = queue[cursor]
		cursor += 1
		if current == end_cell:
			break
		var walls: Dictionary = cell_walls[current.y][current.x]
		for direction in directions:
			if bool(walls[String(direction["wall"])]):
				continue
			var next_cell: Vector2i = current + Vector2i(direction["delta"])
			if next_cell.x < 0 or next_cell.x >= MAZE_COLUMNS or next_cell.y < 0 or next_cell.y >= MAZE_ROWS:
				continue
			if not parents.has(next_cell):
				parents[next_cell] = current
				queue.append(next_cell)
	var result: Array[Vector2i] = []
	var origin := Vector2i(-1, -1)
	if not parents.has(end_cell):
		return result
	var route_cell: Vector2i = end_cell
	while route_cell != origin:
		result.push_front(route_cell)
		route_cell = parents[route_cell]
	return result

func _create_maze_wall_segment(node_name: String, size: Vector3, position: Vector3,
		stone: Material, trim: Material) -> void:
	_make_box(node_name, size, position, stone, self, true)
	var cap_size := Vector3(
		size.x + (0.12 if size.x > size.z else 0.0),
		0.16,
		size.z + (0.12 if size.z >= size.x else 0.0)
	)
	_make_box(node_name + "_Crown", cap_size,
		position + Vector3(0.0, size.y * 0.5, 0.0), trim, self, false)
	_make_box(node_name + "_Foot", Vector3(size.x, 0.16, size.z),
		position - Vector3(0.0, size.y * 0.5 - 0.08, 0.0), trim, self, false)


func _create_maze_switch(switch_id: String, label_text: String, position: Vector3, metal: Material) -> void:
	var root := Node3D.new()
	root.name = "MazeSwitch_" + switch_id
	root.position = position
	root.set_script(load("res://scripts/maze_switch.gd"))
	root.set("switch_id", switch_id)
	root.add_to_group("interactables")
	add_child(root)
	_make_box("SwitchHousing", Vector3(0.72, 1.05, 0.22), Vector3(position.x, 1.1, position.z), metal, self, false)
	var plate := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.19
	mesh.bottom_radius = 0.19
	mesh.height = 0.09
	mesh.radial_segments = 20
	plate.mesh = mesh
	plate.rotation.x = PI * 0.5
	plate.position = Vector3(position.x, 1.18, position.z - 0.16)
	plate.material_override = _make_material(Color(0.62, 0.43, 0.22), 0.36, 0.25)
	add_child(plate)
	_add_label("SwitchLabel_" + switch_id, label_text, position + Vector3(0, 1.85, 0), 19, Color(0.78, 0.82, 0.76))

func try_maze_switch(switch_id: String) -> void:
	if maze_solved or not gate_open:
		return
	var sequence: Array[String] = ["echo", "tide", "still"]
	if maze_step < sequence.size() and switch_id == sequence[maze_step]:
		maze_step += 1
		if sfx_player:
			sfx_player.play()
		show_status("A relay answers from somewhere behind the wall.", 2.8)
		if maze_step == sequence.size():
			maze_solved = true
			if gate_sfx_player:
				gate_sfx_player.play()
			if maze_gate:
				var tween := create_tween()
				tween.set_trans(Tween.TRANS_SINE)
				tween.set_ease(Tween.EASE_IN_OUT)
				tween.tween_property(maze_gate, "position:y", 10.5, 3.2)
				tween.tween_callback(func() -> void:
					if is_instance_valid(maze_gate):
						maze_gate.visible = false
						var collision := maze_gate.get_node_or_null("CollisionShape3D") as CollisionShape3D
						if collision:
							collision.disabled = true
				)
			show_status("The maze remembers your order. The exit is open.", 5.0)
	else:
		maze_step = 0
		show_status("The relay resets. The three phrases describe a sequence.", 3.2)

func _build_full_campaign() -> void:
	for zone_index in range(1, ZONE_NAMES.size()):
		_build_campaign_zone(zone_index)
	for zone_index in range(1, ZONE_NAMES.size() - 1):
		_build_connector(zone_index)
	_build_final_exits()

func _build_campaign_zone(zone_index: int) -> void:
	var zone_root := Node3D.new()
	zone_root.name = "ZoneRoot_%d_%s" % [zone_index, ZONE_NAMES[zone_index].replace(" ", "_")]
	add_child(zone_root)
	var first_new_child := get_child_count()
	var center_z: float = ZONE_CENTERS[zone_index]
	var floor_mat: StandardMaterial3D
	var wall_mat: StandardMaterial3D
	var trim_mat: StandardMaterial3D
	var ceiling_mat: StandardMaterial3D
	match zone_index:
		1:
			floor_mat = _make_material(Color(0.62, 0.55, 0.36), 0.94)
			wall_mat = _make_material(Color(0.78, 0.70, 0.43), 0.9)
			trim_mat = _make_material(Color(0.55, 0.48, 0.28), 0.8)
			ceiling_mat = _make_material(Color(0.43, 0.43, 0.31), 0.95)
		2:
			floor_mat = _make_material(Color(0.35, 0.39, 0.40), 0.78)
			wall_mat = _make_material(Color(0.57, 0.61, 0.60), 0.9)
			trim_mat = _make_material(Color(0.21, 0.27, 0.29), 0.55, 0.12)
			ceiling_mat = _make_material(Color(0.29, 0.34, 0.36), 0.92)
		3:
			floor_mat = _make_material(Color(0.28, 0.23, 0.24), 0.78)
			wall_mat = _make_material(Color(0.48, 0.39, 0.40), 0.88)
			trim_mat = _make_material(Color(0.20, 0.16, 0.19), 0.5, 0.16)
			ceiling_mat = _make_material(Color(0.29, 0.25, 0.27), 0.92)
		4:
			floor_mat = _make_material(Color(0.37, 0.43, 0.39), 0.9)
			wall_mat = _make_material(Color(0.68, 0.69, 0.59), 0.9)
			trim_mat = _make_material(Color(0.22, 0.31, 0.28), 0.76)
			ceiling_mat = _make_material(Color(0.43, 0.46, 0.40), 0.94)
		_:
			floor_mat = _make_material(Color(0.52, 0.59, 0.61), 0.68)
			wall_mat = _make_material(Color(0.72, 0.79, 0.79), 0.84)
			trim_mat = _make_material(Color(0.24, 0.37, 0.42), 0.45, 0.18)
			ceiling_mat = _make_material(Color(0.38, 0.49, 0.52), 0.92)
	_make_box("ZoneFloor_%d" % zone_index, Vector3(36.0, 0.5, 30.0), Vector3(0, -0.25, center_z), floor_mat)
	_make_box("ZoneCeiling_%d" % zone_index, Vector3(36.0, 0.32, 30.0), Vector3(0, 7.05, center_z), ceiling_mat)
	_make_box("ZoneWestWall_%d" % zone_index, Vector3(0.55, 7.0, 30.0), Vector3(-18.0, 3.5, center_z), wall_mat)
	_make_box("ZoneEastWall_%d" % zone_index, Vector3(0.55, 7.0, 30.0), Vector3(18.0, 3.5, center_z), wall_mat)
	# Both ends are built as split walls so the passages remain physically connected.
	for side_x in [-10.0, 10.0]:
		_make_box("ZoneRearWall_%d" % zone_index, Vector3(16.0, 7.0, 0.55), Vector3(side_x, 3.5, center_z + 15.0), wall_mat)
		_make_box("ZoneFrontWall_%d" % zone_index, Vector3(16.0, 7.0, 0.55), Vector3(side_x, 3.5, center_z - 15.0), wall_mat)
	_make_box("ZoneRearLintel_%d" % zone_index, Vector3(5.0, 2.5, 0.55), Vector3(0, 5.75, center_z + 15.0), wall_mat)
	_make_box("ZoneFrontLintel_%d" % zone_index, Vector3(5.0, 2.5, 0.55), Vector3(0, 5.75, center_z - 15.0), wall_mat)
	for x in [-14.0, -5.0, 5.0, 14.0]:
		for z_offset in [-9.5, 7.5]:
			_make_column("ZonePillar_%d" % zone_index, Vector3(x, 0, center_z + z_offset), wall_mat)
	# Repeating lights, deliberately subdued to keep sightlines uncertain.
	for x in [-12.0, 0.0, 12.0]:
		for z_offset in [-10.0, 10.0]:
			_make_box("ZoneLightPanel", Vector3(2.1, 0.10, 0.62), Vector3(x, 6.78, center_z + z_offset), trim_mat, self, false)
			var light := OmniLight3D.new()
			light.position = Vector3(x, 6.15, center_z + z_offset)
			light.light_color = _zone_light_color(zone_index)
			light.light_energy = 0.62 if zone_index != 3 else 0.43
			light.omni_range = 11.0
			light.shadow_enabled = false
			add_child(light)
			if zone_index == 1 or zone_index == 3:
				flicker_lights.append(light)
	_add_label("ZoneTitle_%d" % zone_index, ZONE_NAMES[zone_index], Vector3(0, 5.6, center_z + 14.52), 56, Color(0.82, 0.89, 0.84))
	_add_label("ZoneClue_%d" % zone_index, PUZZLE_CLUES[zone_index], Vector3(0, 2.55, center_z + 13.95), 25, Color(0.66, 0.77, 0.69))
	_build_zone_theme(zone_index, center_z, wall_mat, trim_mat)
	_build_zone_gate(zone_index, center_z, trim_mat)
	_build_zone_puzzle(zone_index, center_z, trim_mat)
	if zone_index < ZONE_NAMES.size() - 1:
		_add_zone_transition(zone_index, zone_index + 1, Vector3(0, 1.0, center_z - 31.5))
	while get_child_count() > first_new_child:
		var built_child := get_child(first_new_child)
		remove_child(built_child)
		zone_root.add_child(built_child)
	zone_roots[zone_index] = zone_root

func _update_zone_visibility() -> void:
	for zone_key in zone_roots.keys():
		var index := int(zone_key)
		var root := zone_roots[zone_key] as Node3D
		root.visible = absi(index - current_zone) <= 1

func _zone_light_color(zone_index: int) -> Color:
	match zone_index:
		1: return Color(0.92, 0.79, 0.48)
		2: return Color(0.65, 0.79, 0.82)
		3: return Color(0.83, 0.61, 0.54)
		4: return Color(0.74, 0.83, 0.71)
		_: return Color(0.52, 0.78, 0.86)

func _build_zone_theme(zone_index: int, center_z: float, wall_mat: Material, trim_mat: Material) -> void:
	match zone_index:
		1:
			for x in [-13.0, -8.0, 8.0, 13.0]:
				for z_offset in [-8.0, 0.0, 8.0]:
					_make_box("YellowPartition", Vector3(0.18, 3.8, 3.2), Vector3(x, 1.9, center_z + z_offset), trim_mat)
			_add_label("YellowSign", "NO EXIT  /  PLEASE CONTINUE", Vector3(0, 4.1, center_z - 5.0), 30, Color(0.86, 0.78, 0.49))
		2:
			for x in [-14.5, 14.5]:
				for z_offset in [-9.0, -2.0, 5.0]:
					_make_box("MallShopFrame", Vector3(0.35, 3.7, 4.6), Vector3(x, 1.85, center_z + z_offset), trim_mat)
					_make_box("MallCounter", Vector3(3.0, 0.85, 1.0), Vector3(x * 0.78, 0.43, center_z + z_offset), wall_mat)
			_add_label("MallSign", "CLOSED", Vector3(-14.25, 4.3, center_z - 8.2), 34, Color(0.72, 0.82, 0.81))
		3:
			for z_offset in [-10.0, -4.0, 2.0, 8.0]:
				for x in [-16.8, 16.8]:
					_make_box("HotelDoorFrame", Vector3(0.24, 3.2, 2.4), Vector3(x, 1.6, center_z + z_offset), trim_mat, self, false)
			_add_label("HotelRoomNumbers", "207       913       404", Vector3(0, 3.8, center_z + 8.7), 34, Color(0.88, 0.72, 0.63))
		4:
			_make_box("SchoolBlackboard", Vector3(9.0, 2.6, 0.22), Vector3(0, 3.2, center_z - 13.8), trim_mat, self, false)
			_add_label("SchoolBellClue", "2     4     1     3", Vector3(0, 3.5, center_z - 13.62), 46, Color(0.78, 0.85, 0.72))
			for row in range(2):
				for col in range(4):
					var desk_pos := Vector3(-10.0 + float(col) * 6.6, 0.0, center_z + 1.0 + float(row) * 6.2)
					_make_box("SchoolDeskTop", Vector3(2.3, 0.16, 1.2), desk_pos + Vector3(0, 1.0, 0), trim_mat)
					_make_box("SchoolDeskLeg", Vector3(0.16, 0.95, 0.16), desk_pos + Vector3(-0.85, 0.47, 0), wall_mat)
					_make_box("SchoolDeskLeg", Vector3(0.16, 0.95, 0.16), desk_pos + Vector3(0.85, 0.47, 0), wall_mat)
		5:
			_make_box("TerminalBoard", Vector3(13.0, 3.0, 0.22), Vector3(0, 4.5, center_z + 13.8), trim_mat, self, false)
			_add_label("TerminalBoardText", "ARRIVALS  /  9:00 PM  /  DELAYED", Vector3(0, 4.55, center_z + 13.62), 34, Color(0.66, 0.89, 0.9))
			for x in [-13.0, 13.0]:
				_make_column("TerminalColumn", Vector3(x, 0, center_z), wall_mat)

func _build_zone_gate(zone_index: int, center_z: float, material: Material) -> void:
	var gate_node := _make_box("Gate_%d" % zone_index, Vector3(5.0, 3.8, 0.38), Vector3(0, 1.9, center_z - 14.55), material) as StaticBody3D
	zone_gates[zone_index] = gate_node
	_add_label("GateLabel_%d" % zone_index, "WAITING FOR ARRIVAL", Vector3(0, 4.35, center_z - 13.95), 24, Color(0.72, 0.81, 0.78))

func _build_zone_puzzle(zone_index: int, center_z: float, metal: Material) -> void:
	var orders: Array = PUZZLE_ORDERS[zone_index]
	var nodes: Array = []
	for i in range(orders.size()):
		var x := -10.0 + float(i) * (20.0 / maxf(1.0, float(orders.size() - 1)))
		var prop := Node3D.new()
		prop.name = "Puzzle_%d_%s" % [zone_index, String(orders[i])]
		prop.position = Vector3(x, 0.0, center_z - 5.0)
		prop.set_script(load("res://scripts/prop.gd"))
		prop.set("object_id", String(orders[i]))
		prop.set("display_name", _puzzle_display_name(zone_index, String(orders[i])))
		prop.set("object_kind", "puzzle")
		prop.set("zone_index", zone_index)
		add_child(prop)
		prop.add_to_group("interactables")
		var base := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.62
		cylinder.bottom_radius = 0.72
		cylinder.height = 0.32
		base.mesh = cylinder
		base.material_override = metal
		base.position.y = 0.16
		prop.add_child(base)
		var stem := MeshInstance3D.new()
		var stem_mesh := CylinderMesh.new()
		stem_mesh.top_radius = 0.085
		stem_mesh.bottom_radius = 0.12
		stem_mesh.height = 0.75
		stem_mesh.radial_segments = 20
		stem.mesh = stem_mesh
		stem.material_override = metal
		stem.position.y = 0.65
		prop.add_child(stem)
		var button := MeshInstance3D.new()
		var button_mesh := SphereMesh.new()
		button_mesh.radius = 0.32
		button_mesh.height = 0.64
		button.mesh = button_mesh
		button.position.y = 1.2
		button.material_override = _make_material(_puzzle_color(zone_index, i), 0.28, 0.1, _puzzle_color(zone_index, i) * 0.6)
		prop.add_child(button)
		var label := _add_label("PuzzleLabel", _puzzle_display_name(zone_index, String(orders[i])), Vector3(x, 2.0, center_z - 5.0), 27, Color(0.82, 0.88, 0.84))
		nodes.append(prop)
	zone_props[zone_index] = nodes

func _puzzle_display_name(zone_index: int, object_id: String) -> String:
	if zone_index == 1:
		return "MARK " + object_id.get_slice("_", 1).to_upper()
	if zone_index == 2:
		return "STORE " + object_id.get_slice("_", 1).to_upper()
	if zone_index == 3:
		return "ROOM " + object_id
	if zone_index == 4:
		return object_id.replace("bell_", "BELL ").to_upper()
	return object_id.to_upper()

func _puzzle_color(zone_index: int, index: int) -> Color:
	var palettes: Array = [
		[Color(0.88, 0.73, 0.39), Color(0.39, 0.63, 0.78), Color(0.75, 0.82, 0.79)],
		[Color(0.78, 0.68, 0.49), Color(0.58, 0.73, 0.78), Color(0.72, 0.76, 0.66)],
		[Color(0.68, 0.38, 0.33), Color(0.69, 0.58, 0.52), Color(0.45, 0.58, 0.59), Color(0.76, 0.74, 0.67)]
	]
	return palettes[posmod(zone_index, palettes.size())][posmod(index, palettes[posmod(zone_index, palettes.size())].size())]

func _build_connector(zone_index: int) -> void:
	var center_z := ZONE_CENTERS[zone_index]
	var connector_center := center_z - 23.5
	var neutral := _make_material(Color(0.36, 0.44, 0.45), 0.88)
	_make_box("ConnectorFloor_%d" % zone_index, Vector3(7.0, 0.5, 17.0), Vector3(0, -0.25, connector_center), neutral)
	_make_box("ConnectorWest_%d" % zone_index, Vector3(0.45, 6.5, 17.0), Vector3(-3.5, 3.25, connector_center), neutral)
	_make_box("ConnectorEast_%d" % zone_index, Vector3(0.45, 6.5, 17.0), Vector3(3.5, 3.25, connector_center), neutral)
	_make_box("ConnectorCeiling_%d" % zone_index, Vector3(7.0, 0.25, 17.0), Vector3(0, 6.5, connector_center), neutral)
	for offset in [-5.0, 0.0, 5.0]:
		_make_box("ConnectorLight", Vector3(1.9, 0.08, 0.45), Vector3(0, 6.3, connector_center + offset), neutral, self, false)
		var light := OmniLight3D.new()
		light.position = Vector3(0, 5.7, connector_center + offset)
		light.light_color = Color(0.56, 0.72, 0.73)
		light.light_energy = 0.28
		light.omni_range = 6.0
		light.shadow_enabled = false
		add_child(light)

func _add_zone_transition(from_zone: int, to_zone: int, position: Vector3) -> void:
	var area := Area3D.new()
	area.name = "ZoneTransition_%d_%d" % [from_zone, to_zone]
	area.position = position
	area.collision_layer = 0
	area.collision_mask = 1
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.0, 3.0, 1.5)
	shape_node.shape = shape
	area.add_child(shape_node)
	add_child(area)
	area.body_entered.connect(_on_zone_transition_entered.bind(to_zone))

func _on_zone_transition_entered(body: Node3D, to_zone: int) -> void:
	if not body.is_in_group("player") or to_zone <= current_zone:
		return
	current_zone = clampi(to_zone, 0, ZONE_NAMES.size() - 1)
	_update_zone_visibility()
	_save_progress()
	_update_zone_ui()
	show_status(ZONE_NAMES[current_zone] + "\nThe hour remains 9:00 PM.", 5.0)
	if watcher and current_zone >= 1:
		if current_zone == 1:
			watcher.global_position = player.global_position + Vector3(0, 0, 12.0)
		watcher.visible = true

# -----------------------------------------------------------------------------
# PRODUCTION ART PASS 3.2
# Replaces the block-only visual language with curved architectural ribs,
# tubular services, layered fixtures, practical props and zone-specific dressing.
# Decorative geometry is intentionally separate from collision geometry.
# -----------------------------------------------------------------------------

func _make_tube_mesh(points: PackedVector3Array, radius: float, radial_segments: int = 8) -> ArrayMesh:
	var result := ArrayMesh.new()
	if points.size() < 2 or radius <= 0.0:
		return result
	var rings: Array[PackedVector3Array] = []
	for i in range(points.size()):
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == points.size() - 1:
			tangent = (points[i] - points[i - 1]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()
		var reference := Vector3.UP
		if absf(tangent.dot(reference)) > 0.92:
			reference = Vector3.FORWARD
		var side := tangent.cross(reference).normalized()
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		var up := side.cross(tangent).normalized()
		var ring := PackedVector3Array()
		for j in range(radial_segments):
			var angle := TAU * float(j) / float(radial_segments)
			var radial := side * cos(angle) + up * sin(angle)
			ring.append(points[i] + radial * radius)
		rings.append(ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(rings.size() - 1):
		for j in range(radial_segments):
			var next_j := (j + 1) % radial_segments
			var p00: Vector3 = rings[i][j]
			var p10: Vector3 = rings[i][next_j]
			var p01: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][next_j]
			var n00 := (p00 - points[i]).normalized()
			var n10 := (p10 - points[i]).normalized()
			var n01 := (p01 - points[i + 1]).normalized()
			var n11 := (p11 - points[i + 1]).normalized()
			surface.set_normal(n00)
			surface.add_vertex(p00)
			surface.set_normal(n10)
			surface.add_vertex(p10)
			surface.set_normal(n01)
			surface.add_vertex(p01)
			surface.set_normal(n10)
			surface.add_vertex(p10)
			surface.set_normal(n11)
			surface.add_vertex(p11)
			surface.set_normal(n01)
			surface.add_vertex(p01)
	return surface.commit()

func _add_tube_path(node_name: String, points: PackedVector3Array, radius: float, material: Material, parent: Node = null) -> void:
	var destination: Node = self if parent == null else parent
	var path_mesh := _make_tube_mesh(points, radius, 8)
	if path_mesh.get_surface_count() == 0:
		return
	var batch_key := "%d_%d" % [destination.get_instance_id(), material.get_instance_id()]
	if not _tube_batches.has(batch_key):
		var batch_tool := SurfaceTool.new()
		batch_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tube_batches[batch_key] = {"tool": batch_tool, "material": material, "parent": destination, "name": node_name}
	var batch: Dictionary = _tube_batches[batch_key]
	var target_tool := batch["tool"] as SurfaceTool
	target_tool.append_from(path_mesh, 0, Transform3D.IDENTITY)

func _flush_tube_batches() -> void:
	for batch_key in _tube_batches.keys():
		var batch: Dictionary = _tube_batches[batch_key]
		var batch_tool := batch["tool"] as SurfaceTool
		var combined_mesh := batch_tool.commit()
		if combined_mesh == null or combined_mesh.get_surface_count() == 0:
			continue
		var mesh_node := MeshInstance3D.new()
		mesh_node.name = "ProductionTubeBatch_" + String(batch["name"])
		mesh_node.mesh = combined_mesh
		var batch_material := batch["material"] as Material
		if batch_material is StandardMaterial3D:
			var tube_material := (batch_material as StandardMaterial3D).duplicate() as StandardMaterial3D
			tube_material.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh_node.material_override = tube_material
		else:
			mesh_node.material_override = batch_material
		(batch["parent"] as Node).add_child(mesh_node)
	_tube_batches.clear()

func _add_arch_rib(node_name: String, center: Vector3, width: float, height: float, depth: float, material: Material, parent: Node = null) -> void:
	var destination: Node = self if parent == null else parent
	var radius_x := width * 0.5
	var radius_y := minf(2.15, height * 0.38)
	var spring_y := height - radius_y
	var offset_z := depth * 0.5
	for layer in range(2):
		var z := -offset_z if layer == 0 else offset_z
		var arc := PackedVector3Array()
		for i in range(25):
			var angle := PI - PI * float(i) / 24.0
			arc.append(center + Vector3(cos(angle) * radius_x, spring_y + sin(angle) * radius_y, z))
		_add_tube_path(node_name + "_Curve_%d" % layer, arc, 0.13, material, destination)
		for side in [-1.0, 1.0]:
			var post := PackedVector3Array([
				center + Vector3(side * radius_x, 0.12, z),
				center + Vector3(side * radius_x, spring_y, z)
			])
			_add_tube_path(node_name + "_Column_%d_%d" % [layer, int(side)], post, 0.13, material, destination)
	for side in [-1.0, 1.0]:
		var crossbar := PackedVector3Array([
			center + Vector3(side * radius_x, spring_y, -offset_z),
			center + Vector3(side * radius_x, spring_y, offset_z)
		])
		_add_tube_path(node_name + "_Crossbar_%d" % int(side), crossbar, 0.075, material, destination)
	var crown := PackedVector3Array([
		center + Vector3(0, height, -offset_z),
		center + Vector3(0, height, offset_z)
	])
	_add_tube_path(node_name + "_CrownBrace", crown, 0.085, material, destination)

func _add_sconce(node_name: String, wall_x: float, z: float, warm: bool, parent: Node = null) -> void:
	var destination: Node = self if parent == null else parent
	var inward := 1.0 if wall_x < 0.0 else -1.0
	var metal := _make_material(Color(0.12, 0.19, 0.20), 0.34, 0.72)
	var glow_color := Color(0.94, 0.62, 0.34) if warm else Color(0.45, 0.78, 0.79)
	var glow_mat := _make_material(glow_color, 0.22, 0.0, glow_color * 0.8)
	var mount_points := PackedVector3Array([
		Vector3(wall_x, 3.35, z),
		Vector3(wall_x + inward * 0.34, 3.35, z)
	])
	_add_tube_path(node_name + "_Arm", mount_points, 0.075, metal, destination)
	var shade := MeshInstance3D.new()
	shade.name = node_name + "_Shade"
	var shade_mesh := SphereMesh.new()
	shade_mesh.radius = 0.19
	shade_mesh.height = 0.33
	shade_mesh.radial_segments = 16
	shade_mesh.rings = 8
	shade.mesh = shade_mesh
	shade.scale = Vector3(0.82, 1.0, 0.82)
	shade.position = Vector3(wall_x + inward * 0.39, 3.18, z)
	shade.material_override = glow_mat
	destination.add_child(shade)
	if warm:
		var light := OmniLight3D.new()
		light.name = node_name + "_Light"
		light.position = Vector3(wall_x + inward * 0.52, 3.20, z)
		light.light_color = glow_color
		light.light_energy = 0.18
		light.omni_range = 5.2
		light.shadow_enabled = false
		destination.add_child(light)

func _add_floor_grate(node_name: String, center: Vector3, width: float, length: float, material: Material, parent: Node = null) -> void:
	var destination: Node = self if parent == null else parent
	var y := center.y + 0.025
	var x0 := center.x - width * 0.5
	var x1 := center.x + width * 0.5
	var z0 := center.z - length * 0.5
	var z1 := center.z + length * 0.5
	var frame_a := PackedVector3Array([Vector3(x0, y, z0), Vector3(x1, y, z0)])
	var frame_b := PackedVector3Array([Vector3(x0, y, z1), Vector3(x1, y, z1)])
	var frame_c := PackedVector3Array([Vector3(x0, y, z0), Vector3(x0, y, z1)])
	var frame_d := PackedVector3Array([Vector3(x1, y, z0), Vector3(x1, y, z1)])
	_add_tube_path(node_name + "_FrameA", frame_a, 0.035, material, destination)
	_add_tube_path(node_name + "_FrameB", frame_b, 0.035, material, destination)
	_add_tube_path(node_name + "_FrameC", frame_c, 0.035, material, destination)
	_add_tube_path(node_name + "_FrameD", frame_d, 0.035, material, destination)
	for i in range(1, 7):
		var x := lerpf(x0, x1, float(i) / 7.0)
		var bar := PackedVector3Array([Vector3(x, y, z0 + 0.04), Vector3(x, y, z1 - 0.04)])
		_add_tube_path(node_name + "_Bar_%d" % i, bar, 0.018, material, destination)

func _add_round_prop(node_name: String, mesh: PrimitiveMesh, position: Vector3, scale_value: Vector3, material: Material, parent: Node = null) -> MeshInstance3D:
	var destination: Node = self if parent == null else parent
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.scale = scale_value
	instance.material_override = material
	destination.add_child(instance)
	return instance

func _add_zone_sign(node_name: String, text: String, position: Vector3, color: Color, parent: Node) -> void:
	var plate_mat := _make_material(Color(0.045, 0.075, 0.082), 0.38, 0.42)
	var side_facing := absf(position.x) > 8.0
	var inward := -1.0 if position.x > 0.0 else 1.0
	var board := MeshInstance3D.new()
	board.name = node_name + "_Backing"
	var board_mesh := CapsuleMesh.new()
	board_mesh.radius = 0.24
	board_mesh.height = 1.85
	board_mesh.radial_segments = 20
	board.mesh = board_mesh
	board.scale = Vector3(1.42, 0.54, 0.34)
	board.position = position
	board.rotation.z = PI * 0.5
	if side_facing:
		board.rotation.y = PI * 0.5 if position.x > 0.0 else -PI * 0.5
	board.material_override = plate_mat
	parent.add_child(board)
	var label := Label3D.new()
	label.name = node_name + "_Text"
	label.text = text
	label.font_size = 28
	label.pixel_size = 0.004
	label.modulate = color
	label.outline_size = 7
	label.outline_modulate = Color(0.005, 0.012, 0.016, 0.95)
	label.position = position + (Vector3(inward * 0.14, 0, 0) if side_facing else Vector3(0, 0, -0.14))
	if side_facing:
		label.rotation.y = PI * 0.5 if position.x > 0.0 else -PI * 0.5
	parent.add_child(label)

func _build_campaign_detail_pass() -> void:
	var service_metal := _make_material(Color(0.12, 0.20, 0.22), 0.34, 0.72)
	var aged_metal := _make_material(Color(0.28, 0.34, 0.32), 0.55, 0.42)
	var trim_light := _make_material(Color(0.46, 0.61, 0.60), 0.48, 0.18, Color(0.08, 0.18, 0.17))
	for zone_index in range(ZONE_NAMES.size()):
		var parent: Node = self if zone_index == 0 else zone_roots.get(zone_index)
		if parent == null:
			continue
		var center_z := ZONE_CENTERS[zone_index]
		# Curved ribs create a strong architectural rhythm, unlike repeated cubes.
		for offset in [-9.0, 7.0]:
			_add_arch_rib("ProductionArch_%d" % zone_index, Vector3(0, 0.0, center_z + offset), 25.5, 6.65, 0.58, service_metal, parent)
		# Exposed utility lines, couplings and brackets run along both side walls.
		for side in [-1.0, 1.0]:
			for height in [5.85, 4.10]:
				var service_line := PackedVector3Array([
					Vector3(side * 17.12, height, center_z - 13.2),
					Vector3(side * 17.12, height, center_z + 13.2)
				])
				_add_tube_path("ServicePipe_%d" % zone_index, service_line, 0.075 if height > 5.0 else 0.045, service_metal, parent)
			for z_offset in [-10.0, -2.0, 6.0, 12.0]:
				var bracket := PackedVector3Array([
					Vector3(side * 17.12, 5.55, center_z + z_offset),
					Vector3(side * 17.12, 6.12, center_z + z_offset)
				])
				_add_tube_path("PipeBracket_%d" % zone_index, bracket, 0.035, aged_metal, parent)
		_add_sconce("WallSconce_%d_A" % zone_index, -17.30, center_z - 5.5, zone_index in [0, 3], parent)
		_add_sconce("WallSconce_%d_B" % zone_index, 17.30, center_z + 5.5, zone_index in [0, 3], parent)
		_add_floor_grate("FloorDrain_%d_A" % zone_index, Vector3(-14.2, 0.0, center_z + 2.0), 1.0, 2.3, aged_metal, parent)
		_add_floor_grate("FloorDrain_%d_B" % zone_index, Vector3(14.2, 0.0, center_z - 7.0), 1.0, 2.3, aged_metal, parent)
		match zone_index:
			0:
				_build_pool_detail_pass(parent, aged_metal, trim_light)
			1:
				_build_yellow_detail_pass(parent, center_z, aged_metal, trim_light)
			2:
				_build_mall_detail_pass(parent, center_z, aged_metal, trim_light)
			3:
				_build_hotel_detail_pass(parent, center_z, aged_metal, trim_light)
			4:
				_build_school_detail_pass(parent, center_z, aged_metal, trim_light)
			5:
				_build_terminal_detail_pass(parent, center_z, aged_metal, trim_light)
	_flush_tube_batches()

func _build_pool_detail_pass(parent: Node, metal: Material, trim: Material) -> void:
	# Stainless ladders, drain channels, pool depth marks and underwater service lines.
	for pool_x in [-7.5, 7.5]:
		for side in [-1.0, 1.0]:
			var rail := PackedVector3Array([
				Vector3(pool_x + side * 1.05, 0.15, 1.54),
				Vector3(pool_x + side * 1.05, -1.72, 1.54)
			])
			_add_tube_path("PoolLadderRail", rail, 0.055, metal, parent)
		for rung in range(4):
			var y := -0.12 - float(rung) * 0.45
			var rung_line := PackedVector3Array([
				Vector3(pool_x - 1.05, y, 1.54),
				Vector3(pool_x + 1.05, y, 1.54)
			])
			_add_tube_path("PoolLadderRung", rung_line, 0.045, metal, parent)
		_add_floor_grate("PoolDrain", Vector3(pool_x, -2.17, -1.5), 1.5, 0.8, metal, parent)
		var depth_label := Label3D.new()
		depth_label.text = "2.4 M"
		depth_label.font_size = 24
		depth_label.pixel_size = 0.004
		depth_label.modulate = Color(0.45, 0.72, 0.72)
		depth_label.position = Vector3(pool_x + 2.65, -0.08, -1.5)
		depth_label.rotation.x = -PI * 0.5
		parent.add_child(depth_label)
	# A life ring floats near the tiled ledge as a small navigational landmark.
	var ring := MeshInstance3D.new()
	ring.name = "PoolLifeRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.36
	ring_mesh.outer_radius = 0.46
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 10
	ring.mesh = ring_mesh
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(-15.3, 0.42, 8.0)
	ring.material_override = trim
	parent.add_child(ring)

func _build_yellow_detail_pass(parent: Node, center_z: float, metal: Material, trim: Material) -> void:
	# Repeated carpet seams and hanging cable loops make the maze feel constructed.
	for z_offset in [-11.0, -3.0, 5.0, 12.0]:
		var ceiling_cable := PackedVector3Array([
			Vector3(-12.0, 6.48, center_z + z_offset),
			Vector3(-5.0, 6.31, center_z + z_offset + 1.0),
			Vector3(2.0, 6.34, center_z + z_offset + 0.5),
			Vector3(12.0, 6.48, center_z + z_offset)
		])
		_add_tube_path("SaggingCable", ceiling_cable, 0.025, metal, parent)
		_add_zone_sign("YellowWayfinding", "KEEP WALKING", Vector3(15.9, 4.35, center_z + z_offset), Color(0.83, 0.72, 0.42), parent)
	for x in [-15.0, -10.0, 10.0, 15.0]:
		var carpet_edge := PackedVector3Array([
			Vector3(x, 0.018, center_z - 12.0),
			Vector3(x, 0.018, center_z + 12.0)
		])
		_add_tube_path("CarpetInlay", carpet_edge, 0.018, trim, parent)

func _build_mall_detail_pass(parent: Node, center_z: float, metal: Material, trim: Material) -> void:
	# Shopfronts gain curved portals, shutters, display rails and silent mannequins.
	for side in [-1.0, 1.0]:
		for offset in [-9.0, -1.0, 7.0]:
			var shop_center := Vector3(side * 14.2, 0.0, center_z + offset)
			_add_arch_rib("MallShopPortal", shop_center, 4.8, 4.0, 0.38, trim, parent)
			for slat in range(7):
				var x := shop_center.x - 1.55 + float(slat) * 0.52
				var shutter := PackedVector3Array([
					Vector3(x, 0.45, shop_center.z - 0.18),
					Vector3(x, 3.25, shop_center.z - 0.18)
				])
				_add_tube_path("ShopShutterSlat", shutter, 0.018, metal, parent)
		# One mannequin silhouette per side; smooth pieces avoid primitive block people.
		var mannequin_x: float = side * 13.3
		var torso := CapsuleMesh.new()
		torso.radius = 0.25
		torso.height = 0.94
		torso.radial_segments = 18
		_add_round_prop("SilentMannequinTorso", torso, Vector3(mannequin_x, 1.35, center_z + 11.4), Vector3(1, 1, 0.72), trim, parent)
		var head := SphereMesh.new()
		head.radius = 0.17
		head.height = 0.34
		_add_round_prop("SilentMannequinHead", head, Vector3(mannequin_x, 2.02, center_z + 11.4), Vector3.ONE, metal, parent)
		for leg_side in [-1.0, 1.0]:
			var leg := CylinderMesh.new()
			leg.top_radius = 0.075
			leg.bottom_radius = 0.095
			leg.height = 0.92
			_add_round_prop("MannequinLeg", leg, Vector3(mannequin_x + leg_side * 0.14, 0.48, center_z + 11.4), Vector3.ONE, metal, parent)

func _build_hotel_detail_pass(parent: Node, center_z: float, metal: Material, trim: Material) -> void:
	# Recessed door hardware, room plaques, carpet borders and ceiling service caps.
	for offset in [-10.0, -4.0, 2.0, 8.0]:
		for side in [-1.0, 1.0]:
			var door_x: float = side * 16.55
			var handle_points := PackedVector3Array([
				Vector3(door_x, 1.25, center_z + offset),
				Vector3(door_x - side * 0.28, 1.25, center_z + offset)
			])
			_add_tube_path("HotelDoorHandle", handle_points, 0.045, metal, parent)
			var plaque := MeshInstance3D.new()
			var plaque_mesh := CylinderMesh.new()
			plaque_mesh.top_radius = 0.19
			plaque_mesh.bottom_radius = 0.19
			plaque_mesh.height = 0.055
			plaque_mesh.radial_segments = 20
			plaque.mesh = plaque_mesh
			plaque.scale = Vector3(1.8, 0.36, 1.0)
			plaque.position = Vector3(door_x - side * 0.24, 2.55, center_z + offset)
			plaque.rotation.z = PI * 0.5
			plaque.material_override = trim
			parent.add_child(plaque)
	var runner := PackedVector3Array([
		Vector3(-2.5, 0.025, center_z - 12.0),
		Vector3(-2.5, 0.025, center_z + 12.0)
	])
	var runner_b := PackedVector3Array([
		Vector3(2.5, 0.025, center_z - 12.0),
		Vector3(2.5, 0.025, center_z + 12.0)
	])
	_add_tube_path("HotelRunnerEdge", runner, 0.025, trim, parent)
	_add_tube_path("HotelRunnerEdge", runner_b, 0.025, trim, parent)

func _build_school_detail_pass(parent: Node, center_z: float, metal: Material, trim: Material) -> void:
	# Chalk rail, clock housing, seat frames, notebooks and scattered pencils.
	var clock_ring := MeshInstance3D.new()
	var clock_mesh := TorusMesh.new()
	clock_mesh.inner_radius = 0.34
	clock_mesh.outer_radius = 0.42
	clock_mesh.rings = 24
	clock_mesh.ring_segments = 10
	clock_ring.mesh = clock_mesh
	clock_ring.position = Vector3(0, 5.15, center_z - 13.52)
	clock_ring.material_override = metal
	parent.add_child(clock_ring)
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var clock_tick := PackedVector3Array([
			Vector3(sin(angle) * 0.28, 5.15 + cos(angle) * 0.28, center_z - 13.48),
			Vector3(sin(angle) * 0.36, 5.15 + cos(angle) * 0.36, center_z - 13.48)
		])
		_add_tube_path("ClockTick", clock_tick, 0.018, trim, parent)
	for row in range(2):
		for col in range(4):
			var desk_pos := Vector3(-10.0 + float(col) * 6.6, 0.0, center_z + 1.0 + float(row) * 6.2)
			for side in [-1.0, 1.0]:
				var chair_leg := PackedVector3Array([
					desk_pos + Vector3(side * 0.58, 0.05, 0.82),
					desk_pos + Vector3(side * 0.58, 0.82, 0.82)
				])
				_add_tube_path("ChairLeg", chair_leg, 0.035, metal, parent)
			var chair_back := PackedVector3Array([
				desk_pos + Vector3(-0.60, 0.84, 1.02),
				desk_pos + Vector3(0.60, 0.84, 1.02)
			])
			_add_tube_path("ChairBack", chair_back, 0.055, metal, parent)
			var notebook := MeshInstance3D.new()
			var notebook_mesh := CapsuleMesh.new()
			notebook_mesh.radius = 0.24
			notebook_mesh.height = 0.52
			notebook_mesh.radial_segments = 12
			notebook.mesh = notebook_mesh
			notebook.scale = Vector3(1.0, 0.07, 0.72)
			notebook.position = desk_pos + Vector3(-0.28, 1.105, -0.10)
			notebook.material_override = trim
			parent.add_child(notebook)

func _build_terminal_detail_pass(parent: Node, center_z: float, metal: Material, trim: Material) -> void:
	# Departure hall seating is built from curved cushions and continuous steel frames.
	for row in range(2):
		for seat_index in range(4):
			var seat_x := -10.8 + float(seat_index) * 7.2
			var seat_z := center_z - 2.0 + float(row) * 7.2
			var cushion := CapsuleMesh.new()
			cushion.radius = 0.44
			cushion.height = 1.25
			cushion.radial_segments = 20
			var cushion_node := _add_round_prop("TerminalSeat", cushion, Vector3(seat_x, 0.92, seat_z), Vector3(1.0, 0.48, 0.75), trim, parent)
			cushion_node.rotation.z = PI * 0.5
			var back := CapsuleMesh.new()
			back.radius = 0.42
			back.height = 1.25
			back.radial_segments = 20
			var back_node := _add_round_prop("TerminalSeatBack", back, Vector3(seat_x, 1.56, seat_z + 0.38), Vector3(1.0, 0.68, 0.48), metal, parent)
			back_node.rotation.z = PI * 0.5
			var support := PackedVector3Array([
				Vector3(seat_x - 0.56, 0.12, seat_z),
				Vector3(seat_x + 0.56, 0.12, seat_z)
			])
			_add_tube_path("TerminalSeatSupport", support, 0.055, metal, parent)
	# Overhead wayfinding blades and luggage trolley handles.
	_add_zone_sign("TerminalGateSign", "GATES  /  NORTH  /  WAIT", Vector3(0, 5.75, center_z + 11.9), Color(0.45, 0.82, 0.85), parent)
	var trolley_handle := PackedVector3Array([
		Vector3(12.0, 1.55, center_z - 8.0),
		Vector3(12.0, 2.35, center_z - 8.0),
		Vector3(13.1, 2.35, center_z - 8.0)
	])
	_add_tube_path("LuggageTrolleyHandle", trolley_handle, 0.055, metal, parent)
	for wheel_x in [12.15, 12.95]:
		var wheel := MeshInstance3D.new()
		var wheel_mesh := TorusMesh.new()
		wheel_mesh.inner_radius = 0.12
		wheel_mesh.outer_radius = 0.17
		wheel_mesh.rings = 16
		wheel_mesh.ring_segments = 8
		wheel.mesh = wheel_mesh
		wheel.rotation.y = PI * 0.5
		wheel.position = Vector3(wheel_x, 0.18, center_z - 8.0)
		wheel.material_override = metal
		parent.add_child(wheel)

func _build_memories() -> void:
	var memory_data: Array[Dictionary] = [
		{"id":"paper_boat", "zone":0, "pos":Vector3(-15.0, 0.15, 8.0), "name":"Paper Boat", "text":"A paper boat. Someone folded it while waiting."},
		{"id":"child_drawing", "zone":1, "pos":Vector3(15.0, 0.15, -50.0), "name":"Child's Drawing", "text":"Two children stand beside a door. One has no shadow."},
		{"id":"ticket_stub", "zone":2, "pos":Vector3(-15.0, 0.15, -102.0), "name":"Old Ticket", "text":"Arrival time: 9:00 PM. Destination: left blank."},
		{"id":"room_key", "zone":3, "pos":Vector3(15.0, 0.15, -151.0), "name":"Room Key 09", "text":"The key is warm. Its room does not exist on the floor plan."},
		{"id":"school_note", "zone":4, "pos":Vector3(15.0, 0.15, -197.0), "name":"Folded Note", "text":"Do not let the last guest wait alone."},
		{"id":"last_ticket", "zone":5, "pos":Vector3(-15.0, 0.15, -240.0), "name":"Last Ticket", "text":"The passenger name is missing. The handwriting is yours."},
		{"id":"loop_echo", "zone":4, "pos":Vector3(-15.0, 0.15, -184.0), "name":"Wet Footprints", "text":"Small footprints lead back to the first pool. The loop has remembered you."}
	]
	for data in memory_data:
		var prop := Node3D.new()
		prop.name = "Memory_" + String(data.id)
		prop.position = data.pos
		prop.set_script(load("res://scripts/prop.gd"))
		prop.set("object_id", String(data.id))
		prop.set("display_name", String(data.name))
		prop.set("object_kind", "memory")
		prop.set("zone_index", int(data.zone))
		add_child(prop)
		prop.add_to_group("interactables")
		var mesh_node := MeshInstance3D.new()
		mesh_node.mesh = _make_beveled_box_mesh(Vector3(0.38, 0.08, 0.27))
		mesh_node.set_meta("architectural_size", Vector3(0.38, 0.08, 0.27))
		mesh_node.position.y = 0.2
		var material := _make_material(Color(0.71, 0.77, 0.72), 0.42, 0.0, Color(0.13, 0.22, 0.2))
		mesh_node.material_override = material
		prop.add_child(mesh_node)
		var glimmer := OmniLight3D.new()
		glimmer.position.y = 0.65
		glimmer.light_color = Color(0.45, 0.78, 0.75)
		glimmer.light_energy = 0.18
		glimmer.omni_range = 2.4
		glimmer.shadow_enabled = false
		prop.add_child(glimmer)
		memory_texts[String(data.id)] = String(data.text)

func _build_final_exits() -> void:
	var center_z := ZONE_CENTERS[5]
	var floor_mat := _make_material(Color(0.45, 0.55, 0.58), 0.7)
	_make_box("FinalCorridorFloor", Vector3(14.0, 0.5, 17.0), Vector3(0, -0.25, center_z - 23.5), floor_mat)
	_make_box("FinalCorridorWest", Vector3(0.4, 6.0, 17.0), Vector3(-7.0, 3.0, center_z - 23.5), floor_mat)
	_make_box("FinalCorridorEast", Vector3(0.4, 6.0, 17.0), Vector3(7.0, 3.0, center_z - 23.5), floor_mat)
	_add_label("FinalExitLabel", "DEPARTURES", Vector3(-3.7, 4.0, center_z - 16.5), 28, Color(0.7, 0.9, 0.86))
	_add_label("LoopExitLabel", "RETURN", Vector3(3.7, 4.0, center_z - 16.5), 28, Color(0.63, 0.77, 0.81))
	_build_portal_frame(Vector3(-3.7, 0.0, center_z - 29.35), Color(0.28, 0.72, 0.66))
	_build_portal_frame(Vector3(3.7, 0.0, center_z - 29.35), Color(0.34, 0.55, 0.77))
	_add_final_area("DepartureEnding", Vector3(-3.7, 1.0, center_z - 30.0), "escape")
	_add_final_area("LoopEnding", Vector3(3.7, 1.0, center_z - 30.0), "loop")

func _build_portal_frame(center: Vector3, portal_color: Color) -> void:
	var frame_mat := _make_material(portal_color.darkened(0.45), 0.32, 0.18, portal_color * 0.45)
	var glow_mat := _make_material(portal_color, 0.22, 0.0, portal_color)
	_make_box("PortalSide", Vector3(0.20, 3.6, 0.24), center + Vector3(-1.15, 1.8, 0), frame_mat, self, false)
	_make_box("PortalSide", Vector3(0.20, 3.6, 0.24), center + Vector3(1.15, 1.8, 0), frame_mat, self, false)
	_make_box("PortalTop", Vector3(2.5, 0.20, 0.24), center + Vector3(0, 3.55, 0), frame_mat, self, false)
	_make_box("PortalSurface", Vector3(1.95, 3.2, 0.06), center + Vector3(0, 1.65, 0), glow_mat, self, false)

func _add_final_area(area_name: String, position: Vector3, ending: String) -> void:
	var area := Area3D.new()
	area.name = area_name
	area.position = position
	area.collision_layer = 0
	area.collision_mask = 1
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 3.0, 1.4)
	shape_node.shape = shape
	area.add_child(shape_node)
	add_child(area)
	area.body_entered.connect(_on_final_area_entered.bind(ending))

func _on_final_area_entered(body: Node3D, ending: String) -> void:
	var last_gate := zone_gates.get(5) as StaticBody3D
	if not body.is_in_group("player") or ending_reached or last_gate == null or last_gate.visible:
		return
	if ending == "loop" and not loop_unlocked:
		show_status("The return route is not ready. Find the footprints in the school.", 5.0)
		return
	ending_reached = true
	if ending == "loop":
		ending_kind = "loop"
		current_zone = 0
		if player:
			player.position = Vector3(0, 0.04, 10.5)
			player.velocity = Vector3.ZERO
		if gate:
			gate.position.y = 1.9
			gate.visible = true
			var gate_collision := gate.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if gate_collision:
				gate_collision.disabled = false
		gate_open = false
		if watcher:
			watcher.visible = false
		_update_zone_visibility()
		_update_zone_ui()
		show_status("ENDING: THE ENDLESS RETURN\nThe first pool is waiting again.", 18.0)
	elif _primary_memory_count() >= 6:
		ending_kind = "true"
		show_status("TRUE ENDING: THE LAST ARRIVAL\nNo footsteps follow you beyond the water.", 20.0)
	else:
		ending_kind = "escape"
		show_status("ENDING: DEPARTURE\nYou have left. The announcement continues without you.", 18.0)
	if ui and ui.has_method("show_ending"):
		match ending_kind:
			"true": ui.call("show_ending", "THE LAST ARRIVAL", "No footsteps follow you beyond the water.")
			"loop": ui.call("show_ending", "THE ENDLESS RETURN", "The first pool is waiting again.")
			_: ui.call("show_ending", "DEPARTURE", "The announcement continues without you.")
	_save_progress(true)
	get_tree().paused = true

func _primary_memory_count() -> int:
	var count := 0
	for memory_id in ["paper_boat", "child_drawing", "ticket_stub", "room_key", "school_note", "last_ticket"]:
		if memory_found.has(memory_id):
			count += 1
	return count

func _build_watcher() -> void:
	watcher = Node3D.new()
	watcher.name = "TheListener"
	watcher.position = player.global_position + Vector3(0, 0, 12.0) if player else Vector3(0, 0, -62.0)
	watcher.visible = false
	add_child(watcher)
	var shadow := StandardMaterial3D.new()
	shadow.albedo_color = Color(0.012, 0.019, 0.024, 0.94)
	shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var edge_shadow := StandardMaterial3D.new()
	edge_shadow.albedo_color = Color(0.035, 0.052, 0.058, 0.90)
	edge_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge_shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var silhouette := Node3D.new()
	silhouette.name = "ListenerSilhouette"
	watcher.add_child(silhouette)
	var coat := MeshInstance3D.new()
	var coat_mesh := CapsuleMesh.new()
	coat_mesh.radius = 0.34
	coat_mesh.height = 2.15
	coat_mesh.radial_segments = 20
	coat_mesh.rings = 10
	coat.mesh = coat_mesh
	coat.position.y = 1.23
	coat.material_override = shadow
	silhouette.add_child(coat)
	var coat_hem := MeshInstance3D.new()
	var hem_mesh := CylinderMesh.new()
	hem_mesh.top_radius = 0.27
	hem_mesh.bottom_radius = 0.46
	hem_mesh.height = 0.62
	hem_mesh.radial_segments = 24
	coat_hem.mesh = hem_mesh
	coat_hem.position.y = 0.40
	coat_hem.material_override = shadow
	silhouette.add_child(coat_hem)
	var neck := MeshInstance3D.new()
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.10
	neck_mesh.bottom_radius = 0.12
	neck_mesh.height = 0.34
	neck_mesh.radial_segments = 12
	neck.mesh = neck_mesh
	neck.position.y = 2.22
	neck.material_override = shadow
	silhouette.add_child(neck)
	var hood := MeshInstance3D.new()
	var hood_mesh := SphereMesh.new()
	hood_mesh.radius = 0.31
	hood_mesh.height = 0.58
	hood_mesh.radial_segments = 20
	hood_mesh.rings = 10
	hood.mesh = hood_mesh
	hood.scale = Vector3(1.0, 1.0, 0.78)
	hood.position = Vector3(0, 2.43, 0.04)
	hood.material_override = shadow
	silhouette.add_child(hood)
	var face_void := MeshInstance3D.new()
	var face_mesh := SphereMesh.new()
	face_mesh.radius = 0.205
	face_mesh.height = 0.40
	face_mesh.radial_segments = 16
	face_void.mesh = face_mesh
	face_void.position = Vector3(0, 2.40, -0.115)
	face_void.material_override = shadow
	silhouette.add_child(face_void)
	for arm_side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.105
		arm_mesh.height = 1.05
		arm_mesh.radial_segments = 14
		arm.mesh = arm_mesh
		arm.position = Vector3(arm_side * 0.43, 1.24, 0.015)
		arm.rotation.z = arm_side * -0.10
		arm.material_override = shadow
		silhouette.add_child(arm)
		var hand := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.12
		hand_mesh.height = 0.24
		hand.mesh = hand_mesh
		hand.position = Vector3(arm_side * 0.47, 0.65, -0.01)
		hand.material_override = edge_shadow
		silhouette.add_child(hand)
	var shoulder_line := MeshInstance3D.new()
	var shoulder_mesh := TorusMesh.new()
	shoulder_mesh.inner_radius = 0.29
	shoulder_mesh.outer_radius = 0.37
	shoulder_mesh.rings = 20
	shoulder_mesh.ring_segments = 8
	shoulder_line.mesh = shoulder_mesh
	shoulder_line.rotation.x = PI * 0.5
	shoulder_line.position.y = 1.88
	shoulder_line.material_override = edge_shadow
	silhouette.add_child(shoulder_line)
	watcher.visible = current_zone >= 1

func _update_watcher(delta: float) -> void:
	if watcher == null or player == null or current_zone < 1:
		return
	watcher_clock += delta
	if watcher_clock < 0.08:
		return
	watcher_clock = 0.0
	var cam := player.get_node_or_null("CameraPivot") as Node3D
	var to_watcher := watcher.global_position - player.global_position
	var distance := to_watcher.length()
	var watched := false
	if cam and distance > 0.1:
		var view_direction := -cam.global_basis.z.normalized()
		var view_to_target := (watcher.global_position - cam.global_position).normalized()
		watched = view_direction.dot(view_to_target) > 0.84
	var silhouette := watcher.get_node_or_null("ListenerSilhouette") as Node3D
	if silhouette:
		silhouette.rotation.z = sin(Time.get_ticks_msec() * 0.001 * 0.72) * 0.018
	if distance > 0.1:
		watcher.look_at(Vector3(player.global_position.x, watcher.global_position.y + 1.1, player.global_position.z), Vector3.UP)
	if watched:
		return
	if distance > 4.2:
		var direction := (player.global_position - watcher.global_position).normalized()
		direction.y = 0.0
		watcher.global_position += direction * delta * 0.58
	else:
		var behind := -player.global_basis.z
		behind.y = 0.0
		watcher.global_position = player.global_position - behind.normalized() * 13.0 + Vector3(0, 0, 0)
	watcher.visible = current_zone >= 1

func _update_environment_events(delta: float) -> void:
	if flicker_lights.is_empty():
		return
	flicker_clock += delta
	if flicker_clock > 7.5:
		flicker_clock = 0.0
		var index := randi_range(0, flicker_lights.size() - 1)
		var light := flicker_lights[index]
		if is_instance_valid(light):
			var base_energy := 0.62 if current_zone == 1 else 0.43
			light.light_energy = 0.08
			var tween := create_tween()
			tween.tween_interval(0.12)
			tween.tween_property(light, "light_energy", base_energy, 0.16)

func _has_property(target: Object, property_name: String) -> bool:
	for property_info in target.get_property_list():
		if String(property_info.get("name", "")) == property_name:
			return true
	return false

func _read_property(target: Object, property_name: String, fallback: Variant = null) -> Variant:
	if _has_property(target, property_name):
		return target.get(property_name)
	return fallback

func interact_with_prop(object_id: String) -> void:
	var item := _find_prop(object_id)
	if item == null:
		return
	var kind := String(_read_property(item, "object_kind", ""))
	var zone := int(_read_property(item, "zone_index", -1))
	if kind == "memory":
		if memory_found.has(object_id):
			return
		memory_found[object_id] = true
		item.call("set_activated", true)
		if object_id == "loop_echo":
			loop_unlocked = true
		_update_zone_ui()
		show_status(String(memory_texts.get(object_id, "A memory returns.")) + "\nMEMORIES: %d / 6" % _primary_memory_count(), 6.0)
		_save_progress()
		return
	if kind != "puzzle" or zone != current_zone or bool(zone_gates.get(zone, null) != null and zone_gates[zone].visible == false):
		return
	var expected_order: Array = PUZZLE_ORDERS[zone]
	var step := int(zone_steps.get(zone, 0))
	if step < expected_order.size() and object_id == String(expected_order[step]):
		zone_steps[zone] = step + 1
		item.call("set_activated", true)
		if sfx_player:
			sfx_player.play()
		_save_progress()
		if int(zone_steps[zone]) >= expected_order.size():
			_open_zone_gate(zone)
		else:
			show_status("The mechanism remembers. %d / %d" % [int(zone_steps[zone]), expected_order.size()], 3.2)
	else:
		zone_steps[zone] = 0
		for node in zone_props.get(zone, []):
			if is_instance_valid(node):
				node.call("set_activated", false)
		if sfx_player:
			sfx_player.play()
		show_status("The sequence collapses. Read the room again.", 3.6)
		_save_progress()

func _find_prop(object_id: String) -> Node3D:
	for item in get_tree().get_nodes_in_group("interactables"):
		if item is Node3D and _has_property(item, "object_id") and String(item.get("object_id")) == object_id:
			return item as Node3D
	return null

func _open_zone_gate(zone_index: int) -> void:
	var target_gate: StaticBody3D = zone_gates.get(zone_index) as StaticBody3D
	if target_gate == null:
		return
	if zone_index == 0:
		_open_gate()
		return
	if target_gate.visible == false:
		return
	if gate_sfx_player:
		gate_sfx_player.play()
	show_status("Somewhere ahead, a door opens.", 4.5)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(target_gate, "position:y", 6.8, 3.0)
	tween.tween_callback(func(): _disable_gate_collision(target_gate))
	_save_progress()

func _disable_gate_collision(target_gate: StaticBody3D) -> void:
	target_gate.visible = false
	var collision := target_gate.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision:
		collision.disabled = true

func _update_zone_ui() -> void:
	if ui and ui.has_method("set_zone_title"):
		ui.call("set_zone_title", ZONE_NAMES[current_zone], _primary_memory_count())

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUDLayer"
	add_child(canvas)
	ui = Control.new()
	ui.set_script(ControlsScript)
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	canvas.add_child(ui)
	ui.connect("pause_requested", Callable(self, "_toggle_pause"))

func _start_ambience() -> void:
	ambient_player = AudioStreamPlayer.new()
	ambient_player.name = "OriginalAmbient"
	var ambience := load("res://audio/still_hour_ambient.ogg") as AudioStreamOggVorbis
	if ambience:
		ambience.loop = true
	ambient_player.stream = ambience
	ambient_player.volume_db = -12.0
	ambient_player.bus = "Master"
	add_child(ambient_player)
	ambient_player.play()
	sfx_player = AudioStreamPlayer.new()
	sfx_player.stream = load("res://audio/valve_click.ogg")
	sfx_player.volume_db = -4.0
	add_child(sfx_player)
	gate_sfx_player = AudioStreamPlayer.new()
	gate_sfx_player.stream = load("res://audio/gate_creak.ogg")
	gate_sfx_player.volume_db = -3.0
	add_child(gate_sfx_player)

func _update_interaction_hint() -> void:
	var nearest := _find_nearest_interactable()
	if nearest:
		var device_name := String(_read_property(nearest, "display_name", ""))
		if device_name == "":
			device_name = String(_read_property(nearest, "valve_id", "OBJECT")).to_upper()
		if ui and ui.has_method("set_hint"):
			ui.call("set_hint", "USE  ·  " + device_name)
	else:
		if ui and ui.has_method("set_hint"):
			ui.call("set_hint", "")

func _find_nearest_interactable() -> Node3D:
	if player == null:
		return null
	var nearest: Node3D = null
	var nearest_distance := 3.1
	for item in get_tree().get_nodes_in_group("interactables"):
		if not item is Node3D:
			continue
		var object_kind := String(_read_property(item, "object_kind", "valve" if _has_property(item, "valve_id") else ""))
		if object_kind == "" or (object_kind == "memory" and memory_found.has(String(_read_property(item, "object_id", "")))):
			continue
		if bool(_read_property(item, "activated", false)):
			continue
		var distance := player.global_position.distance_to((item as Node3D).global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = item as Node3D
	return nearest

func _try_nearest_interactable() -> void:
	var nearest := _find_nearest_interactable()
	if nearest and nearest.has_method("interact"):
		nearest.call("interact", player)
	else:
		show_status("Only the water answers.", 2.2)

func try_activate_valve(valve_id: String) -> void:
	if ending_reached or gate_open:
		return
	var step := int(zone_steps.get(0, 0))
	var order: Array = PUZZLE_ORDERS[0]
	if step < order.size() and valve_id == String(order[step]):
		step += 1
		zone_steps[0] = step
		puzzle_step = step
		if sfx_player:
			sfx_player.play()
		if valves.has(valve_id):
			valves[valve_id].call("set_activated", true)
		if step == order.size():
			_open_gate()
		else:
			show_status("The wheel turns. Far below, something exhales.", 3.5)
	else:
		zone_steps[0] = 0
		puzzle_step = 0
		for key in valves.keys():
			valves[key].call("set_activated", false)
		show_status("The mechanism falls silent. Read the order again.", 3.5)
	_save_progress()

func _open_gate() -> void:
	gate_open = true
	if gate_sfx_player:
		gate_sfx_player.play()
	_save_progress()
	show_status("A door opens where there was no door.", 5.0)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(gate, "position:y", 6.8, 3.4)
	tween.tween_callback(Callable(self, "_finish_gate_open"))

func _finish_gate_open() -> void:
	if gate:
		gate.visible = false
		var gate_collision := gate.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if gate_collision:
			gate_collision.disabled = true

func _on_chapter_exit_entered(body: Node3D) -> void:
	if body.is_in_group("player") and gate_open and maze_solved:
		_on_zone_transition_entered(body, 1)
	elif body.is_in_group("player") and gate_open and not maze_solved:
		show_status("The corridor has no end. Find the three answers.", 3.0)

func show_status(message: String, duration: float = 3.0) -> void:
	_status_clock = duration
	if ui and ui.has_method("set_status"):
		ui.call("set_status", message, duration)

func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	if ui and ui.has_method("set_paused"):
		ui.call("set_paused", get_tree().paused)

func _save_progress(completed: bool = false) -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "current_zone", current_zone)
	var steps_to_save := PackedInt32Array()
	for i in range(ZONE_NAMES.size()):
		steps_to_save.append(int(zone_steps.get(i, 0)))
	config.set_value("progress", "zone_steps", steps_to_save)
	config.set_value("progress", "gate_open", gate_open)
	config.set_value("progress", "memories", PackedStringArray(memory_found.keys()))
	config.set_value("progress", "loop_unlocked", loop_unlocked)
	config.set_value("progress", "ending_kind", ending_kind)
	config.set_value("progress", "chapter_complete", completed or ending_reached)
	config.save(SAVE_PATH)

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	current_zone = clampi(int(config.get_value("progress", "current_zone", 0)), 0, ZONE_NAMES.size() - 1)
	var saved_steps: PackedInt32Array = config.get_value("progress", "zone_steps", PackedInt32Array([0, 0, 0, 0, 0, 0]))
	for i in range(ZONE_NAMES.size()):
		var saved_step := saved_steps[i] if i < saved_steps.size() else 0
		zone_steps[i] = clampi(int(saved_step), 0, (PUZZLE_ORDERS[i] as Array).size())
	puzzle_step = int(zone_steps.get(0, 0))
	gate_open = bool(config.get_value("progress", "gate_open", zone_steps[0] >= 3))
	var saved_memories: PackedStringArray = config.get_value("progress", "memories", PackedStringArray())
	for memory_id in saved_memories:
		memory_found[memory_id] = true
		var item := _find_prop(memory_id)
		if item:
			item.call("set_activated", true)
	loop_unlocked = bool(config.get_value("progress", "loop_unlocked", memory_found.has("loop_echo")))
	ending_kind = String(config.get_value("progress", "ending_kind", ""))
	ending_reached = bool(config.get_value("progress", "chapter_complete", false))
	for zone_key in zone_props.keys():
		var zone_index := int(zone_key)
		var step_count := int(zone_steps.get(zone_index, 0))
		var order: Array = PUZZLE_ORDERS[zone_index]
		for i in range(mini(step_count, order.size())):
			var prop := _find_prop(String(order[i]))
			if prop and int(prop.get("zone_index")) == zone_index:
				prop.call("set_activated", true)
	for zone_index in range(1, ZONE_NAMES.size()):
		if int(zone_steps.get(zone_index, 0)) >= (PUZZLE_ORDERS[zone_index] as Array).size():
			_disable_gate_collision(zone_gates[zone_index])
	if gate_open:
		gate.position.y = 6.8
		gate.visible = false
		var gate_collision := gate.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if gate_collision:
			gate_collision.disabled = true
	if current_zone > 0 and player:
		player.position = Vector3(0, 0.04, ZONE_CENTERS[current_zone] + 10.0)
	_update_zone_visibility()
	for i in range(mini(int(zone_steps.get(0, 0)), PUZZLE_ORDERS[0].size())):
		var valve_id := String(PUZZLE_ORDERS[0][i])
		if valves.has(valve_id):
			valves[valve_id].call("set_activated", true)
	_update_zone_ui()
	if ending_reached:
		if ui and ui.has_method("show_ending"):
			match ending_kind:
				"true": ui.call("show_ending", "THE LAST ARRIVAL", "No footsteps follow you beyond the water.")
				"loop": ui.call("show_ending", "THE ENDLESS RETURN", "The first pool is waiting again.")
				_: ui.call("show_ending", "DEPARTURE", "The announcement continues without you.")
		show_status("YOUR JOURNEY IS REMEMBERED\n" + ending_kind.to_upper(), 12.0)
		get_tree().paused = true

