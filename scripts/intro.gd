extends Control

@export var fade_duration: float = 1.0
@export var auto_advance_delay: float = 3.0
@export var dimmed_color: Color = Color(0.55, 0.55, 0.55, 1.0)
@export var starting_level: PackedScene

@onready var root_control: Control = self

var panels: Array[CanvasItem] = []
var current_index: int = -1
var active_tween: Tween
var is_fading: bool = false
var is_transitioning_out: bool = false

func _ready() -> void:
	for child in self.get_children():
		if child is CanvasItem:
			child.modulate = Color(1.0, 1.0, 1.0, 0.0)
			panels.append(child)
			
	_show_next_panel()




func _input(event: InputEvent) -> void:
	if is_transitioning_out or panels.is_empty():
		return
		
	var advance_pressed := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		advance_pressed = true
	elif event.is_action_pressed("next_panel"):
		advance_pressed = true
		
	if not advance_pressed:
		return
		
	get_viewport().set_input_as_handled()
	
	if is_fading and current_index < panels.size():
		if active_tween:
			active_tween.kill()
		is_fading = false
		panels[current_index].modulate = Color.WHITE
		if current_index > 0:
			panels[current_index - 1].modulate = dimmed_color
		_queue_auto_advance()
	else:
		_show_next_panel()



func _show_next_panel() -> void:
	if active_tween:
		active_tween.kill()
		
	var prev_index := current_index
	current_index += 1
	
	if current_index >= panels.size():
		_finish_intro()
		return
		
	var panel := panels[current_index]
	active_tween = create_tween().set_parallel(true)
	
	# Fade in the new panel
	active_tween.tween_property(panel, "modulate:a", 1.0, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	# grey out the previous panel at the same time
	if prev_index >= 0:
		active_tween.tween_property(panels[prev_index], "modulate", dimmed_color, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	active_tween.finished.connect(_queue_auto_advance)



func _queue_auto_advance() -> void:
	if auto_advance_delay <= 0.0:
		return
	if active_tween:
		active_tween.kill()
	active_tween = create_tween()
	active_tween.tween_interval(auto_advance_delay)
	active_tween.finished.connect(_show_next_panel)


func _finish_intro() -> void:
	if is_transitioning_out:
		return
	is_transitioning_out = true
	if active_tween:
		active_tween.kill()
		
	var out_tween := create_tween()
	out_tween.tween_property(root_control, "modulate:a", 0.0, 0.5)
	out_tween.finished.connect(
		func(): SceneTransition.change_scene(starting_level)
		)
