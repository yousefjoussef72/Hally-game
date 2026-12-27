extends Node

# Mobile cinematic visual pass for THE STILL HOUR.
# Keeps the Compatibility renderer for broad Android support.

const POOL_WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform vec3 player_position = vec3(0.0);
uniform float disturbance = 0.0;
varying vec3 world_position;

void vertex() {
    vec3 original_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float d = distance(original_world.xz, player_position.xz);
    float broad_wave = sin(original_world.x * 1.35 + TIME * 0.48) * 0.018;
    broad_wave += cos(original_world.z * 1.7 - TIME * 0.39) * 0.016;
    float player_ripple = sin(d * 13.0 - TIME * 7.0) * 0.028 * disturbance * exp(-d * 0.62);
    VERTEX.y += broad_wave + player_ripple;
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = world_position.xz;
    float caustic_a = sin(p.x * 2.7 + TIME * 0.28 + sin(p.y * 2.0));
    float caustic_b = cos(p.y * 2.35 - TIME * 0.23 + cos(p.x * 1.75));
    float caustics = pow(max(caustic_a * caustic_b, 0.0), 6.0);
    float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
    vec3 deep_color = vec3(0.012, 0.075, 0.095);
    vec3 shallow_color = vec3(0.045, 0.245, 0.265);
    vec3 water_color = mix(deep_color, shallow_color, clamp(0.22 + fresnel * 0.42 + caustics * 0.20, 0.0, 1.0));
    ALBEDO = water_color;
    ROUGHNESS = mix(0.16, 0.055, fresnel);
    METALLIC = 0.08;
    SPECULAR = 0.82;
    EMISSION = vec3(0.025, 0.14, 0.16) * caustics * 0.28;
    ALPHA = clamp(0.80 + fresnel * 0.16, 0.78, 0.96);
}
"""


const TRIPLANAR_PBR_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float uv_scale = 0.6666667;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
    vec3 n = normalize(world_normal);
    vec3 weights = pow(abs(n), vec3(6.0));
    weights /= max(weights.x + weights.y + weights.z, 0.0001);

    vec2 uv_x = world_position.zy * uv_scale;
    vec2 uv_y = world_position.xz * uv_scale;
    vec2 uv_z = world_position.xy * uv_scale;

    vec3 color_x = texture(albedo_map, uv_x).rgb;
    vec3 color_y = texture(albedo_map, uv_y).rgb;
    vec3 color_z = texture(albedo_map, uv_z).rgb;
    float rough_x = texture(roughness_map, uv_x).r;
    float rough_y = texture(roughness_map, uv_y).r;
    float rough_z = texture(roughness_map, uv_z).r;

    vec3 surface_color = color_x * weights.x + color_y * weights.y + color_z * weights.z;
    float surface_roughness = rough_x * weights.x + rough_y * weights.y + rough_z * weights.z;

    float grain = sin(world_position.x * 31.0 + sin(world_position.z * 13.0)) * 0.008;
    ALBEDO = surface_color * tint * (1.0 + grain);
    ROUGHNESS = clamp(surface_roughness, 0.24, 1.0);
    METALLIC = 0.0;
    SPECULAR = 0.42;
}
"""

var _main: Node3D
var _water_materials: Array[ShaderMaterial] = []

func _ready() -> void:
    _main = get_parent() as Node3D
    if _main == null:
        queue_free()
        return
    call_deferred("_apply_visual_upgrade")

func _apply_visual_upgrade() -> void:
    _enhance_environment()
    _add_cinematic_key_light()
    _add_pool_reflection_probe()
    _add_campaign_reflection_probes()
    _add_maze_reflection_probes()
    _add_pool_detail_geometry()
    _add_maze_atmosphere()
    _upgrade_camera_framing()
    _upgrade_pool_water()
    _apply_awaken_pool_pbr()
    _apply_maze_pbr()

func _enhance_environment() -> void:
    var world := _main.get_node_or_null("WorldEnvironment") as WorldEnvironment
    if world == null or world.environment == null:
        return
    var env := world.environment
    # The Mobile renderer does not implement SSAO; PBR surface maps provide the material detail.
    env.ssao_enabled = false
    env.ambient_light_energy = maxf(env.ambient_light_energy, 0.44)
    env.fog_enabled = true
    env.fog_density = 0.008
    env.fog_light_color = Color(0.27, 0.36, 0.42)
    env.glow_enabled = true
    env.glow_intensity = 0.40
    env.adjustment_enabled = true
    env.adjustment_brightness = 0.99
    env.adjustment_contrast = 1.17
    env.adjustment_saturation = 0.88

func _add_cinematic_key_light() -> void:
    var light := DirectionalLight3D.new()
    light.name = "CinematicShadowLight"
    light.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
    light.light_color = Color(0.66, 0.78, 0.84)
    light.light_energy = 0.28
    light.shadow_enabled = true
    light.shadow_bias = 0.045
    light.shadow_normal_bias = 1.25
    light.directional_shadow_max_distance = 96.0
    _main.add_child(light)

func _add_pool_reflection_probe() -> void:
    var probe := ReflectionProbe.new()
    probe.name = "PoolHallReflectionProbe"
    probe.position = Vector3(0.0, 3.0, -0.3)
    probe.size = Vector3(31.0, 5.8, 25.0)
    probe.box_projection = true
    probe.interior = true
    probe.intensity = 0.48
    probe.enable_shadows = false
    probe.update_mode = ReflectionProbe.UPDATE_ONCE
    _main.add_child(probe)


func _add_campaign_reflection_probes() -> void:
    var zone_roots := [
        "ZoneRoot_1_YELLOW_COMPLEX",
        "ZoneRoot_2_DEAD_MALL",
        "ZoneRoot_3_ENDLESS_HOTEL",
        "ZoneRoot_4_FORGOTTEN_SCHOOL",
        "ZoneRoot_5_ARRIVAL_TERMINAL"
    ]
    var zone_centres := [-262.0, -309.0, -356.0, -403.0, -450.0]
    var intensities := [0.12, 0.42, 0.24, 0.12, 0.22]
    for i in range(zone_roots.size()):
        var zone_root := _main.get_node_or_null(zone_roots[i]) as Node3D
        if zone_root == null:
            continue
        var probe := ReflectionProbe.new()
        probe.name = "ZoneReflectionProbe_%d" % (i + 1)
        probe.position = Vector3(0.0, 3.0, float(zone_centres[i]))
        probe.size = Vector3(33.0, 5.8, 27.0)
        probe.box_projection = true
        probe.interior = true
        probe.intensity = float(intensities[i])
        probe.enable_shadows = false
        probe.update_mode = ReflectionProbe.UPDATE_ONCE
        zone_root.add_child(probe)

func _add_maze_reflection_probes() -> void:
    var probe_centres := [
        Vector3(-42.0, 8.0, -103.0),
        Vector3(42.0, 8.0, -145.0),
        Vector3(-28.0, 8.0, -187.0)
    ]
    for i in range(probe_centres.size()):
        var probe := ReflectionProbe.new()
        probe.name = "MazeAtriumReflection_%02d" % i
        probe.position = probe_centres[i]
        probe.size = Vector3(27.0, 20.0, 27.0)
        probe.box_projection = true
        probe.interior = true
        probe.intensity = 0.32 if i != 1 else 0.46
        probe.enable_shadows = false
        probe.update_mode = ReflectionProbe.UPDATE_ONCE
        _main.add_child(probe)

func _add_maze_atmosphere() -> void:
    var mote_material := StandardMaterial3D.new()
    mote_material.albedo_color = Color(0.72, 0.84, 0.88, 0.46)
    mote_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    var mote_mesh := SphereMesh.new()
    mote_mesh.radius = 0.025
    mote_mesh.height = 0.05
    mote_mesh.radial_segments = 6
    mote_mesh.rings = 4
    mote_mesh.material = mote_material
    var cloud_centres := [
        Vector3(-42.0, 8.0, -103.0),
        Vector3(42.0, 8.0, -145.0),
        Vector3(-28.0, 8.0, -187.0)
    ]
    for i in range(cloud_centres.size()):
        var dust := CPUParticles3D.new()
        dust.name = "MazeDustMotes_%02d" % i
        dust.amount = 52
        dust.lifetime = 14.0
        dust.preprocess = 2.5
        dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        dust.emission_box_extents = Vector3(13.0, 7.0, 13.0)
        dust.direction = Vector3(0.1, 0.08, 0.0)
        dust.spread = 45.0
        dust.gravity = Vector3(0.0, -0.008, 0.0)
        dust.initial_velocity_min = 0.008
        dust.initial_velocity_max = 0.035
        dust.damping_min = 0.002
        dust.damping_max = 0.009
        dust.scale_amount_min = 0.4
        dust.scale_amount_max = 0.8
        dust.color = Color(0.72, 0.84, 0.88, 0.42)
        dust.mesh = mote_mesh
        dust.position = cloud_centres[i]
        _main.add_child(dust)


func _make_material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = roughness
    mat.metallic = metallic
    return mat

func _add_box(parent: Node, object_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    item.name = object_name
    var mesh := BoxMesh.new()
    mesh.size = size
    item.mesh = mesh
    item.position = position
    item.material_override = material
    parent.add_child(item)
    return item

func _add_cylinder(parent: Node, object_name: String, radius: float, height: float, position: Vector3, rotation_value: Vector3, material: Material) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    item.name = object_name
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 20
    item.mesh = mesh
    item.position = position
    item.rotation = rotation_value
    item.material_override = material
    parent.add_child(item)
    return item

func _add_pool_detail_geometry() -> void:
    var root := Node3D.new()
    root.name = "PoolHall_HighDetailPass"
    _main.add_child(root)

    var brushed_steel := _make_material(Color(0.34, 0.43, 0.45), 0.24, 0.82)
    var dark_steel := _make_material(Color(0.045, 0.064, 0.071), 0.46, 0.48)
    var worn_tile := _make_material(Color(0.38, 0.49, 0.49), 0.34, 0.12)
    var drain_dark := _make_material(Color(0.018, 0.027, 0.031), 0.72, 0.18)

    # Ceiling service pipes and their brackets add a believable industrial scale.
    for side in [-1.0, 1.0]:
        var pipe_x := side * 15.9
        _add_cylinder(root, "CeilingServicePipe", 0.105, 27.0,
            Vector3(pipe_x, 6.54, -0.1), Vector3(PI * 0.5, 0.0, 0.0), brushed_steel)
        for z in [-12.0, -6.0, 0.0, 6.0, 12.0]:
            _add_cylinder(root, "PipeCoupler", 0.155, 0.14,
                Vector3(pipe_x, 6.54, z), Vector3(PI * 0.5, 0.0, 0.0), dark_steel)
        _add_cylinder(root, "WallConduit", 0.045, 27.0,
            Vector3(side * 17.22, 0.38, -0.1), Vector3(PI * 0.5, 0.0, 0.0), brushed_steel)

    # Recessed ventilation panels on both long walls.
    for side in [-1.0, 1.0]:
        for z in [-9.0, 0.0, 9.0]:
            var panel_x := side * 17.66
            _add_box(root, "VentHousing", Vector3(0.09, 1.08, 2.25),
                Vector3(panel_x, 4.78, z), dark_steel)
            for slat in range(7):
                var y := 4.32 + float(slat) * 0.15
                _add_box(root, "VentSlat", Vector3(0.12, 0.045, 2.03),
                    Vector3(panel_x - side * 0.07, y, z), brushed_steel)

    # Stainless ladders, underwater lane guides, and overflow drains.
    for pool_x in [-7.5, 7.5]:
        for rail_x in [-0.39, 0.39]:
            _add_cylinder(root, "PoolLadderRail", 0.055, 1.98,
                Vector3(pool_x + rail_x, -0.55, 1.50), Vector3.ZERO, brushed_steel)
        for rung_y in [-0.12, -0.62, -1.12, -1.62]:
            _add_cylinder(root, "PoolLadderRung", 0.047, 0.82,
                Vector3(pool_x, rung_y, 1.42), Vector3(0.0, 0.0, PI * 0.5), brushed_steel)

        _add_box(root, "PoolOverflowChannel", Vector3(5.85, 0.045, 0.16),
            Vector3(pool_x, -0.045, 1.78), dark_steel)
        for slot in range(24):
            var slot_x := pool_x - 2.78 + float(slot) * 0.242
            _add_box(root, "OverflowDrainSlot", Vector3(0.035, 0.025, 0.115),
                Vector3(slot_x, -0.015, 1.78), brushed_steel)

        _add_box(root, "UnderwaterLaneStripe", Vector3(0.075, 0.022, 4.95),
            Vector3(pool_x, -2.185, -1.5), drain_dark)
        for end_z in [-3.88, 0.88]:
            _add_box(root, "UnderwaterLaneEndMark", Vector3(1.0, 0.022, 0.075),
                Vector3(pool_x, -2.182, end_z), drain_dark)

    # Thin architectural reveal lines make the large wall surfaces read as built space.
    for side in [-1.0, 1.0]:
        for y in [1.15, 4.85]:
            _add_box(root, "WallMetalReveal", Vector3(0.075, 0.055, 28.6),
                Vector3(side * 17.66, y, 0.0), worn_tile)

func _upgrade_camera_framing() -> void:
    var player := _main.get_node_or_null("Player") as CharacterBody3D
    if player == null:
        return
    var pivot := player.get_node_or_null("CameraPivot") as Node3D
    var arm := player.get_node_or_null("CameraPivot/CameraArm") as SpringArm3D
    var camera := player.get_node_or_null("CameraPivot/CameraArm/MainCamera") as Camera3D
    if pivot:
        pivot.position.y = 1.56
    if arm:
        # Bring the character closer so facial work is visible on a phone screen.
        arm.spring_length = 3.72
        arm.margin = 0.12
    if camera:
        camera.fov = 58.0

func _upgrade_pool_water() -> void:
    var shader := Shader.new()
    shader.code = POOL_WATER_SHADER
    var material := ShaderMaterial.new()
    material.shader = shader
    material.set_shader_parameter("player_position", Vector3.ZERO)
    material.set_shader_parameter("disturbance", 0.0)

    for item in _main.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := item as MeshInstance3D
        if String(mesh_instance.name).ends_with("WaterSurface"):
            mesh_instance.material_override = material
    _water_materials.append(material)


func _make_triplanar_material(albedo: Texture2D, roughness: Texture2D, tint: Color, scale: float) -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = TRIPLANAR_PBR_SHADER
    var material := ShaderMaterial.new()
    material.shader = shader
    material.set_shader_parameter("albedo_map", albedo)
    material.set_shader_parameter("roughness_map", roughness)
    material.set_shader_parameter("tint", tint)
    material.set_shader_parameter("uv_scale", scale)
    return material

func _apply_awaken_pool_pbr() -> void:
    var wall_albedo_path := "res://assets/textures/concrete_wall_001/concrete_wall_001_diff_1k.jpg"
    var wall_rough_path := "res://assets/textures/concrete_wall_001/concrete_wall_001_rough_1k.jpg"
    if not ResourceLoader.exists(wall_albedo_path) or not ResourceLoader.exists(wall_rough_path):
        push_warning("PBR wall maps are missing; run scripts/fetch_visual_assets.sh before exporting.")
        return

    var wall_albedo := load(wall_albedo_path) as Texture2D
    var wall_roughness := load(wall_rough_path) as Texture2D
    if wall_albedo == null or wall_roughness == null:
        push_warning("PBR wall textures failed to load; keeping procedural wall materials.")
        return

    var wall_tints: Dictionary = {
        0: Color(0.76, 0.84, 0.82),
        1: Color(0.94, 0.84, 0.57),
        2: Color(0.73, 0.80, 0.82),
        3: Color(0.86, 0.75, 0.66),
        4: Color(0.78, 0.84, 0.72),
        5: Color(0.78, 0.88, 0.91)
    }
    var wall_materials: Dictionary = {}
    for zone_index in range(6):
        var wall_tint: Color = wall_tints[zone_index]
        wall_materials[zone_index] = _make_triplanar_material(
            wall_albedo, wall_roughness, wall_tint, 0.6666667
        )

    var floor_definitions: Dictionary = {
        0: {
            "albedo": "res://assets/textures/floor_tiles_08/floor_tiles_08_diff_1k.jpg",
            "roughness": "res://assets/textures/floor_tiles_08/floor_tiles_08_rough_1k.jpg",
            "tint": Color(0.78, 0.87, 0.84),
            "scale": 0.6666667
        },
        1: {
            "albedo": "res://assets/textures/dirty_carpet/dirty_carpet_diff_1k.jpg",
            "roughness": "res://assets/textures/dirty_carpet/dirty_carpet_rough_1k.jpg",
            "tint": Color(0.94, 0.90, 0.74),
            "scale": 1.6666667
        },
        2: {
            "albedo": "res://assets/textures/terrazzo_tiles/terrazzo_tiles_diff_1k.jpg",
            "roughness": "res://assets/textures/terrazzo_tiles/terrazzo_tiles_rough_1k.jpg",
            "tint": Color(0.83, 0.89, 0.91),
            "scale": 0.5
        },
        3: {
            "albedo": "res://assets/textures/wood_floor_worn/wood_floor_worn_diff_1k.jpg",
            "roughness": "res://assets/textures/wood_floor_worn/wood_floor_worn_rough_1k.jpg",
            "tint": Color(0.90, 0.86, 0.81),
            "scale": 0.5
        },
        4: {
            "albedo": "res://assets/textures/concrete_floor/concrete_floor_diff_1k.jpg",
            "roughness": "res://assets/textures/concrete_floor/concrete_floor_rough_1k.jpg",
            "tint": Color(0.82, 0.88, 0.80),
            "scale": 0.4761905
        },
        5: {
            "albedo": "res://assets/textures/concrete_floor_02/concrete_floor_02_diff_1k.jpg",
            "roughness": "res://assets/textures/concrete_floor_02/concrete_floor_02_rough_1k.jpg",
            "tint": Color(0.82, 0.89, 0.93),
            "scale": 0.5
        }
    }

    var floor_materials: Dictionary = {}
    for zone_index in range(6):
        var definition: Dictionary = floor_definitions[zone_index]
        var albedo_path := String(definition["albedo"])
        var roughness_path := String(definition["roughness"])
        if not ResourceLoader.exists(albedo_path) or not ResourceLoader.exists(roughness_path):
            push_warning("PBR floor maps are missing for zone %d." % zone_index)
            continue
        var albedo := load(albedo_path) as Texture2D
        var roughness := load(roughness_path) as Texture2D
        if albedo == null or roughness == null:
            push_warning("PBR floor maps failed to load for zone %d." % zone_index)
            continue
        var tint: Color = definition["tint"]
        var scale: float = float(definition["scale"])
        floor_materials[zone_index] = _make_triplanar_material(albedo, roughness, tint, scale)

    var pool_floor_names: Array[String] = [
        "RearFloorSlab", "FrontFloorSlab", "WestMiddleSlab",
        "CenterMiddleSlab", "EastMiddleSlab", "CorridorFloor"
    ]
    var pool_wall_names: Array[String] = [
        "WestWall", "EastWall", "EntryWall", "BackWallLeft",
        "BackWallRight", "BackWallAboveGate", "Ceiling",
        "CorridorWestWall", "CorridorEastWall", "CorridorCeiling"
    ]

    var applied_floor := 0
    var applied_wall := 0
    for item in _main.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := item as MeshInstance3D
        if not mesh_instance.has_meta("architectural_size"):
            continue
        var parent_name := String(mesh_instance.get_parent().name)

        if pool_floor_names.has(parent_name):
            if floor_materials.has(0):
                mesh_instance.material_override = floor_materials[0]
                applied_floor += 1
            continue
        if parent_name.ends_with("PoolBottom"):
            if floor_materials.has(0):
                mesh_instance.material_override = floor_materials[0]
                applied_floor += 1
            continue
        if parent_name.contains("PoolWall") or pool_wall_names.has(parent_name):
            if wall_materials.has(0):
                mesh_instance.material_override = wall_materials[0]
                applied_wall += 1
            continue

        for zone_index in range(1, 6):
            if parent_name == "ZoneFloor_%d" % zone_index:
                if floor_materials.has(zone_index):
                    mesh_instance.material_override = floor_materials[zone_index]
                    applied_floor += 1
                break

            var zone_walls: Array[String] = [
                "ZoneCeiling_%d" % zone_index,
                "ZoneWestWall_%d" % zone_index,
                "ZoneEastWall_%d" % zone_index,
                "ZoneRearWall_%d" % zone_index,
                "ZoneFrontWall_%d" % zone_index,
                "ZoneRearLintel_%d" % zone_index,
                "ZoneFrontLintel_%d" % zone_index
            ]
            if zone_walls.has(parent_name):
                if wall_materials.has(zone_index):
                    mesh_instance.material_override = wall_materials[zone_index]
                    applied_wall += 1
                break

    print("Campaign PBR applied: ", applied_floor, " floors and ", applied_wall, " walls.")

func _apply_maze_pbr() -> void:
    var floor_albedo_path := "res://assets/textures/concrete_floor_02/concrete_floor_02_diff_1k.jpg"
    var floor_rough_path := "res://assets/textures/concrete_floor_02/concrete_floor_02_rough_1k.jpg"
    var wall_albedo_path := "res://assets/textures/concrete_wall_001/concrete_wall_001_diff_1k.jpg"
    var wall_rough_path := "res://assets/textures/concrete_wall_001/concrete_wall_001_rough_1k.jpg"
    if not ResourceLoader.exists(floor_albedo_path) or not ResourceLoader.exists(floor_rough_path):
        push_warning("Maze concrete floor maps are missing.")
        return
    if not ResourceLoader.exists(wall_albedo_path) or not ResourceLoader.exists(wall_rough_path):
        push_warning("Maze concrete wall maps are missing.")
        return
    var floor_albedo := load(floor_albedo_path) as Texture2D
    var floor_roughness := load(floor_rough_path) as Texture2D
    var wall_albedo := load(wall_albedo_path) as Texture2D
    var wall_roughness := load(wall_rough_path) as Texture2D
    if floor_albedo == null or floor_roughness == null or wall_albedo == null or wall_roughness == null:
        push_warning("Maze PBR textures failed to load.")
        return
    var floor_material := _make_triplanar_material(
        floor_albedo, floor_roughness, Color(0.78, 0.86, 0.88), 0.40
    )
    var wall_material := _make_triplanar_material(
        wall_albedo, wall_roughness, Color(0.66, 0.76, 0.81), 0.50
    )
    var applied_floor := 0
    var applied_walls := 0
    for item in _main.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := item as MeshInstance3D
        var parent_name := String(mesh_instance.get_parent().name)
        if parent_name in ["MazeGrandFloor", "MazeEntryApron", "MazeExitApproach"]:
            mesh_instance.material_override = floor_material
            applied_floor += 1
        elif parent_name.begins_with("MazeWall_N_") or parent_name.begins_with("MazeWall_W_") or parent_name.begins_with("MazeWall_E_") or parent_name.begins_with("MazeWall_S_"):
            mesh_instance.material_override = wall_material
            applied_walls += 1
    print("Huge maze PBR applied: ", applied_floor, " floors, ", applied_walls, " walls.")

func _process(_delta: float) -> void:
    if _water_materials.is_empty():
        return
    var player := _main.get_node_or_null("Player") as CharacterBody3D
    if player == null:
        return
    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    var disturbance := clampf(speed / 4.5, 0.0, 1.0) if bool(player.get("swimming")) else 0.0
    for material in _water_materials:
        material.set_shader_parameter("player_position", player.global_position)
        material.set_shader_parameter("disturbance", disturbance)
