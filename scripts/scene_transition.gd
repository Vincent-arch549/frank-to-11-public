extends CanvasLayer

@onready var color_rect: ColorRect = $ColorRect
@onready var shader_mat: ShaderMaterial = color_rect.material
@onready var quote_container: VBoxContainer = $CenterContainer/QuoteContainer

@export var line_settings: LabelSettings
@export var author_settings: LabelSettings
@export var max_quote_width: float = 800.0

const SFX_WHOOSH = preload("res://audio/TransitionWhoosh.wav")
const SFX_LEVEL_COMPLETE = preload("res://audio/LevelComplete.wav")

func restart_level(current_zoom: float) -> void:
	color_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	
	# Close iris on current player
	Global.play_sfx(SFX_WHOOSH,0.05,-3.0)
	_update_iris_center(current_zoom)
	var close_tween := create_tween()
	close_tween.tween_method(_set_circle_size, 1.0, 0.0, 0.5).set_trans(Tween.TRANS_SINE)#.set_ease(Tween.EASE_IN_OUT)
	await close_tween.finished
	
	get_tree().reload_current_scene()
	await get_tree().process_frame
	

	Global.play_sfx(SFX_WHOOSH,0.05,-3.0)
	_update_iris_center(current_zoom) # lets just say all levels start with this zoom
	var open_tween := create_tween()
	open_tween.tween_method(_set_circle_size, 0.0, 2.0, 1.0).set_trans(Tween.TRANS_SINE)#.set_ease(Tween.EASE_OUT)
	await open_tween.finished
	
	# Unpause and re-enable mouse input
	get_tree().paused = false
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func change_scene(
	target_scene: PackedScene,
	quote_lines: Array[QuoteLine] = [],
	author: String = "",
	current_zoom: float = 1.0,
	duration: float = 0.5,
	author_duration: float = 2.0
) -> void:
	color_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	
	# Close iris on current player
	if quote_lines:
		Global.play_sfx(SFX_LEVEL_COMPLETE, 0.05, -8.0)
	_update_iris_center(current_zoom)
	var close_tween := create_tween()
	close_tween.tween_method(_set_circle_size, 1.0, 0.0, duration).set_trans(Tween.TRANS_SINE)#.set_ease(Tween.EASE_IN_OUT)
	await close_tween.finished
	
	# Switch to the next level while screen is completely black
	get_tree().change_scene_to_packed(target_scene)
	await get_tree().process_frame

	if not quote_lines.is_empty() or not author.is_empty():
		await _play_quote_sequence(quote_lines, author, author_duration)
	
	# Re-center iris on the new level's player and open the circle
	Global.play_sfx(SFX_WHOOSH,0.05,-3.0)
	_update_iris_center(current_zoom) # lets just say all levels start with this zoom
	var open_tween := create_tween()
	open_tween.tween_method(_set_circle_size, 0.0, 2.0, duration).set_trans(Tween.TRANS_SINE)#.set_ease(Tween.EASE_OUT)
	await open_tween.finished
	
	# unpause and re-enable mouse input
	get_tree().paused = false
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _play_quote_sequence(lines: Array[QuoteLine], author: String, author_duration: float) -> void:
	# clear any leftover labels if they're there for some reason
	for child in quote_container.get_children():
		child.queue_free()
	
	quote_container.modulate.a = 1.0
	var steps: Array[Dictionary] = []
	
	# create centered labels paired with their individual pause durations
	for item in lines:
		if item == null or item.text.is_empty():
			continue
		var lbl := _create_styled_label(item.text, HORIZONTAL_ALIGNMENT_CENTER, line_settings)
		quote_container.add_child(lbl)
		steps.append({ "label": lbl, "delay": item.pause_after })
	
	# make label for the author
	if not author.is_empty():
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0, 12)
		quote_container.add_child(spacer)
		
		var author_lbl := _create_styled_label("— " + author, HORIZONTAL_ALIGNMENT_RIGHT, author_settings)
		quote_container.add_child(author_lbl)
		steps.append({ "label": author_lbl, "delay": author_duration })
	
	# Fade in each line
	for step in steps:
		var lbl: RichTextLabel = step["label"]
		var delay: float = step["delay"]
		
		var line_tween := create_tween()
		line_tween.tween_property(lbl, "modulate:a", 1.0, 1.5)
		
		if delay > 0.0:
			await get_tree().create_timer(delay, true).timeout
	
	# Fade the entire quote block out
	var fade_out := create_tween()
	fade_out.tween_property(quote_container, "modulate:a", 0.0, 0.5)
	await fade_out.finished

func _create_styled_label(text_content: String, align: HorizontalAlignment, settings: LabelSettings) -> RichTextLabel:
	var rtl := RichTextLabel.new()

	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.custom_minimum_size = Vector2(max_quote_width, 0)
	rtl.modulate.a = 0.0
	
	if settings:
		if settings.font:
			rtl.add_theme_font_override("normal_font", settings.font)
		rtl.add_theme_font_size_override("normal_font_size", settings.font_size)
		rtl.add_theme_color_override("default_color", settings.font_color)
		
		if settings.outline_size > 0:
			rtl.add_theme_constant_override("outline_size", settings.outline_size)
			rtl.add_theme_color_override("font_outline_color", settings.outline_color)
			
		if settings.shadow_color.a > 0:
			rtl.add_theme_color_override("font_shadow_color", settings.shadow_color)
			rtl.add_theme_constant_override("shadow_offset_x", int(settings.shadow_offset.x))
			rtl.add_theme_constant_override("shadow_offset_y", int(settings.shadow_offset.y))
	
	var aligned_text := text_content
	match align:
		HORIZONTAL_ALIGNMENT_CENTER:
			aligned_text = "[center]" + text_content + "[/center]"
		HORIZONTAL_ALIGNMENT_RIGHT:
			aligned_text = "[right]" + text_content + "[/right]"
		HORIZONTAL_ALIGNMENT_FILL:
			aligned_text = "[fill]" + text_content + "[/fill]"
			
	rtl.text = aligned_text
	return rtl


func _set_circle_size(value: float) -> void:
	shader_mat.set_shader_parameter("circle_size", value)

func _update_iris_center(current_zoom: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	shader_mat.set_shader_parameter("screen_ratio", viewport_size.x / viewport_size.y)
	
	var player := get_tree().get_first_node_in_group("player")
	if player and player is Node2D:
		var screen_pos: Vector2 = player.get_global_transform_with_canvas().origin + Vector2(Global.HALF_TILE * current_zoom, Global.HALF_TILE * current_zoom)
		var uv_center := (screen_pos / viewport_size).clamp(Vector2.ZERO, Vector2.ONE)
		shader_mat.set_shader_parameter("center", uv_center)
	else:
		shader_mat.set_shader_parameter("center", Vector2(0.5, 0.5))
