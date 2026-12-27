extends CharacterBody3D

@export var walk_speed: float = 3.25
@export var run_speed: float = 5.15
@export var swim_speed: float = 2.45
@export var jump_velocity: float = 5.0
@export var camera_sensitivity: float = 0.0032

var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
var camera_pivot: Node3D
var spring_arm: SpringArm3D
var visuals: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var mobile_controls: Node
var swimming: bool = false
var in_water_count: int = 0
var jump_buffered: bool = false
var interact_buffered: bool = false
var camera_pitch: float = deg_to_rad(-9.0)
var move_blend: float = 0.0
var intro_active: bool = true
var intro_timer: float = 0.0

func _ready() -> void:
	add_to_group("player")
	_build_collision()
	_build_character()
	_build_camera()
	visuals.rotation.z = deg_to_rad(82.0)
	camera_pitch = deg_to_rad(-17.0)
	camera_pivot.rotation.x = camera_pitch
	mobile_controls = get_tree().get_first_node_in_group("mobile_controls")
	if mobile_controls == null:
		call_deferred("_find_mobile_controls")

func _find_mobile_controls() -> void:
	mobile_controls = get_tree().get_first_node_in_group("mobile_controls")

func _build_collision() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.31
	capsule.height = 1.72
	collision.shape = capsule
	collision.position.y = 0.86
	add_child(collision)

func _mat(color: Color, roughness: float = 0.82, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func _add_capsule(parent: Node3D, name: String, radius: float, height: float, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = position
	parent.add_child(mesh_instance)
	return mesh_instance

func _build_character() -> void:
	visuals = Node3D.new()
	visuals.name = "CharacterVisuals"
	add_child(visuals)
	var jacket := _mat(Color(0.105, 0.145, 0.16), 0.94)
	var trousers := _mat(Color(0.055, 0.067, 0.078), 0.9)
	var skin := _mat(Color(0.58, 0.42, 0.33), 0.88)
	var shoes := _mat(Color(0.025, 0.031, 0.036), 0.62)
	var seam := _mat(Color(0.20, 0.25, 0.25), 0.82)
	var eye_mat := _mat(Color(0.012, 0.016, 0.018), 0.3)

	# Hooded coat: smooth torso, shaped hem, collar and a narrow front seam.
	var torso := MeshInstance3D.new()
	torso.name = "HoodedCoat"
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.315
	torso_mesh.height = 0.94
	torso_mesh.radial_segments = 20
	torso_mesh.rings = 10
	torso.mesh = torso_mesh
	torso.material_override = jacket
	torso.position = Vector3(0, 1.12, 0)
	visuals.add_child(torso)
	var hem := MeshInstance3D.new()
	var hem_mesh := CylinderMesh.new()
	hem_mesh.top_radius = 0.285
	hem_mesh.bottom_radius = 0.34
	hem_mesh.height = 0.23
	hem_mesh.radial_segments = 24
	hem.mesh = hem_mesh
	hem.material_override = jacket
	hem.position.y = 0.78
	visuals.add_child(hem)
	var collar := MeshInstance3D.new()
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.205
	collar_mesh.outer_radius = 0.255
	collar_mesh.rings = 24
	collar_mesh.ring_segments = 10
	collar.mesh = collar_mesh
	collar.material_override = seam
	collar.rotation.x = PI * 0.5
	collar.position = Vector3(0, 1.56, 0)
	visuals.add_child(collar)

	# Head and hood are separate smooth forms; the character remains silent and anonymous.
	_add_capsule(visuals, "Head", 0.205, 0.47, Vector3(0, 1.80, -0.012), skin)
	var hair := MeshInstance3D.new()
	hair.name = "Hair"
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.222
	hair_mesh.height = 0.30
	hair_mesh.radial_segments = 20
	hair_mesh.rings = 10
	hair.mesh = hair_mesh
	hair.material_override = _mat(Color(0.025, 0.032, 0.035), 0.94)
	hair.position = Vector3(0, 1.99, 0.015)
	visuals.add_child(hair)
	var hood := MeshInstance3D.new()
	hood.name = "RaisedHood"
	var hood_mesh := SphereMesh.new()
	hood_mesh.radius = 0.285
	hood_mesh.height = 0.48
	hood_mesh.radial_segments = 24
	hood_mesh.rings = 12
	hood.mesh = hood_mesh
	hood.material_override = jacket
	hood.scale = Vector3(1.0, 1.0, 0.76)
	hood.position = Vector3(0, 1.61, 0.105)
	visuals.add_child(hood)
	var face_eye_l := MeshInstance3D.new()
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.022
	eye_mesh.height = 0.045
	face_eye_l.mesh = eye_mesh
	face_eye_l.material_override = eye_mat
	face_eye_l.position = Vector3(-0.071, 1.825, -0.201)
	visuals.add_child(face_eye_l)
	var face_eye_r := face_eye_l.duplicate() as MeshInstance3D
	face_eye_r.position.x = 0.071
	visuals.add_child(face_eye_r)

	# Backpack and curved shoulder straps make the silhouette read as a traveler.
	var pack := MeshInstance3D.new()
	var pack_mesh := SphereMesh.new()
	pack_mesh.radius = 0.245
	pack_mesh.height = 0.64
	pack_mesh.radial_segments = 20
	pack_mesh.rings = 12
	pack.mesh = pack_mesh
	pack.material_override = _mat(Color(0.065, 0.085, 0.09), 0.98)
	pack.scale = Vector3(0.9, 1.0, 0.66)
	pack.position = Vector3(0, 1.15, 0.27)
	visuals.add_child(pack)
	for strap_x in [-0.205, 0.205]:
		var strap := MeshInstance3D.new()
		var strap_mesh := CapsuleMesh.new()
		strap_mesh.radius = 0.035
		strap_mesh.height = 0.67
		strap.mesh = strap_mesh
		strap.material_override = seam
		strap.position = Vector3(strap_x, 1.25, -0.155)
		strap.rotation.z = -strap_x * 1.25
		visuals.add_child(strap)

	# Garment construction pass: zipper, stitched seams, pocket flaps, cuffs and pack hardware.
	var zipper_mat := _mat(Color(0.28, 0.34, 0.34), 0.48, 0.28)
	var buckle_mat := _mat(Color(0.36, 0.42, 0.39), 0.34, 0.72)
	var zipper := MeshInstance3D.new()
	zipper.name = "CoatZipper"
	var zipper_mesh := CylinderMesh.new()
	zipper_mesh.top_radius = 0.012
	zipper_mesh.bottom_radius = 0.012
	zipper_mesh.height = 0.48
	zipper_mesh.radial_segments = 8
	zipper.mesh = zipper_mesh
	zipper.position = Vector3(0, 1.12, -0.323)
	zipper.material_override = zipper_mat
	visuals.add_child(zipper)
	for button_index in range(4):
		var button := MeshInstance3D.new()
		var button_mesh := SphereMesh.new()
		button_mesh.radius = 0.025
		button_mesh.height = 0.05
		button.mesh = button_mesh
		button.position = Vector3(0.035, 1.30 - float(button_index) * 0.13, -0.322)
		button.material_override = buckle_mat
		visuals.add_child(button)
	for pocket_x in [-0.19, 0.19]:
		var pocket := MeshInstance3D.new()
		var pocket_mesh := CapsuleMesh.new()
		pocket_mesh.radius = 0.075
		pocket_mesh.height = 0.24
		pocket_mesh.radial_segments = 12
		pocket.mesh = pocket_mesh
		pocket.scale = Vector3(1.0, 0.55, 0.22)
		pocket.rotation.z = -pocket_x * 0.7
		pocket.position = Vector3(pocket_x, 0.98, -0.319)
		pocket.material_override = seam
		visuals.add_child(pocket)
	for cuff_x in [-0.37, 0.37]:
		var cuff := MeshInstance3D.new()
		var cuff_mesh := TorusMesh.new()
		cuff_mesh.inner_radius = 0.064
		cuff_mesh.outer_radius = 0.094
		cuff_mesh.rings = 12
		cuff_mesh.ring_segments = 8
		cuff.mesh = cuff_mesh
		cuff.rotation.x = PI * 0.5
		cuff.position = Vector3(cuff_x, 0.98, 0.0)
		cuff.material_override = seam
		visuals.add_child(cuff)
	var pack_flap := MeshInstance3D.new()
	var flap_mesh := SphereMesh.new()
	flap_mesh.radius = 0.17
	flap_mesh.height = 0.16
	pack_flap.mesh = flap_mesh
	pack_flap.scale = Vector3(1.22, 0.55, 0.42)
	pack_flap.position = Vector3(0, 1.43, 0.405)
	pack_flap.material_override = seam
	visuals.add_child(pack_flap)
	for buckle_x in [-0.12, 0.12]:
		var buckle := MeshInstance3D.new()
		var buckle_mesh := TorusMesh.new()
		buckle_mesh.inner_radius = 0.035
		buckle_mesh.outer_radius = 0.052
		buckle_mesh.rings = 12
		buckle_mesh.ring_segments = 8
		buckle.mesh = buckle_mesh
		buckle.rotation.x = PI * 0.5
		buckle.position = Vector3(buckle_x, 1.36, 0.443)
		buckle.material_override = buckle_mat
		visuals.add_child(buckle)

	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.165, 0.76, 0)
	visuals.add_child(left_leg)
	_add_capsule(left_leg, "TrouserLeg", 0.105, 0.68, Vector3(0, -0.31, 0), trousers)
	var left_shoe := MeshInstance3D.new()
	var shoe_mesh := SphereMesh.new()
	shoe_mesh.radius = 0.16
	shoe_mesh.height = 0.24
	shoe_mesh.radial_segments = 18
	shoe_mesh.rings = 8
	left_shoe.mesh = shoe_mesh
	left_shoe.scale = Vector3(0.78, 0.68, 1.45)
	left_shoe.material_override = shoes
	left_shoe.position = Vector3(0, -0.64, -0.105)
	left_leg.add_child(left_shoe)
	right_leg = left_leg.duplicate() as Node3D
	right_leg.position.x = 0.165
	visuals.add_child(right_leg)

	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.37, 1.40, 0.0)
	visuals.add_child(left_arm)
	_add_capsule(left_arm, "Sleeve", 0.085, 0.66, Vector3(0, -0.29, 0), jacket)
	var left_hand := MeshInstance3D.new()
	var hand_mesh := SphereMesh.new()
	hand_mesh.radius = 0.085
	hand_mesh.height = 0.17
	left_hand.mesh = hand_mesh
	left_hand.material_override = skin
	left_hand.position = Vector3(0, -0.59, -0.012)
	left_arm.add_child(left_hand)
	right_arm = left_arm.duplicate() as Node3D
	right_arm.position.x = 0.37
	visuals.add_child(right_arm)

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	camera_pivot.position = Vector3(0, 1.48, 0)
	camera_pivot.rotation.x = camera_pitch
	add_child(camera_pivot)
	spring_arm = SpringArm3D.new()
	spring_arm.name = "CameraArm"
	spring_arm.spring_length = 5.3
	spring_arm.margin = 0.18
	camera_pivot.add_child(spring_arm)
	var camera := Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 67.0
	camera.current = true
	spring_arm.add_child(camera)

func _get_mobile_move() -> Vector2:
	if mobile_controls and mobile_controls.has_method("get_move_vector"):
		return Vector2(mobile_controls.call("get_move_vector"))
	return Vector2.ZERO

func _take_look_delta() -> Vector2:
	if mobile_controls and mobile_controls.has_method("take_look_delta"):
		return Vector2(mobile_controls.call("take_look_delta"))
	return Vector2.ZERO

func _consume_mobile(name: String) -> bool:
	if mobile_controls and mobile_controls.has_method("consume_action"):
		return bool(mobile_controls.call("consume_action", name))
	return false

func _is_run_pressed() -> bool:
	return Input.is_action_pressed("run") or (mobile_controls != null and mobile_controls.has_method("is_run_pressed") and bool(mobile_controls.call("is_run_pressed")))

func _is_dive_pressed() -> bool:
	return Input.is_action_pressed("swim_down") or (mobile_controls != null and mobile_controls.has_method("is_down_pressed") and bool(mobile_controls.call("is_down_pressed")))

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if intro_active:
		intro_timer += delta
		velocity = Vector3.ZERO
		if intro_timer > 0.9:
			var stand_progress := clampf((intro_timer - 0.9) / 1.45, 0.0, 1.0)
			visuals.rotation.z = lerpf(deg_to_rad(82.0), 0.0, stand_progress)
		if intro_timer >= 2.45:
			intro_active = false
			visuals.rotation.z = 0.0
		return
	var look := _take_look_delta()
	if look.length_squared() > 0.0:
		camera_pivot.rotate_y(-look.x * camera_sensitivity)
		camera_pitch = clampf(camera_pitch - look.y * camera_sensitivity, deg_to_rad(-38.0), deg_to_rad(18.0))
		camera_pivot.rotation.x = camera_pitch
	var keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var touch := _get_mobile_move()
	var input_vector := touch if touch.length() > 0.08 else keyboard
	var forward := -camera_pivot.global_basis.z
	var right := camera_pivot.global_basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	var direction := (right * input_vector.x + forward * -input_vector.y).normalized()
	var speed := swim_speed if swimming else (run_speed if _is_run_pressed() else walk_speed)
	if direction.length_squared() > 0.001:
		velocity.x = move_toward(velocity.x, direction.x * speed, 14.0 * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, 14.0 * delta)
		var target_yaw := atan2(-direction.x, -direction.z)
		visuals.rotation.y = lerp_angle(visuals.rotation.y, target_yaw, minf(1.0, delta * 9.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	var jump_pressed := Input.is_action_just_pressed("jump") or _consume_mobile("jump")
	if swimming:
		velocity.y = move_toward(velocity.y, 0.0, 3.4 * delta)
		if jump_pressed:
			velocity.y = 2.55
		if _is_dive_pressed():
			velocity.y = -2.0
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif jump_pressed:
			velocity.y = jump_velocity
	move_and_slide()
	var moving := Vector2(velocity.x, velocity.z).length() > 0.35
	move_blend = move_toward(move_blend, 1.0 if moving else 0.0, delta * 5.0)
	var gait_speed := 8.8 if _is_run_pressed() else 6.3
	var gait := sin(Time.get_ticks_msec() * 0.001 * gait_speed) * 0.48 * move_blend
	if swimming:
		var swim_phase := Time.get_ticks_msec() * 0.001 * 3.2
		left_leg.rotation.x = sin(swim_phase) * 0.22
		right_leg.rotation.x = -sin(swim_phase) * 0.22
		left_arm.rotation.x = sin(swim_phase + PI) * 0.62
		right_arm.rotation.x = sin(swim_phase) * 0.62
		visuals.position.y = sin(swim_phase * 0.5) * 0.045
	else:
		left_leg.rotation.x = gait
		right_leg.rotation.x = -gait
		left_arm.rotation.x = -gait * 0.72
		right_arm.rotation.x = gait * 0.72
		visuals.position.y = 0.035 * absf(sin(Time.get_ticks_msec() * 0.001 * gait_speed * 2.0)) * move_blend

func consume_interact() -> bool:
	if intro_active:
		return false
	return Input.is_action_just_pressed("interact") or _consume_mobile("interact")

func enter_water() -> void:
	in_water_count += 1
	swimming = true
	velocity.y = minf(velocity.y, 0.15)

func exit_water() -> void:
	in_water_count = maxi(0, in_water_count - 1)
	swimming = in_water_count > 0
