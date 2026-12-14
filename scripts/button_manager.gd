extends Control
const SFX_LEVEL_COMPLETE = preload("res://audio/LevelComplete.wav")
func _on_start_pressed() -> void:
	Global.play_sfx(SFX_LEVEL_COMPLETE, 0.05, -8.0)
	get_tree().change_scene_to_file("res://scenes/others/Intro.tscn")
	
