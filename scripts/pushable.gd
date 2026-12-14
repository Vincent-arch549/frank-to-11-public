extends Node2D

@export var custom_fall_speed: float = 250

var grid_pos: Vector2i
var y_offset: float = 0.0
var target_x: float = 0.0
var lift_target_y: float = -INF # Active when lifted upward by a vertical wall
var push_down_target_y: float = -INF # Active when pushed downward by a vertical wall
var grid_manager: Node2D


func get_fall_speed() -> float:
	var base := custom_fall_speed #if custom_fall_speed >= 0.0 else Global.MOVE_SPEED
	return maxf(base, Global.MOVE_SPEED) if push_down_target_y > -INF else base


func setup(manager: Node2D, start_cell: Vector2i) -> void:
	grid_manager = manager
	grid_pos = start_cell
	y_offset = 0.0
	lift_target_y = -INF
	push_down_target_y = -INF
	global_position = grid_manager.grid_to_world(grid_pos)
	target_x = global_position.x


func set_horizontal_target(new_grid_x: int) -> void:
	target_x = new_grid_x * Global.TILE_SIZE


func set_vertical_lift_target(new_grid_y: int) -> void:
	lift_target_y = new_grid_y * Global.TILE_SIZE


func set_vertical_push_down_target(target_row_y: int) -> void:
	# so the pushable moves at least at wall speed until its top edge reaches `target_row_y`
	push_down_target_y = maxf(push_down_target_y, target_row_y * Global.TILE_SIZE)

func face_horizontal(dir_x: int) -> void:
	if dir_x == 0 or not is_in_group("player"):
		return
	$Sprite2D.flip_h = dir_x > 0
