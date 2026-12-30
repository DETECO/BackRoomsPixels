extends Node

signal hand_changed(left: bool)
signal picture_changed(style: int)

enum Picture { VINTAGE, MODERN, CLEAN }

const FILE := "user://controles.cfg"
const AUDIO_BUSES := [&"Master",&"Pasos",&"Ambiente"]
const AUDIO_DEFAULTS := [1.0,1.0,.76]

var left_handed := false
var picture: int = Picture.MODERN
var double_press := true
var reduced_motion := false
var heartbeat_volume := .55
var volumes: Array[float] = [1.0,1.0,.76]
var config := ConfigFile.new()

func _ready() -> void:
	config.load(FILE)
	left_handed = config.get_value("controles","mano_izquierda",false) == true
	double_press = config.get_value("controles","doble_pulsacion",true) == true
	reduced_motion = config.get_value("video","movimiento_reducido",false) == true
	heartbeat_volume = clampf(float(config.get_value("audio","latidos",.55)),0,1)
	picture = clampi(int(config.get_value("video","estilo",Picture.MODERN)),Picture.VINTAGE,Picture.CLEAN)
	for index in AUDIO_BUSES.size():
		var gain := float(config.get_value("audio",str(AUDIO_BUSES[index]),AUDIO_DEFAULTS[index]))
		set_volume(index,gain)

func set_volume(index: int, gain: float) -> void:
	volumes[index] = clampf(gain,0,1)
	var bus := AudioServer.get_bus_index(AUDIO_BUSES[index])
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(volumes[index],.0001)))

func set_hand(left: bool) -> void:
	if left_handed != left:
		left_handed = left
		save()
		hand_changed.emit(left)

func set_picture(style: int) -> void:
	if picture != style:
		picture = style
		picture_changed.emit(style)
		save()

func set_double_press(enabled: bool) -> void:
	double_press = enabled
	save()

func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	save()

func set_heartbeat(value: float) -> void:
	heartbeat_volume = clampf(value/100,0,1)

func save() -> void:
	config.set_value("video","movimiento_reducido",reduced_motion)
	config.set_value("audio","latidos",heartbeat_volume)
	config.set_value("controles","mano_izquierda",left_handed)
	config.set_value("controles","doble_pulsacion",double_press)
	config.set_value("video","estilo",picture)
	for i in AUDIO_BUSES.size():
		config.set_value("audio",str(AUDIO_BUSES[i]),volumes[i])
	var result := config.save(FILE)
	if result != OK:
		push_warning("No se pudieron guardar los ajustes: " + error_string(result))
