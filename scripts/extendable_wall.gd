@tool
extends Node2D

enum Axis { HORIZONTAL, VERTICAL }

@export var axis: Axis = Axis.HORIZONTAL:
	set(value):
		axis = value
		_update_orientation()
@export var direction: int = 1: # 1 = Right/Down, -1 = Left/Up
	set(value):
		direction = 1 if value >= 0 else -1
		_update_orientation()
@export var max_length: int = 4: # Total cells including base
	set(value):
		max_length = maxi(1, value)
		_update_length_ui()
@export var starting_length: int = 1:
	set(value):
		starting_length = clampi(value, 1, max_length)
		if Engine.is_editor_hint():
			current_length = starting_length
			_set_visual_target(true)
		_update_length_ui()


var current_length: int = 1
var is_dragging: bool = false
var is_hovered: bool = false
var occupied_cells: Array[Vector2i] = []
var grid_manager: Node2D

var target_head_pos: Vector2 = Vector2.ZERO
var is_moving_visual: bool = false

var cooldown: float = 0.0

@onready var head: Area2D = $Head
@onready var head_sprite: Sprite2D = $Head/Sprite2D
@onready var body: Control = $Body
@onready var length_label: Label = $LengthLabel
@onready var track_overlay: Node2D = $TrackOverlay

const SFX_MOVE = preload("res://audio/Push.wav")

func _ready() -> void:
	track_overlay.z_index = 100
	if not track_overlay.draw.is_connected(_on_track_overlay_draw):
		track_overlay.draw.connect(_on_track_overlay_draw)
		
	current_length = clampi(starting_length, 1, max_length)
	_update_orientation()
	_update_length_ui()
	
	if Engine.is_editor_hint():
		_set_visual_target(true)
		track_overlay.queue_redraw()
		return
		
	add_to_group("extendable_wall")
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	length_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	length_label.pivot_offset = Vector2(Global.HALF_TILE, Global.HALF_TILE)
	length_label.z_index = 2
	head.z_index = 1
	head.input_event.connect(_on_head_input_event)
	head.mouse_entered.connect(_on_head_mouse_entered)
	head.mouse_exited.connect(_on_head_mouse_exited)



func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(length_label):
		return
		
	var cam := get_viewport().get_camera_2d()
	if cam:
		var min_effective_zoom := 0.25
		var scale_factor := maxf(1.0, min_effective_zoom / cam.zoom.x)
		length_label.scale = Vector2(scale_factor, scale_factor)


func setup(manager: Node2D) -> void:
	grid_manager = manager
	rotation = 0.0
	scale = Vector2.ONE
	current_length = clampi(starting_length, 1, max_length)
	
	var base_cell = grid_manager.world_to_grid(global_position)
	global_position = grid_manager.grid_to_world(base_cell)
	
	var dir_vec := Vector2i(direction, 0) if axis == Axis.HORIZONTAL else Vector2i(0, direction)
	occupied_cells.clear()
	for i in range(current_length):
		var cell = base_cell + dir_vec * i
		occupied_cells.append(cell)
		grid_manager.set_solid_cell(cell, self)
		
	_set_visual_target(true)
	_update_length_ui()


func _update_orientation() -> void:
	if not is_node_ready():
		return
		
	var angle_deg := 0.0
	if axis == Axis.HORIZONTAL:
		angle_deg = 0.0 if direction == 1 else 180.0
	else:
		angle_deg = 90.0 if direction == 1 else -90.0
		
	# rotate head sprite around center of head tile
	head_sprite.centered = true
	head_sprite.position = Vector2(Global.HALF_TILE, Global.HALF_TILE)
	head_sprite.rotation_degrees = angle_deg
	
	# rotate body around center if not it looks weird
	body.position = Vector2.ZERO
	body.pivot_offset = Vector2(Global.HALF_TILE, Global.HALF_TILE)
	body.rotation_degrees = angle_deg
	_sync_body_to_head()
	_update_length_ui()


func _update_length_ui() -> void:
	if is_node_ready() and length_label:
		length_label.text = "%d/%d" % [current_length, max_length]
	if is_instance_valid(track_overlay):
		track_overlay.queue_redraw()



func _on_track_overlay_draw() -> void:
	# Show the ghost track in the editor or while hovering/dragging the head
	if not (Engine.is_editor_hint() or is_hovered or is_dragging):
		return
		
	var dir_vec := Vector2(direction, 0) if axis == Axis.HORIZONTAL else Vector2(0, direction)
	for step in range(current_length, max_length):
		var cell_pos := dir_vec * (step * Global.TILE_SIZE)
		var rect := Rect2(cell_pos + Vector2(50, 50), Vector2(Global.TILE_SIZE - 100, Global.TILE_SIZE - 100))
		track_overlay.draw_rect(rect, Color(0.275, 1.0, 0.067, 0.655), false, 15.0, true)


func _on_head_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		is_dragging = true
		if is_instance_valid(track_overlay): 
			track_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if is_dragging and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		is_dragging = false
		if is_instance_valid(track_overlay): 
			track_overlay.queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not grid_manager:
		return
		
	if is_moving_visual:
		head.position = head.position.move_toward(target_head_pos, Global.MOVE_SPEED * delta)
		if head.position.is_equal_approx(target_head_pos):
			head.position = target_head_pos
			is_moving_visual = false
		_sync_body_to_head()
		
	if is_moving_visual or not is_dragging:
		return

	var local_mouse := get_local_mouse_position()
	var centered_offset := (local_mouse.x - Global.HALF_TILE) if axis == Axis.HORIZONTAL else (local_mouse.y - Global.HALF_TILE)
	var target_steps := roundi((centered_offset * direction) / Global.TILE_SIZE) + 1
	var clamped_length := clampi(target_steps, 1, max_length)
	
	if cooldown > 0.0:
		cooldown -= delta
		return
	
	if clamped_length > current_length:
		if _try_step(1):
			Global.play_sfx(SFX_MOVE, 0.05, -15.0)
			cooldown = 0.03
	elif clamped_length < current_length:
		if _try_step(-1):
			Global.play_sfx(SFX_MOVE, 0.05, -15.0)
			cooldown = 0.03


func _try_step(delta_length: int) -> bool:
	var dir_vec := Vector2i(direction, 0) if axis == Axis.HORIZONTAL else Vector2i(0, direction)
	
	if delta_length == 1:
		var old_tip: Vector2i = occupied_cells.back()
		var next_cell := old_tip + dir_vec
		
		if axis == Axis.HORIZONTAL:
			var riders: Array = occupied_cells.duplicate()
			if not grid_manager.execute_horizontal_wall_step(true, next_cell, riders, dir_vec):
				return false
		else:
			if not grid_manager.try_push_vertical(next_cell, dir_vec):
				return false
				
		occupied_cells.append(next_cell)
		grid_manager.set_solid_cell(next_cell, self)
		current_length += 1
		_set_visual_target(false)
		_update_length_ui()
		return true
		
	elif delta_length == -1 and current_length > 1:
		var old_tip: Vector2i = occupied_cells.pop_back()
		grid_manager.clear_solid_cell(old_tip, self)
		current_length -= 1
		
		if axis == Axis.HORIZONTAL:
			var retract_dir := -dir_vec
			var riders: Array[Vector2i] = [old_tip]
			for i in range(0, occupied_cells.size()):
				riders.append(occupied_cells[i])
			grid_manager.execute_horizontal_wall_step(false, Vector2i.ZERO, riders, retract_dir)
			
		_set_visual_target(false)
		_update_length_ui()
		return true
		
	return false


func _set_visual_target(instant: bool) -> void:
	if not is_node_ready():
		return
	
	var tip_offset := (current_length - 1) * Global.TILE_SIZE
	target_head_pos = Vector2(tip_offset * direction, 0) if axis == Axis.HORIZONTAL else Vector2(0, tip_offset * direction)
		
	if instant:
		head.position = target_head_pos
		is_moving_visual = false
		_sync_body_to_head()
	else:
		is_moving_visual = true


func _sync_body_to_head() -> void:
	if not is_node_ready():
		return
	
	var span: float = absf(head.position.x) if axis == Axis.HORIZONTAL else absf(head.position.y)
	body.visible = span > 0.5
	body.size = Vector2(span, Global.TILE_SIZE)
	
	if length_label:
		length_label.position = head.position #+ Vector2(0, -67)


func _on_head_mouse_entered() -> void:
	is_hovered = true
	if is_instance_valid(track_overlay): 
			track_overlay.queue_redraw()

func _on_head_mouse_exited() -> void:
	is_hovered = false
	if is_instance_valid(track_overlay): 
			track_overlay.queue_redraw()
