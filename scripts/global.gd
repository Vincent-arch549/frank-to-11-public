extends Node

const TILE_SIZE: int = 256 # DON'T TOUCH ANYMORE
const HALF_TILE: float = TILE_SIZE * 0.5

const STEP_DURATION: float = 0.04 # Seconds to move 1 full tile
const MOVE_SPEED: float = TILE_SIZE / STEP_DURATION # Pixels per second

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.keycode == KEY_ESCAPE and (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)) or (event.keycode == KEY_ENTER and event.alt_pressed):
			toggle_fullscreen()

func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

var music_player: AudioStreamPlayer

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.process_mode = Node.PROCESS_MODE_ALWAYS # if not it stops during the transitions
	music_player.bus = "Music"
	music_player.volume_db = -6.0
	music_player.finished.connect(music_player.play)
	add_child(music_player)

	play_music(preload("res://audio/GameMusic.wav"))

func play_music(stream: AudioStream) -> void:
	# no restart if it's already playing
	if music_player.stream == stream and music_player.playing:
		return
	music_player.stream = stream
	music_player.play()

func stop_music() -> void:
	music_player.stop()

func play_sfx(stream: AudioStream, pitch_variance: float = 0.05, volume_db: float = 0.0) -> void:
	if not stream:
		return
		
	var sfx := AudioStreamPlayer.new()
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	sfx.bus = "SFX"
	sfx.stream = stream
	sfx.volume_db = volume_db
	if pitch_variance > 0.0:
		sfx.pitch_scale = randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
		
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
