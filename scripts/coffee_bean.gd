extends "res://scripts/pushable.gd"

@export var crank_bonus: float = -2.0 # Reduces Crank-O-Meter by 2 when collected

var is_consumed: bool = false

func collect(manager: Node2D) -> void:
	if is_consumed:
		return
	is_consumed = true
	manager.modify_crank(crank_bonus)
	print("coffee bean collected")
	manager.remove_pushable_entity(self)
	queue_free()

func crush(manager: Node2D) -> void:
	if is_consumed:
		return
	is_consumed = true
	# spawn crush particles / sound here before freeing
	print("coffee bean crushed")
	manager.remove_pushable_entity(self)
	queue_free()
