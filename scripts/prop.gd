extends Node3D

var object_id: String = ""
var display_name: String = ""
var object_kind: String = "puzzle"
var zone_index: int = 0
var activated: bool = false

func interact(_player: Node3D) -> void:
	if activated and object_kind == "puzzle":
		return
	var scene := get_tree().current_scene
	if scene and scene.has_method("interact_with_prop"):
		scene.call("interact_with_prop", object_id)

func set_activated(value: bool) -> void:
	activated = value
	var material_color := Color(0.18, 0.82, 0.72) if activated else Color(0.45, 0.56, 0.55)
	for child in find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh:
			var material := StandardMaterial3D.new()
			material.albedo_color = material_color if child.name != "MemoryMesh" else Color(0.75, 0.84, 0.78)
			material.roughness = 0.35
			material.emission_enabled = activated
			material.emission = material_color * 0.4
			mesh.material_override = material
