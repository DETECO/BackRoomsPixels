extends Node3D

signal contact(damp: bool)

const GENERATED := preload("res://scripts/plano_procedural.gd")
const PLAN := preload("res://scripts/plano.gd")
const DRY := [
	preload("res://audio/pasos/seca_1.wav"),
	preload("res://audio/pasos/seca_2.wav"),
	preload("res://audio/pasos/seca_3.wav"),
]
const DAMP := [
	preload("res://audio/pasos/humeda_1.wav"),
	preload("res://audio/pasos/humeda_2.wav"),
	preload("res://audio/pasos/humeda_3.wav"),
	preload("res://audio/pasos/humeda_4.wav"),
]
const ROOM_DRY := preload("res://audio/acustica/seca_sala.wav")
const ROOM_DAMP := preload("res://audio/acustica/humeda_sala.wav")
const STRIDE := 1.15
const STRIDES := [STRIDE,1.39,.91]
const FIRST_CONTACT := .40

var procedural: GENERATED
var players: Array[AudioStreamPlayer3D] = []
var audition := AudioStreamPlayer.new()
var previous_clip: AudioStream
var next_contact := FIRST_CONTACT
var side := 0

func _ready() -> void:
	for index in 2:
		var player := AudioStreamPlayer3D.new()
		player.name = "Pisada" + str(index)
		player.bus = &"Pasos"
		player.panning_strength = .72
		player.max_distance = 9.0
		add_child(player)
		players.append(player)
	audition.bus = &"Pasos"
	audition.volume_db = -8
	add_child(audition)

func begin_walk() -> void:
	next_contact = FIRST_CONTACT

func advance(distance: float, listener: Camera3D, last_meters: float, gait := 0) -> void:
	if distance < next_contact or last_meters < .19:
		return
	# Keep one audible contact if several stride marks pass during a slow frame.
	while next_contact <= distance:
		next_contact += STRIDES[gait]
	var at := Vector2(listener.position.x,listener.position.z)
	var damp := PLAN.DAMP_CARPET.has_point(at)
	var large := Rect2(PLAN.ROOMS[PLAN.Place.WET]).has_point(at) or Rect2(PLAN.ROOMS[PLAN.Place.PILLARS]).has_point(at)
	if procedural != null:
		var room := procedural.room_at(at)
		damp = procedural.damp_rooms.has(room)
		large = room >= 0 and procedural.rooms[room].get_area() >= 120
	var player := players[side]
	var right := listener.global_transform.basis.x
	player.global_position = listener.global_position + right * (-.27 if side == 0 else .27) + Vector3.DOWN * .95
	player.stream = (ROOM_DAMP if damp else ROOM_DRY) if large else choose_clip(damp)
	player.pitch_scale = randf_range(.95,1.055)*[1.0,1.08,.92][gait]
	player.volume_db = randf_range(-10.5,-8.0) + (-1.5 if last_meters < .65 else 0.0) + [0.0,3.8,-9.0][gait]
	player.play()
	side = 1-side
	contact.emit(damp)

func preview(damp: bool) -> void:
	audition.stream = choose_clip(damp)
	audition.play()

func preview_room(large: bool) -> void:
	var player := players[0]
	player.global_position = get_viewport().get_camera_3d().global_position + Vector3(.65,-.8,-.5)
	player.stream = ROOM_DRY if large else DRY[0]
	player.pitch_scale = 1.0
	player.volume_db = -9
	player.play()

func choose_clip(damp: bool) -> AudioStream:
	var clips := DAMP if damp else DRY
	var choice: AudioStream = clips.pick_random()
	if choice == previous_clip:
		choice = clips[posmod(clips.find(choice)+1,clips.size())]
	previous_clip = choice
	return choice
