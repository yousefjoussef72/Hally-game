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
	mesh.radial_segments = 24
	mesh.rings = 12
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = position
	parent.add_child(mesh_instance)
	return mesh_instance

func _add_sphere(parent: Node3D, object_name: String, radius: float, height: float, position: Vector3, material: Material, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = object_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 32
	mesh.rings = 24
	item.mesh = mesh
	item.position = position
	item.scale = scale_value
	item.material_override = material
	parent.add_child(item)
	return item

func _add_detail_box(parent: Node3D, object_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = object_name
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.position = position
	item.material_override = material
	parent.add_child(item)
	return item

func _build_character() -> void:
	visuals = Node3D.new()
	visuals.name = "CharacterVisuals"
	add_child(visuals)

	# A layered, child-sized explorer model: cloth, skin, hair and facial forms
	# are separate meshes so the face reads clearly from the normal game camera.
	var jacket := _mat(Color(0.075, 0.105, 0.125), 0.91)
	var jacket_edge := _mat(Color(0.16, 0.205, 0.22), 0.84)
	var trousers := _mat(Color(0.045, 0.055, 0.067), 0.88)
	var skin := _mat(Color(0.69, 0.49, 0.37), 0.78)
	var skin_shadow := _mat(Color(0.48, 0.31, 0.25), 0.82)
	var cheek_tone := _mat(Color(0.61, 0.34, 0.29), 0.9)
	var hair_mat := _mat(Color(0.055, 0.036, 0.027), 0.88)
	var hair_light := _mat(Color(0.105, 0.069, 0.047), 0.82)
	var eye_white := _mat(Color(0.91, 0.87, 0.78), 0.34)
	var iris_mat := _mat(Color(0.25, 0.14, 0.075), 0.28)
	var pupil_mat := _mat(Color(0.012, 0.009, 0.008), 0.2)
	var eye_glint := _mat(Color(1.0, 0.98, 0.91), 0.12)
	var lip_mat := _mat(Color(0.35, 0.16, 0.15), 0.76)
	var seam := _mat(Color(0.22, 0.28, 0.29), 0.78)
	var metal := _mat(Color(0.40, 0.46, 0.44), 0.32, 0.62)
	var rubber := _mat(Color(0.018, 0.023, 0.027), 0.72)

	# Neck, shaped coat body and a slightly flared lower hem.
	_add_capsule(visuals, "Neck", 0.105, 0.30, Vector3(0, 1.58, 0.005), skin)
	var torso := MeshInstance3D.new()
	torso.name = "HoodedCoat"
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.315
	torso_mesh.height = 0.96
	torso_mesh.radial_segments = 32
	torso_mesh.rings = 16
	torso.mesh = torso_mesh
	torso.material_override = jacket
	torso.position = Vector3(0, 1.12, 0)
	visuals.add_child(torso)

	var hem := MeshInstance3D.new()
	hem.name = "CoatHem"
	var hem_mesh := CylinderMesh.new()
	hem_mesh.top_radius = 0.285
	hem_mesh.bottom_radius = 0.345
	hem_mesh.height = 0.22
	hem_mesh.radial_segments = 32
	hem.mesh = hem_mesh
	hem.material_override = jacket
	hem.position.y = 0.77
	visuals.add_child(hem)

	# A real hood volume sits behind the head, leaving the entire face opening clear.
	var hood := _add_sphere(visuals, "RaisedHood", 0.275, 0.49,
		Vector3(0, 1.67, 0.105), jacket, Vector3(1.0, 1.0, 0.78))
	var hood_inner := _add_sphere(visuals, "HoodInnerLining", 0.226, 0.40,
		Vector3(0, 1.675, 0.123), jacket_edge, Vector3(1.0, 1.0, 0.72))
	# The opening trim is an oval ring around the back/sides of the hood.
	var collar := MeshInstance3D.new()
	collar.name = "HoodOpeningTrim"
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.205
	collar_mesh.outer_radius = 0.245
	collar_mesh.rings = 32
	collar_mesh.ring_segments = 12
	collar.mesh = collar_mesh
	collar.material_override = jacket_edge
	collar.rotation.x = PI * 0.5
	collar.position = Vector3(0, 1.57, 0.018)
	visuals.add_child(collar)

	# Oval head with a narrower jaw instead of a featureless round ball.
	var head := _add_sphere(visuals, "Head", 0.215, 0.49,
		Vector3(0, 1.805, -0.025), skin, Vector3(0.91, 1.10, 0.94))
	var jaw := _add_sphere(visuals, "JawAndChin", 0.153, 0.22,
		Vector3(0, 1.705, -0.073), skin, Vector3(0.88, 0.82, 0.80))
	var chin := _add_sphere(visuals, "ChinHighlight", 0.070, 0.055,
		Vector3(0, 1.676, -0.197), skin, Vector3(1.0, 0.55, 0.34))

	# Ears have visible outer rims and inner folds.
	for side in [-1.0, 1.0]:
		var ear := _add_sphere(visuals, "Ear", 0.061, 0.105,
			Vector3(side * 0.191, 1.797, -0.023), skin, Vector3(0.62, 1.0, 0.48))
		var ear_inner := _add_sphere(visuals, "EarInnerFold", 0.027, 0.057,
			Vector3(side * 0.207, 1.798, -0.049), skin_shadow, Vector3(0.46, 1.0, 0.38))
		var ear_lobe := _add_sphere(visuals, "EarLobe", 0.025, 0.035,
			Vector3(side * 0.195, 1.755, -0.033), skin, Vector3(0.7, 0.8, 0.55))

	# Hair cap and separate fringe locks make the forehead and hairline readable.
	var hair_cap := _add_sphere(visuals, "HairCap", 0.221, 0.33,
		Vector3(0, 1.985, -0.002), hair_mat, Vector3(1.0, 0.67, 0.94))
	for index in range(5):
		var x := -0.132 + float(index) * 0.066
		var fringe := _add_sphere(visuals, "HairFringeLock", 0.047, 0.085,
			Vector3(x, 1.929 - absf(x) * 0.10, -0.215), hair_light if index % 2 == 0 else hair_mat,
			Vector3(0.92, 0.83, 0.48))
		fringe.rotation.z = -x * 1.2
	for side in [-1.0, 1.0]:
		var side_lock := _add_capsule(visuals, "SideHairLock", 0.045, 0.20,
			Vector3(side * 0.174, 1.84, -0.12), hair_mat)
		side_lock.rotation.z = -side * 0.12

	# Eyes: visible ivory sclera, brown irises, dark pupils and catchlights.
	for side in [-1.0, 1.0]:
		var eye_x := side * 0.071
		var eye := _add_sphere(visuals, "EyeSclera", 0.035, 0.056,
			Vector3(eye_x, 1.842, -0.229), eye_white, Vector3(1.0, 0.90, 0.48))
		var iris := _add_sphere(visuals, "EyeIris", 0.018, 0.029,
			Vector3(eye_x, 1.842, -0.248), iris_mat, Vector3(1.0, 1.0, 0.48))
		var pupil := _add_sphere(visuals, "EyePupil", 0.0095, 0.017,
			Vector3(eye_x, 1.842, -0.257), pupil_mat, Vector3(1.0, 1.0, 0.42))
		var glint := _add_sphere(visuals, "EyeCatchlight", 0.0055, 0.009,
			Vector3(eye_x - 0.004, 1.849, -0.262), eye_glint, Vector3.ONE)
		var brow := _add_capsule(visuals, "Eyebrow", 0.013, 0.080,
			Vector3(eye_x, 1.889, -0.226), hair_mat)
		brow.rotation.z = PI * 0.5 + side * 0.12

	# Nose bridge, rounded tip and subtle nostril shadows create a real face profile.
	var nose_bridge := _add_sphere(visuals, "NoseBridge", 0.030, 0.096,
		Vector3(0, 1.792, -0.239), skin, Vector3(0.63, 1.15, 0.72))
	var nose_tip := _add_sphere(visuals, "NoseTip", 0.031, 0.040,
		Vector3(0, 1.758, -0.259), skin, Vector3(1.0, 0.78, 0.84))
	for side in [-1.0, 1.0]:
		var nostril := _add_sphere(visuals, "Nostril", 0.010, 0.013,
			Vector3(side * 0.018, 1.751, -0.269), skin_shadow, Vector3(1.0, 0.55, 0.38))

	# Soft cheeks and a small, natural closed mouth (not a cartoon smile).
	for side in [-1.0, 1.0]:
		var cheek := _add_sphere(visuals, "Cheek", 0.044, 0.048,
			Vector3(side * 0.118, 1.779, -0.219), cheek_tone, Vector3(1.0, 0.72, 0.24))
	var mouth_line := _add_capsule(visuals, "MouthLine", 0.008, 0.075,
		Vector3(0, 1.710, -0.229), lip_mat)
	mouth_line.rotation.z = PI * 0.5
	var upper_lip := _add_sphere(visuals, "UpperLip", 0.025, 0.016,
		Vector3(0, 1.716, -0.231), lip_mat, Vector3(1.0, 0.55, 0.35))
	var lower_lip := _add_sphere(visuals, "LowerLip", 0.027, 0.016,
		Vector3(0, 1.700, -0.229), skin_shadow, Vector3(1.0, 0.5, 0.30))

	# Backpack, padded shoulder straps, clips and front utility pockets.
	var pack := _add_sphere(visuals, "Backpack", 0.245, 0.64,
		Vector3(0, 1.16, 0.285), trousers, Vector3(0.90, 1.0, 0.68))
	var pack_flap := _add_sphere(visuals, "BackpackFlap", 0.17, 0.16,
		Vector3(0, 1.43, 0.417), jacket_edge, Vector3(1.22, 0.55, 0.42))
	for strap_x in [-0.205, 0.205]:
		var strap := _add_capsule(visuals, "BackpackShoulderStrap", 0.035, 0.67,
			Vector3(strap_x, 1.25, -0.165), seam)
		strap.rotation.z = -strap_x * 1.25
		var buckle := _add_sphere(visuals, "BackpackStrapBuckle", 0.027, 0.040,
			Vector3(strap_x * 0.75, 1.10, -0.307), metal, Vector3(1.0, 0.70, 0.30))
	for pocket_x in [-0.19, 0.19]:
		var pocket := _add_sphere(visuals, "CoatPocket", 0.080, 0.16,
			Vector3(pocket_x, 0.98, -0.309), jacket_edge, Vector3(1.0, 0.70, 0.30))
		var pocket_flap := _add_detail_box(visuals, "PocketFlap",
			Vector3(0.145, 0.045, 0.025), Vector3(pocket_x, 1.045, -0.331), seam)

	# Zipper, stitching, toggles, cuff piping and panel seams.
	var zipper := _add_capsule(visuals, "CoatZipper", 0.010, 0.51,
		Vector3(0, 1.12, -0.324), metal)
	for button_index in range(4):
		_add_sphere(visuals, "CoatButton", 0.018, 0.026,
			Vector3(0.035, 1.30 - float(button_index) * 0.13, -0.329), metal)
	for side in [-1.0, 1.0]:
		var seam_line := _add_capsule(visuals, "CoatPanelSeam", 0.006, 0.63,
			Vector3(side * 0.245, 1.12, -0.252), seam)
		seam_line.rotation.z = -side * 0.08

	# Articulated legs with reinforced knees, layered shoes and visible laces.
	left_leg = Node3D.new()
	left_leg.name = "LeftLegJoint"
	left_leg.position = Vector3(-0.165, 0.76, 0)
	visuals.add_child(left_leg)
	_add_capsule(left_leg, "TrouserLeg", 0.105, 0.68, Vector3(0, -0.31, 0), trousers)
	_add_sphere(left_leg, "KneePanel", 0.080, 0.12,
		Vector3(0, -0.30, -0.084), jacket_edge, Vector3(1.0, 0.62, 0.32))
	_add_sphere(left_leg, "BootSole", 0.145, 0.095,
		Vector3(0, -0.66, -0.10), rubber, Vector3(0.95, 0.50, 1.45))
	_add_sphere(left_leg, "BootUpper", 0.145, 0.20,
		Vector3(0, -0.61, -0.12), jacket_edge, Vector3(0.82, 0.70, 1.35))
	for lace_index in range(3):
		_add_detail_box(left_leg, "BootLace", Vector3(0.11, 0.012, 0.018),
			Vector3(0, -0.57 - float(lace_index) * 0.034, -0.226), metal)
	right_leg = left_leg.duplicate() as Node3D
	right_leg.name = "RightLegJoint"
	right_leg.position.x = 0.165
	visuals.add_child(right_leg)

	# Sleeves, shoulder pads, wrists and hands with distinct fingers.
	left_arm = Node3D.new()
	left_arm.name = "LeftArmJoint"
	left_arm.position = Vector3(-0.37, 1.40, 0.0)
	visuals.add_child(left_arm)
	_add_sphere(left_arm, "ShoulderPad", 0.105, 0.18,
		Vector3(0, -0.08, 0), jacket, Vector3(1.0, 0.80, 0.90))
	_add_capsule(left_arm, "Sleeve", 0.085, 0.66, Vector3(0, -0.29, 0), jacket)
	var cuff := _add_capsule(left_arm, "SleeveCuff", 0.088, 0.12,
		Vector3(0, -0.535, 0), jacket_edge)
	_add_sphere(left_arm, "HandPalm", 0.078, 0.15,
		Vector3(0, -0.60, -0.015), skin, Vector3(0.85, 1.0, 0.72))
	for finger_index in range(4):
		var finger_x := -0.047 + float(finger_index) * 0.031
		_add_capsule(left_arm, "Finger", 0.014, 0.070,
			Vector3(finger_x, -0.676, -0.035), skin)
	_add_capsule(left_arm, "Thumb", 0.016, 0.060,
		Vector3(-0.084, -0.625, -0.025), skin)
	right_arm = left_arm.duplicate() as Node3D
	right_arm.name = "RightArmJoint"
	right_arm.position.x = 0.37
	visuals.add_child(right_arm)

	# Fine backpack stitching and metal hardware on the visible silhouette.
	for side in [-1.0, 1.0]:
		_add_sphere(visuals, "PackRivet", 0.018, 0.025,
			Vector3(side * 0.15, 1.43, 0.435), metal, Vector3(1.0, 1.0, 0.35))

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
	spring_arm.spring_length = 3.95
	spring_arm.margin = 0.18
	camera_pivot.add_child(spring_arm)
	var camera := Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 59.0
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
