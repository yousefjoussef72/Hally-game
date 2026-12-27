extends Node
# THE STILL HOUR 3.2 — procedural materials, water response, sound and atmosphere

const TILE := """shader_type spatial;
render_mode cull_disabled;
uniform vec3 tone : source_color;
uniform float size = 0.6;
uniform float paper = 0.0;
varying vec3 world_pos;
varying vec3 world_normal;
float hash2(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash2(i);
    float b = hash2(i + vec2(1.0, 0.0));
    float c = hash2(i + vec2(0.0, 1.0));
    float d = hash2(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
    vec2 p = abs(world_normal.y) > 0.5 ? world_pos.xz : (abs(world_normal.x) > 0.5 ? world_pos.zy : world_pos.xy);
    vec2 cell = p / max(size, 0.08);
    vec2 f = fract(cell);
    float seam_x = 1.0 - smoothstep(0.018, 0.045, min(f.x, 1.0 - f.x));
    float seam_y = 1.0 - smoothstep(0.018, 0.045, min(f.y, 1.0 - f.y));
    float grout = max(seam_x, seam_y);
    float tile_variation = hash2(floor(cell)) * 0.16;
    float fine_grain = noise2(p * 17.0) * 0.045 + noise2(p * 4.2) * 0.07;
    float mottling = noise2(p * 0.72 + vec2(3.1, 8.7));
    float worn_edge = 1.0 - smoothstep(0.02, 0.28, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
    vec3 tile_color = tone * (0.82 + tile_variation + fine_grain);
    tile_color *= 0.92 + mottling * 0.12;
    tile_color = mix(tile_color, tile_color * 0.70, worn_edge * 0.12);
    float paper_lines = 0.92 + 0.08 * step(0.5, fract(p.x * 3.4));
    tile_color = mix(tile_color, tile_color * paper_lines, paper);
    tile_color = mix(tile_color, tone * 0.34, grout * 0.72);
    float dampness = (1.0 - smoothstep(0.0, 1.6, world_pos.y)) * (1.0 - paper);
    float stains = smoothstep(0.62, 0.88, noise2(p * 0.38 + vec2(19.0, 4.0))) * 0.18;
    ALBEDO = tile_color * (1.0 - dampness * 0.16 - stains);
    ROUGHNESS = mix(0.86, 0.24, dampness);
    METALLIC = 0.02;
}"""

const WATER := """shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform vec3 player_pos;
uniform float stir = 0.0;
varying vec3 wp;
void vertex(){
 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 float d=distance(wp.xz,player_pos.xz);
 VERTEX.y += sin(wp.x*2.1+TIME*0.9)*0.025 + cos(wp.z*2.7-TIME*0.7)*0.02 + sin(d*11.0-TIME*7.0)*0.05*stir*exp(-d*0.9);
}
void fragment(){
 float l = sin(wp.x*5.0+sin(wp.z*3.0+TIME))*sin(wp.z*5.0+sin(wp.x*3.0-TIME*0.8));
 float fr = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
 ALBEDO = mix(vec3(0.02,0.2,0.24), vec3(0.3,0.62,0.64), fr);
 EMISSION = vec3(0.1,0.35,0.33)*pow(abs(l),6.0)*0.35;
 ROUGHNESS = 0.05; METALLIC = 0.2;
 ALPHA = mix(0.48,0.92,fr);
}"""

var main: Node3D
var waters: Array[ShaderMaterial] = []
var steps: AudioStreamPlayer
var step_clock := 0.0
var warned := false
var cache := {}

func _ready() -> void:
	main = get_parent()
	_restyle(main)
	_atmosphere()
	_sound()
	_puzzle()
	var pool_expansion: Node = load("res://scripts/pool_expansion.gd").new()
	main.add_child(pool_expansion)
	var visual_upgrade: Node = load("res://scripts/visual_upgrade.gd").new()
	visual_upgrade.name = "VisualUpgrade"
	main.add_child(visual_upgrade)

func _restyle(node: Node) -> void:
	for child in node.get_children():
		_restyle(child)
	if not node is MeshInstance3D:
		return
	var m := node as MeshInstance3D
	var owner_name := String(m.get_parent().name)
	if String(m.name).ends_with("WaterSurface"):
		var plane := m.mesh as PlaneMesh
		plane.subdivide_width = 48
		plane.subdivide_depth = 48
		var shader := Shader.new()
		shader.code = WATER
		var wm := ShaderMaterial.new()
		wm.shader = shader
		m.material_override = wm
		waters.append(wm)
		return
	var big := false
	if m.has_meta("architectural_size"):
		var architecture_dims: Vector3 = m.get_meta("architectural_size")
		big = maxf(architecture_dims.x, maxf(architecture_dims.y, architecture_dims.z)) >= 5.0
	elif m.mesh is CylinderMesh:
		big = (m.mesh as CylinderMesh).height > 5.0
	var old := m.material_override as StandardMaterial3D
	if not big or old == null or owner_name.contains("Gate"):
		return
	var zone := clampi(roundi(-m.global_position.z / 47.0), 0, 5)
	var paper := 1.0 if zone == 1 or zone == 3 else 0.0
	var key := str(old.albedo_color) + str(paper)
	if not cache.has(key):
		var shader := Shader.new()
		shader.code = TILE
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("tone", old.albedo_color)
		mat.set_shader_parameter("paper", paper)
		mat.set_shader_parameter("size", 1.2 if zone == 2 or zone == 5 else 0.55)
		cache[key] = mat
	m.material_override = cache[key]

func _atmosphere() -> void:
	for child in main.get_children():
		if child is WorldEnvironment:
			var env: Environment = child.environment
			env.ambient_light_energy = 0.34
			env.fog_density = 0.018
			env.glow_enabled = true
			env.glow_intensity = 0.52
			env.adjustment_enabled = true
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 0.78

func _sound() -> void:
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Hall")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.85
	reverb.wet = 0.45
	AudioServer.add_bus_effect(bus, reverb)
	var data := PackedByteArray()
	data.resize(5000)
	var low := 0.0
	for i in 2500:
		low = lerpf(low, randf_range(-1.0, 1.0), 0.25)
		data.encode_s16(i * 2, int(low * exp(-i / 400.0) * 20000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = data
	steps = AudioStreamPlayer.new()
	steps.stream = wav
	steps.bus = "Hall"
	steps.volume_db = -8.0
	add_child(steps)

func _clue(text: String, pos: Vector3, rot: Vector3) -> void:
	var label: Label3D = main.call("_add_label", "Clue", text, pos, 26, Color(0.75, 0.88, 0.85))
	label.rotation = rot
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD

func _puzzle() -> void:
	# The written answer is gone. Order must be deduced from three places.
	var old := main.get_node_or_null("OrderClue")
	if old:
		old.queue_free()
	for label in main.find_children("Zone*", "Label3D", true, false):
		if String(label.name).begins_with("ZoneClue") or String(label.name).begins_with("ZoneTitle"):
			label.rotation.y = PI
	for n in ["ClockNine", "WallNote"]:
		var label := main.get_node_or_null(n) as Label3D
		if label:
			label.rotation.y = PI if n == "ClockNine" else 0.0
	_clue("THE TIDE NEVER\nLEADS THE EYE", Vector3(7.5, -2.17, -1.5), Vector3(-PI / 2.0, 0, 0))
	_clue("THE NIGHT LAMP\nWAKES BEFORE\nWHAT SEES", Vector3(14.0, 1.5, -10.94), Vector3(0, PI, 0))
	# Deliberately mirrored: a confirmation for those who look back.
	_clue("WHAT SEES IS NEVER FIRST", Vector3(-6.0, 2.4, 14.68), Vector3.ZERO)

func _process(delta: float) -> void:
	var player: CharacterBody3D = main.get("player")
	if player == null or player.get("intro_active"):
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var swimming: bool = player.get("swimming")
	var running := speed > 4.0
	for w in waters:
		w.set_shader_parameter("player_pos", player.global_position)
		w.set_shader_parameter("stir", clampf(speed * 0.5, 0.15, 1.0) if swimming else 0.0)
	var cam := player.get_node_or_null("CameraPivot/CameraArm/MainCamera") as Camera3D
	if cam:
		cam.fov = lerpf(cam.fov, 76.0 if running else 65.0, delta * 3.0)
	step_clock -= delta
	if speed > 0.6 and step_clock <= 0.0 and (swimming or player.is_on_floor()):
		steps.pitch_scale = randf_range(0.45, 0.6) if swimming else randf_range(0.85, 1.15)
		steps.play()
		step_clock = 0.8 if swimming else (0.3 if running else 0.5)
	# The Listener rule: running is heard, even while you watch it.
	var watcher: Node3D = main.get("watcher")
	if running and watcher and watcher.visible:
		var to_player := player.global_position - watcher.global_position
		to_player.y = 0.0
		if to_player.length() > 5.0:
			watcher.global_position += to_player.normalized() * delta * 0.9
			if not warned:
				warned = true
				main.call("show_status", "Something heard you.", 3.0)
