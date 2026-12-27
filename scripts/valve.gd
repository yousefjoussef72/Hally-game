extends Node3D

var valve_id: String = ""
var activated: bool = false
var wheel: Node3D

func interact(_player: Node3D) -> void:
	if activated:
		return
	var scene := get_tree().current_scene
	if scene and scene.has_method("try_activate_valve"):
		scene.try_activate_valve(valve_id)

func set_activated(value: bool) -> void:
	if activated == value:
		return
	activated = value
	if wheel:
		wheel.rotation.z = PI if activated else 0.0
	for child in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		if mesh_instance and mesh_instance.has_meta("inactive_material"):
			var active_material: Material = mesh_instance.get_meta("active_material")
			var inactive_material: Material = mesh_instance.get_meta("inactive_material")
			mesh_instance.material_override = active_material if activated else inactive_material
