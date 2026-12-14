extends Camera2D

@export var pan_speed: float = 2000.0
@export var zoom_step: float = 0.05
@export var min_zoom: float = 0.2
@export var max_zoom: float = 1.0

@export_group("Grid Tile Boundaries")
@export var min_x: int = 0
@export var min_y: int = 0
@export var max_x: int = 12
@export var max_y: int = 8

var bounds_min: Vector2
var bounds_max: Vector2
var is_panning: bool = false


func _ready() -> void:
	bounds_min = Vector2(min_x * Global.TILE_SIZE, min_y * Global.TILE_SIZE)
	bounds_max = Vector2(max_x * Global.TILE_SIZE, max_y * Global.TILE_SIZE)
	
	
	# always start at 0.4 zoom
	#_set_zoom_level(0.4)
	#global_position = (bounds_min + bounds_max) * 0.5
	_clamp_camera()


func _process(delta: float) -> void:
	var input_dir := Vector2.ZERO
	
	if Input.is_action_pressed("cam_left"):
		input_dir.x -= 1.0
	if Input.is_action_pressed("cam_right"):
		input_dir.x += 1.0
	if Input.is_action_pressed("cam_up"):
		input_dir.y -= 1.0
	if Input.is_action_pressed("cam_down"):
		input_dir.y += 1.0
		
	if input_dir != Vector2.ZERO:
		global_position += input_dir.normalized() * (pan_speed / zoom.x) * delta
		_clamp_camera()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			is_panning = event.pressed
			Input.set_default_cursor_shape(Input.CURSOR_DRAG if is_panning else Input.CURSOR_ARROW)
		elif event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_set_zoom_level(zoom.x + zoom_step)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_set_zoom_level(zoom.x - zoom_step)
			print("set zoom to: ", zoom.x)
				
	elif event is InputEventMouseMotion and is_panning:
		global_position -= event.relative / zoom
		_clamp_camera()



func _set_zoom_level(new_zoom: float) -> void:
	var viewport_size := get_viewport_rect().size
	var bounds_size := bounds_max - bounds_min
	
	# Prevent zooming out further than the boundary width or height allows
	var fit_zoom_x := viewport_size.x / bounds_size.x
	var fit_zoom_y := viewport_size.y / bounds_size.y
	var effective_min_zoom := maxf(min_zoom, maxf(fit_zoom_x, fit_zoom_y))
	
	var clamped := clampf(new_zoom, effective_min_zoom, max_zoom)
	zoom = Vector2(clamped, clamped)
	
	# Re-clamp position immediately because zooming out near an edge pushes the view outward
	_clamp_camera()


func _clamp_camera() -> void:
	var half_view := (get_viewport_rect().size * 0.5) / zoom
	var limit_min := bounds_min + half_view
	var limit_max := bounds_max - half_view
	
	# Safety check if bounds are smaller than view on an axis
	if limit_min.x > limit_max.x:
		global_position.x = (bounds_min.x + bounds_max.x) * 0.5
	else:
		global_position.x = clampf(global_position.x, limit_min.x, limit_max.x)
		
	if limit_min.y > limit_max.y:
		global_position.y = (bounds_min.y + bounds_max.y) * 0.5
	else:
		global_position.y = clampf(global_position.y, limit_min.y, limit_max.y)
