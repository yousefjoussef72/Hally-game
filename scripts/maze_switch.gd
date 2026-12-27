extends Node3D

@export var switch_id: String = ""
var object_kind: String = "maze_switch"
var activated: bool = false

func interact(_actor: Node) -> void:
	if activated:
		return
	var controller := get_tree().get_first_node_in_group("game_controller")
	if controller and controller.has_method("try_maze_switch"):
		controller.call("try_maze_switch", switch_id)
