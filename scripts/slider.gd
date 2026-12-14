extends HSlider

@export var text_name: String
@export var bus_name: String

var bus_id = 0

func _ready() -> void:
	bus_id = AudioServer.get_bus_index(bus_name)
	value_changed.connect(_on_value_changed)
	
	_on_value_changed(value)

func _on_value_changed(val: float):
	AudioServer.set_bus_volume_db(bus_id, linear_to_db(snapped(val, 0.01)))
	var db = AudioServer.get_bus_volume_db(bus_id)
	if str(db) == "-inf":
		db = "Muted"
	else:
		db += 40
		db *= 100.0/40.0
		db = snapped(db, 0.1)
	$Text.text = text_name + ": " + str(db)
