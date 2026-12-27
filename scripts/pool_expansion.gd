extends Node
# THE STILL HOUR 4.0 — Awakening Pool environmental art pass.
# Kept separate from the campaign controller so this layer can be tuned safely.

var main: Node3D
var flicker_lights: Array[OmniLight3D] = []
var flicker_bases: Array[float] = []
var ambience_clock: float = 0.0

func _ready() -> void:
	main = get_parent() as Node3D
	if main == null:
		return
	_build_locker_bank()
	_build_ceiling_service_ducts()
	_build_pool_lane_details()
	_build_filter_pump()
	_build_atmosphere_particles()
	_build_practical_lights()
	_build_spatial_drips()
	main.call("_flush_tube_batches")

func _material(color: Color, roughness: float = 0.72, metallic: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 0.38
	return material

func _box(node_name: String, size: Vector3, position: Vector3, material: Material) -> Node3D:
	return main.call("_make_box", node_name, size, position, material, main, false) as Node3D

func _tube(node_name: String, points: PackedVector3Array, radius: float, material: Material) -> void:
	main.call("_add_tube_path", node_name, points, radius, material, main)

func _mesh(node_name: String, primitive: PrimitiveMesh, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = primitive
	instance.position = position
	instance.rotation = rotation
	instance.scale = scale_value
	instance.material_override = material
	main.add_child(instance)
	return instance

func _build_locker_bank() -> void:
	var shell := _material(Color(0.16, 0.22, 0.22), 0.66, 0.48)
	var door_mat := _material(Color(0.24, 0.31, 0.30), 0.58, 0.38)
	var dark := _material(Color(0.035, 0.055, 0.058), 0.86, 0.08)
	var bright := _material(Color(0.52, 0.62, 0.57), 0.34, 0.72)
	var indicator := _material(Color(0.36, 0.66, 0.55), 0.3, 0.08, Color(0.12, 0.32, 0.22))
	# Four narrow service lockers sit against the east wall, outside the central route.
	for i in range(4):
		var z := 5.25 + float(i) * 1.05
		_box("PoolLockerShell_%02d" % i, Vector3(0.78, 1.88, 0.86), Vector3(17.02, 0.96, z), shell)
		var door := _box("PoolLockerDoor_%02d" % i, Vector3(0.045, 1.68, 0.72), Vector3(16.615, 0.98, z), door_mat)
		if i == 2:
			# One door is slightly unlatched; this is a still visual clue, not a blocker.
			door.rotation.y = deg_to_rad(7.0)
		_box("PoolLockerVentPlate_%02d" % i, Vector3(0.025, 0.27, 0.40), Vector3(16.584, 1.66, z), dark)
		for vent_index in range(4):
			var vent_y := 1.58 + float(vent_index) * 0.055
			_tube("LockerVent_%02d_%02d" % [i, vent_index], PackedVector3Array([
				Vector3(16.566, vent_y, z - 0.15),
				Vector3(16.566, vent_y, z + 0.15)
			]), 0.009, bright)
		var handle := SphereMesh.new()
		handle.radius = 0.045
		handle.height = 0.09
		handle.radial_segments = 10
		handle.rings = 5
		_mesh("PoolLockerHandle_%02d" % i, handle, Vector3(16.55, 0.98, z + 0.23), bright, Vector3.ZERO, Vector3(0.75, 1.0, 0.75))
		var lock := SphereMesh.new()
		lock.radius = 0.025
		lock.height = 0.05
		lock.radial_segments = 8
		lock.rings = 4
		_mesh("PoolLockerLock_%02d" % i, lock, Vector3(16.545, 0.98, z + 0.31), indicator)
		var number := Label3D.new()
		number.name = "PoolLockerNumber_%02d" % i
		number.text = "0%d" % (i + 4)
		number.font_size = 18
		number.pixel_size = 0.004
		number.modulate = Color(0.72, 0.82, 0.77)
		number.outline_size = 4
		number.outline_modulate = Color(0.015, 0.025, 0.025, 0.9)
		number.position = Vector3(16.535, 1.70, z)
		number.rotation.y = PI * 0.5
		main.add_child(number)
	# A continuous recessed kick plate visually joins the locker bank.
	_box("PoolLockerKickPlate", Vector3(0.06, 0.12, 4.24), Vector3(16.59, 0.12, 6.825), dark)

func _build_ceiling_service_ducts() -> void:
	var duct_mat := _material(Color(0.19, 0.27, 0.28), 0.48, 0.62)
	var collar_mat := _material(Color(0.34, 0.42, 0.40), 0.4, 0.74)
	var vent_dark := _material(Color(0.045, 0.075, 0.078), 0.92, 0.05)
	for side_value in [-1.0, 1.0]:
		var side: float = float(side_value)
		var x: float = side * 7.1
		var duct := CylinderMesh.new()
		duct.top_radius = 0.19
		duct.bottom_radius = 0.19
		duct.height = 22.0
		duct.radial_segments = 16
		_mesh("PoolCeilingDuct", duct, Vector3(x, 6.25, 0.0), duct_mat, Vector3(PI * 0.5, 0, 0))
		for z_value in [-9.2, -4.6, 0.0, 4.6, 9.2]:
			var collar_z: float = float(z_value)
			var collar := CylinderMesh.new()
			collar.top_radius = 0.255
			collar.bottom_radius = 0.255
			collar.height = 0.12
			collar.radial_segments = 16
			_mesh("PoolDuctCoupling", collar, Vector3(x, 6.25, collar_z), collar_mat, Vector3(PI * 0.5, 0, 0))
			_tube("PoolDuctHanger", PackedVector3Array([
				Vector3(x, 6.83, collar_z), Vector3(x, 6.48, collar_z)
			]), 0.035, collar_mat)
		# Small recessed return-air grilles are repeated between the light rows.
		for z_value in [-7.0, 0.0, 7.0]:
			var grille_z: float = float(z_value)
			_box("PoolReturnAirGrille", Vector3(0.82, 0.045, 1.05), Vector3(x, 6.835, grille_z), vent_dark)
			for slat in range(5):
				var slat_z: float = grille_z - 0.38 + float(slat) * 0.19
				_tube("PoolGrilleSlat", PackedVector3Array([
					Vector3(x - 0.32, 6.805, slat_z), Vector3(x + 0.32, 6.805, slat_z)
				]), 0.012, collar_mat)

func _build_pool_lane_details() -> void:
	var rope_mat := _material(Color(0.20, 0.34, 0.34), 0.42, 0.38)
	var float_mat := _material(Color(0.72, 0.79, 0.70), 0.28, 0.04)
	var float_accent := _material(Color(0.52, 0.34, 0.23), 0.34, 0.04)
	var buoy_mesh := SphereMesh.new()
	buoy_mesh.radius = 0.065
	buoy_mesh.height = 0.115
	buoy_mesh.radial_segments = 8
	buoy_mesh.rings = 4
	buoy_mesh.material = float_mat
	for pool_center in [-7.5, 7.5]:
		var pool_x: float = float(pool_center)
		for lane_offset in [-1.42, 1.42]:
			var lane: float = float(lane_offset)
			var lane_x: float = pool_x + lane
			_tube("PoolLaneRope", PackedVector3Array([
				Vector3(lane_x, -0.075, -4.18),
				Vector3(lane_x, -0.055, -2.70),
				Vector3(lane_x, -0.08, -1.25),
				Vector3(lane_x, -0.06, 0.25)
			]), 0.024, rope_mat)
			for marker in range(11):
				var z: float = -3.95 + float(marker) * 0.39
				var buoy := _mesh("PoolLaneFloat", buoy_mesh, Vector3(lane_x, -0.075, z), float_accent if marker % 4 == 0 else float_mat)
				buoy.scale = Vector3(0.9, 0.82, 0.9)

func _build_filter_pump() -> void:
	var pump_mat := _material(Color(0.15, 0.22, 0.23), 0.46, 0.68)
	var edge_mat := _material(Color(0.39, 0.47, 0.43), 0.38, 0.78)
	var rubber := _material(Color(0.035, 0.047, 0.048), 0.92, 0.02)
	var glass := _material(Color(0.30, 0.57, 0.57), 0.22, 0.12, Color(0.08, 0.22, 0.22))
	_box("FilterPumpSkid", Vector3(1.45, 0.18, 1.72), Vector3(15.78, 0.11, 12.45), rubber)
	var motor := CylinderMesh.new()
	motor.top_radius = 0.32
	motor.bottom_radius = 0.32
	motor.height = 1.05
	motor.radial_segments = 20
	_mesh("PoolFilterMotor", motor, Vector3(15.72, 0.78, 12.45), pump_mat, Vector3(0, 0, PI * 0.5))
	var pump_housing := SphereMesh.new()
	pump_housing.radius = 0.40
	pump_housing.height = 0.72
	pump_housing.radial_segments = 20
	pump_housing.rings = 10
	_mesh("PoolFilterHousing", pump_housing, Vector3(15.05, 0.68, 12.45), pump_mat, Vector3.ZERO, Vector3(0.86, 1.0, 1.0))
	for z_offset_value in [-0.46, 0.46]:
		var z_offset: float = float(z_offset_value)
		var foot := _box("PoolPumpFoot", Vector3(0.34, 0.16, 0.22), Vector3(15.70, 0.25, 12.45 + z_offset), edge_mat)
		foot.rotation.y = 0.0
	# Pressure line rises from the pump and disappears into the wall service chase.
	_tube("PoolPumpPressureLine", PackedVector3Array([
		Vector3(15.02, 0.72, 12.45), Vector3(14.52, 0.72, 12.45),
		Vector3(14.52, 2.45, 12.45), Vector3(16.15, 2.45, 12.45),
		Vector3(16.15, 5.4, 12.45)
	]), 0.065, edge_mat)
	_tube("PoolPumpReturnLine", PackedVector3Array([
		Vector3(15.05, 0.45, 12.85), Vector3(14.35, 0.45, 12.85),
		Vector3(14.35, 1.2, 12.85), Vector3(16.15, 1.2, 12.85)
	]), 0.045, pump_mat)
	# A small pressure gauge mounted toward the room.
	var gauge_ring := TorusMesh.new()
	gauge_ring.inner_radius = 0.12
	gauge_ring.outer_radius = 0.16
	gauge_ring.rings = 16
	gauge_ring.ring_segments = 8
	_mesh("PoolPressureGaugeRim", gauge_ring, Vector3(14.48, 2.46, 12.45), edge_mat, Vector3(0, PI * 0.5, 0))
	var gauge_face := SphereMesh.new()
	gauge_face.radius = 0.125
	gauge_face.height = 0.05
	gauge_face.radial_segments = 16
	gauge_face.rings = 8
	_mesh("PoolPressureGaugeGlass", gauge_face, Vector3(14.48, 2.46, 12.45), glass, Vector3.ZERO, Vector3(0.24, 1.0, 1.0))
	_tube("PoolGaugeNeedle", PackedVector3Array([
		Vector3(14.43, 2.46, 12.45), Vector3(14.39, 2.54, 12.45)
	]), 0.012, rubber)
	var plate := Label3D.new()
	plate.text = "FILTER / P-02"
	plate.font_size = 17
	plate.pixel_size = 0.004
	plate.modulate = Color(0.68, 0.78, 0.72)
	plate.position = Vector3(15.05, 1.30, 11.95)
	plate.rotation.y = PI * 0.5
	main.add_child(plate)

func _build_atmosphere_particles() -> void:
	var dust_material := StandardMaterial3D.new()
	dust_material.albedo_color = Color(0.64, 0.79, 0.77, 0.48)
	dust_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_material.vertex_color_use_as_albedo = true
	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.028
	dust_mesh.height = 0.056
	dust_mesh.radial_segments = 6
	dust_mesh.rings = 4
	dust_mesh.material = dust_material
	for i in range(2):
		var dust := CPUParticles3D.new()
		dust.name = "PoolDustMotes_%d" % i
		dust.amount = 22
		dust.lifetime = 8.0
		dust.preprocess = 3.0
		dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		dust.emission_box_extents = Vector3(7.0, 1.4, 6.5)
		dust.direction = Vector3(0.15, 0.12, 0.05)
		dust.spread = 35.0
		dust.gravity = Vector3(0.0, -0.012, 0.0)
		dust.initial_velocity_min = 0.012
		dust.initial_velocity_max = 0.055
		dust.damping_min = 0.004
		dust.damping_max = 0.018
		dust.scale_amount_min = 0.35
		dust.scale_amount_max = 0.78
		dust.color = Color(0.76, 0.88, 0.83, 0.5)
		dust.mesh = dust_mesh
		dust.position = Vector3(-5.5 if i == 0 else 5.5, 3.7, -1.0 if i == 0 else 2.5)
		main.add_child(dust)

func _build_practical_lights() -> void:
	for i in range(2):
		var light := OmniLight3D.new()
		light.name = "PoolFaultyFluorescent_%d" % i
		light.position = Vector3(-11.5 if i == 0 else 11.5, 5.9, -11.4 if i == 0 else 9.7)
		light.light_color = Color(0.48, 0.73, 0.75)
		light.light_energy = 0.30 if i == 0 else 0.24
		light.omni_range = 8.5
		light.shadow_enabled = false
		main.add_child(light)
		flicker_lights.append(light)
		flicker_bases.append(light.light_energy)

func _build_spatial_drips() -> void:
	var drip_stream := load("res://audio/pool_drips.ogg") as AudioStreamOggVorbis
	if drip_stream == null:
		return
	drip_stream.loop = true
	var drip := AudioStreamPlayer3D.new()
	drip.name = "PoolSpatialDrips"
	drip.stream = drip_stream
	drip.position = Vector3(-15.8, 4.8, -8.8)
	drip.unit_size = 7.0
	drip.max_distance = 24.0
	drip.volume_db = -17.0
	drip.max_polyphony = 1
	main.add_child(drip)
	drip.play()

func _process(delta: float) -> void:
	ambience_clock += delta
	for i in range(flicker_lights.size()):
		var pulse: float = 0.97 + 0.025 * sin(ambience_clock * 0.73 + float(i) * 1.9)
		var rare_dip: float = 0.78 if fposmod(ambience_clock + float(i) * 8.0, 19.0) < 0.055 else 1.0
		flicker_lights[i].light_energy = flicker_bases[i] * pulse * rare_dip
