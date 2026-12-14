extends Node2D

@export var next_level: PackedScene
@export var win_hold_duration: float = 0.3
@export var starting_crank: float = 0.0

@export_group("Transition Quote")
@export var quote_lines: Array[QuoteLine]
@export var quote_author: String = "Person 1"
@export var author_duration: float = 2.0


@onready var static_walls: TileMapLayer = $StaticWallLayer
@onready var goal_marker: Marker2D = $GoalMarker
@onready var player: Node2D = $Player

var crank: float

var grid: Dictionary = {}
var goal_cell: Vector2i

var win_timer := 0.0 # win when win_timer >= win_hold_duration
var level_completed := false


func _ready() -> void:
	crank = starting_crank
	
	for cell in static_walls.get_used_cells():
		grid[cell] = ["WALL"]
		
	goal_cell = world_to_grid(goal_marker.global_position)
	
	for node in get_tree().get_nodes_in_group("pushable"):
		node.setup(self, world_to_grid(node.global_position))
		_register_pushable(node)
		
	for wall in get_tree().get_nodes_in_group("extendable_wall"):
		wall.setup(self)

func _physics_process(delta: float) -> void:
	var pushables := get_tree().get_nodes_in_group("pushable")
	pushables.sort_custom(func(a, b): return a.global_position.y > b.global_position.y)
	
	for node in pushables:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
			
		# horizontal movement
		if not is_equal_approx(node.global_position.x, node.target_x):
			node.global_position.x = move_toward(node.global_position.x, node.target_x, Global.MOVE_SPEED * delta)
		else:
			node.global_position.x = node.target_x
			
		# Vertical movement: upward wall lift OR gravity / downward wall push
		_unregister_pushable(node)
		
		if node.lift_target_y > -INF:
			node.global_position.y = move_toward(node.global_position.y, node.lift_target_y, Global.MOVE_SPEED * delta)
			if is_equal_approx(node.global_position.y, node.lift_target_y):
				node.global_position.y = node.lift_target_y
				node.lift_target_y = -INF
				node.y_offset = 0.0
			else:
				node.y_offset = node.global_position.y - (node.grid_pos.y * Global.TILE_SIZE)
		else:
			var dy: float = node.get_fall_speed() * delta
			var desired_y: float = node.global_position.y + dy
			var max_allowed_y: float = _get_floor_limit_y(node)
			
			# If `node` was a CoffeeBean collected during _get_floor_limit_y, stop immediately
			if not is_instance_valid(node) or node.is_queued_for_deletion():
				continue
				
			node.global_position.y = minf(desired_y, max_allowed_y)
			
			if node.push_down_target_y > -INF and node.global_position.y >= node.push_down_target_y - 0.01:
				node.push_down_target_y = -INF
				
			var new_row := floori(node.global_position.y / Global.TILE_SIZE)
			node.grid_pos.y = new_row
			node.y_offset = node.global_position.y - (new_row * Global.TILE_SIZE)
			
			if is_zero_approx(node.y_offset):
				node.y_offset = 0.0
				node.global_position.y = new_row * Global.TILE_SIZE
				node.push_down_target_y = -INF
				
		_register_pushable(node)

	
	_update_win_timer(delta)


func _get_floor_limit_y(node: Node2D) -> float:
	var below_cell: Vector2i = node.grid_pos + Vector2i.DOWN
	var base_row_y: float = node.grid_pos.y * Global.TILE_SIZE
	
	if not grid.has(below_cell):
		return base_row_y + Global.TILE_SIZE
		
	var limit_y: float = base_row_y + Global.TILE_SIZE
	for occ in grid[below_cell].duplicate():
		if _is_coffee_bean(occ):
			# If node has fallen down to touch the coffee bean:
			if node.global_position.y >= occ.global_position.y - Global.TILE_SIZE - 1.0:
				if node == player:
					occ.collect(self)
				else:
					occ.crush(self)
				continue
			limit_y = minf(limit_y, occ.global_position.y - Global.TILE_SIZE)
		elif _is_pushable(occ):
			if _is_coffee_bean(node) and occ == player and node.global_position.y >= occ.global_position.y - Global.TILE_SIZE - 1.0:
				node.collect(self)
				return limit_y
			limit_y = minf(limit_y, occ.global_position.y - Global.TILE_SIZE)
		else:
			limit_y = minf(limit_y, base_row_y)
			
	return limit_y

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset"):
		var current_zoom = $Camera.zoom.x
		SceneTransition.restart_level(current_zoom)


# Grid Stuff Helpers
func _is_pushable(occ: Variant) -> bool:
	return occ is Node2D and occ.is_in_group("pushable")

func _is_supported_rider(occ: Variant) -> bool:
	return _is_pushable(occ) and occ.y_offset == 0.0 and occ.lift_target_y == -INF

func _register_pushable(node: Node2D) -> void:
	_add_occupant(node.grid_pos, node)
	if node.y_offset > 0.0:
		_add_occupant(node.grid_pos + Vector2i.DOWN, node)

func _unregister_pushable(node: Node2D) -> void:
	_remove_occupant(node.grid_pos, node)
	if node.y_offset > 0.0:
		_remove_occupant(node.grid_pos + Vector2i.DOWN, node)

func _add_occupant(cell: Vector2i, occ: Variant) -> void:
	if is_cell_free(cell):
		grid[cell] = []
	if not grid[cell].has(occ):
		grid[cell].append(occ)

func _remove_occupant(cell: Vector2i, occ: Variant) -> void:
	if grid.has(cell):
		grid[cell].erase(occ)
		if grid[cell].is_empty():
			grid.erase(cell)

func _is_coffee_bean(occ: Variant) -> bool:
	return is_instance_valid(occ) and occ is Node2D and occ.is_in_group("coffee_bean") and not occ.is_consumed

func remove_pushable_entity(node: Node2D) -> void:
	_unregister_pushable(node)
	node.remove_from_group("pushable")
	if node.is_in_group("coffee_bean"):
		node.remove_from_group("coffee_bean")

func set_solid_cell(cell: Vector2i, solid_occ: Variant) -> void:
	_add_occupant(cell, solid_occ)

func clear_solid_cell(cell: Vector2i, solid_occ: Variant) -> void:
	_remove_occupant(cell, solid_occ)

func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / Global.TILE_SIZE), floori(world_pos.y / Global.TILE_SIZE))

func grid_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell * Global.TILE_SIZE)

func is_cell_free(cell: Vector2i) -> bool:
	return not grid.has(cell)



# Horizontal Wall Extension / Retraction (I swear if the recursion is still wrong im gonna cry)
func execute_horizontal_wall_step(
	has_front_push: bool,
	front_push_cell: Vector2i,
	rider_support_cells: Array[Vector2i],
	push_dir: Vector2i
) -> bool:
	var move_set: Array[Node2D] = []
	
	# front push (blocks the wall step if obstructed)
	if has_front_push:
		if not _resolve_horizontal_push(front_push_cell, push_dir, move_set, null, [], true):
			return false
			
	# for riders directly on top of moving wall segments
	for support in rider_support_cells:
		_try_collect_riders_above(support, push_dir, move_set)
		
	# recursively collect riders stacked above every moving pushable (bottom-to-top)
	var i := 0
	while i < move_set.size():
		var base_box: Node2D = move_set[i]
		i += 1
		if _is_supported_rider(base_box):
			_try_collect_riders_above(base_box.grid_pos, push_dir, move_set)
			
	# Sort end-to-start in `push_dir` (this was the cause of the double-sliding)
	move_set.sort_custom(func(a, b): return (a.grid_pos.x * push_dir.x) > (b.grid_pos.x * push_dir.x))
	
	for node in move_set:
		_unregister_pushable(node)
		
	for node in move_set:
		node.grid_pos += push_dir
		node.set_horizontal_target(node.grid_pos.x)
		_register_pushable(node)
	return true


func _try_collect_riders_above(support_cell: Vector2i, push_dir: Vector2i, move_set: Array[Node2D]) -> void:
	var above := support_cell + Vector2i.UP
	if is_cell_free(above):
		return
	for occ in grid[above]:
		if _is_supported_rider(occ) and not move_set.has(occ):
			var branch: Array[Node2D] = []
			if _resolve_horizontal_push(occ.grid_pos, push_dir, branch, null, move_set):
				for b in branch:
					if not move_set.has(b):
						move_set.append(b)

func _resolve_horizontal_push(
	cell: Vector2i,
	push_dir: Vector2i,
	branch: Array[Node2D],
	pusher_node: Node2D,
	committed: Array[Node2D] = [],
	is_direct_push: bool = false
) -> bool:
	if is_cell_free(cell):
		return true
		
	var occupants: Array = grid[cell].duplicate()
	for occ in occupants:
		if not _is_pushable(occ):
			return false
			
		if branch.has(occ) or committed.has(occ):
			continue
			
		if pusher_node != null and absf(pusher_node.global_position.y - occ.global_position.y) >= Global.TILE_SIZE - 1.0:
			continue
			
		# if Player is being pushed into a Coffee Bean -> collect the bean and allow Player to enter `cell`
		if pusher_node == player and _is_coffee_bean(occ):
			occ.collect(self)
			continue
			
		# if Coffee Bean is being pushed into the Player -> collect the bean!
		if _is_coffee_bean(pusher_node) and occ == player:
			pusher_node.collect(self)
			branch.erase(pusher_node)
			return true
			
		# if Coffee Bean itself is being pushed sideways
		if _is_coffee_bean(occ):
			var test_branch: Array[Node2D] = branch.duplicate()
			test_branch.append(occ)
			var covered: Array[Vector2i] = [occ.grid_pos]
			if occ.y_offset > 0.0:
				covered.append(occ.grid_pos + Vector2i.DOWN)
				
			var can_slide := true
			for c in covered:
				if not _resolve_horizontal_push(c + push_dir, push_dir, test_branch, occ, committed):
					can_slide = false
					break
					
			if can_slide:
				for item in test_branch:
					if is_instance_valid(item) and not branch.has(item):
						branch.append(item)
				continue
			else:
				occ.crush(self)
				continue
				
		branch.append(occ)
		
		var covered: Array[Vector2i] = [occ.grid_pos]
		if occ.y_offset > 0.0:
			covered.append(occ.grid_pos + Vector2i.DOWN)
			
		for c in covered:
			if not _resolve_horizontal_push(c + push_dir, push_dir, branch, occ, committed, true):
				return false
				
	if is_direct_push and grid.has(cell):
		for occ in grid[cell]:
			if occ is Node2D and occ.is_in_group("player"):
				occ.face_horizontal(push_dir.x)
				# increase crank
				crank += 1
				print("current crank: ", crank)
				
	return true




# Vertical Wall Extension (Upward Catch/Lift & Downward Push)
func try_push_vertical(cell: Vector2i, push_dir: Vector2i) -> bool:
	var lift_chain: Array[Node2D] = []
	var catch_only: Array[Node2D] = []
	var push_down_only: Array[Node2D] = []
	
	if not _collect_vertical_push(cell, push_dir, lift_chain, catch_only, push_down_only):
		return false
		
	for node in lift_chain:
		_unregister_pushable(node)
	for node in catch_only:
		_unregister_pushable(node)
	for node in push_down_only:
		_unregister_pushable(node)
		
	for node in catch_only:
		node.y_offset = 0.0
		node.lift_target_y = -INF
		node.push_down_target_y = -INF
		node.global_position.y = node.grid_pos.y * Global.TILE_SIZE
		_register_pushable(node)
		
	for node in push_down_only:
		if node.y_offset == 0.0:
			node.y_offset = 0.01
			node.global_position.y = (node.grid_pos.y * Global.TILE_SIZE) + 0.01
		node.set_vertical_push_down_target(node.grid_pos.y + 1)
		_register_pushable(node)
		
	for node in lift_chain:
		node.grid_pos += push_dir
		node.push_down_target_y = -INF
		node.y_offset = node.global_position.y - (node.grid_pos.y * Global.TILE_SIZE)
		node.set_vertical_lift_target(node.grid_pos.y)
		_register_pushable(node)
		
	return true


func _collect_vertical_push(
	cell: Vector2i,
	push_dir: Vector2i,
	lift_chain: Array[Node2D],
	catch_only: Array[Node2D],
	push_down_only: Array[Node2D]
) -> bool:
	if is_cell_free(cell):
		return true
		
	for occ in grid[cell]:
		if not _is_pushable(occ):
			return false
			
		if lift_chain.has(occ) or catch_only.has(occ) or push_down_only.has(occ):
			continue
			
		if push_dir == Vector2i.UP and occ.y_offset > 0.0 and cell == occ.grid_pos + Vector2i.DOWN:
			catch_only.append(occ)
			continue
			
		if push_dir == Vector2i.DOWN:
			if _is_coffee_bean(occ):
				var down_test: Array[Node2D] = []
				if cell == occ.grid_pos and not _collect_vertical_push(cell + Vector2i.DOWN, push_dir, lift_chain, catch_only, down_test):
					occ.crush(self)
					continue
			push_down_only.append(occ)
			if cell == occ.grid_pos:
				if not _collect_vertical_push(cell + Vector2i.DOWN, push_dir, lift_chain, catch_only, push_down_only):
					return false
			continue
			
		if _is_coffee_bean(occ):
			var up_test: Array[Node2D] = []
			if not _collect_vertical_push(occ.grid_pos + Vector2i.UP, push_dir, up_test, catch_only, push_down_only):
				occ.crush(self)
				continue

			
		lift_chain.append(occ)
		if not _collect_vertical_push(occ.grid_pos + Vector2i.UP, push_dir, lift_chain, catch_only, push_down_only):
			return false
			
	return true

func modify_crank(modify_amt: float) -> void:
	crank += modify_amt
	print("current crank: ", crank)

func _update_win_timer(delta: float) -> void:
	if level_completed:
		return
	
	if player.grid_pos == goal_cell:
		win_timer += delta
		if win_timer >= win_hold_duration:
			level_completed = true
			var current_zoom = $Camera.zoom.x
			if next_level:
				SceneTransition.change_scene(next_level, quote_lines, quote_author, current_zoom, 0.5, author_duration)
			else:
				print("no next level found!")
	else:
		win_timer = 0.0
