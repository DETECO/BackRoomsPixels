extends Node3D

enum Place { CROSSING, CASE, LEFT, CENTER, RIGHT }
const START := Vector3(0, 1.5, 4.5)
const ROUTES := {
	Place.LEFT: "Las marcas terminan aquí. Alguien ha arrancado el papel.",
	Place.CENTER: "La moqueta está empapada. El agua está tibia.",
	Place.RIGHT: "El zumbido viene de detrás de la pared.",
}
@onready var camera: Camera3D = $Camara
@onready var torch: SpotLight3D = $Camara/Linterna
@onready var hint: Label = $Ayuda
var place := Place.CROSSING
var moving := false
var opened := false
var listened := false
var lid := Node3D.new()
var view := Vector2.ZERO
var elapsed := 0.0
var listening := false
var chart := preload("res://scripts/mapa.gd").new()
var stick := preload("res://scripts/palanca.gd").new()
var hum := AudioStreamPlayer.new()

func _exit_tree() -> void:
	hum.stop()

func _ready() -> void:
	build_case()
	add_dust()
	add_child(hum)
	hum.stream = sound(60, true)
	hum.volume_db = -31
	hum.play()
	refresh()
	add_child(stick)
	stick.chosen.connect(handle_key)
	add_child(chart)
	chart.track(camera)

func block(parent: Node3D, pos: Vector3, size: Vector3, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.55
	box.material = paint
	part.mesh = box
	part.position = pos
	parent.add_child(part)

func build_case() -> void:
	var chest := Node3D.new()
	add_child(chest)
	chest.position = Vector3(1.97, 0, 0.6)
	chest.rotation.y = -0.19
	var olive := Color("41442a")
	var steel := Color("21241b")
	var brass := Color("db982c")
	chest.add_child(lid)
	lid.position = Vector3(0, 0.61, -0.39)
	block(lid, Vector3(0,0.09,0.39), Vector3(1.48,0.18,0.82), olive)
	block(lid, Vector3(0,0.18,0.39), Vector3(0.2,0.012,0.82), brass)
	block(chest, Vector3(0,0.04,0), Vector3(1.46,0.08,0.81), steel)
	for side in [-1.0, 1.0]:
		block(chest, Vector3(0,0.33,0.36*side), Vector3(1.44,0.56,0.06), olive)
		block(chest, Vector3(0.69*side,0.33,0), Vector3(0.06,0.56,0.76), olive)
		block(chest, Vector3(0.64*side,0.32,0), Vector3(0.09,0.6,0.81), steel)
		block(lid, Vector3(0.64*side,0.09,0.39), Vector3(0.1,0.2,0.85), steel)
		block(chest, Vector3(0.45*side,0.5,0.41), Vector3(0.12,0.22,0.05), brass)
		block(chest, Vector3(0.45*side,0.51,0.44), Vector3(0.07,0.08,0.02), steel)
	block(chest, Vector3(0,0.59,0.398), Vector3(1.46,0.04,0.024), steel)

func add_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.amount = 420
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.lifetime = 12
	dust.preprocess = 12
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(5,1.7,5)
	dust.position = Vector3(0,2,0)
	dust.gravity = Vector3(0.003,-0.012,0)
	dust.initial_velocity_max = 0.075
	var mote := BoxMesh.new()
	mote.size = Vector3.ONE * 0.013
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ffe5a3")
	material.emission_enabled = true
	material.emission = Color("ac8244")
	mote.material = material
	dust.mesh = mote
	add_child(dust)

func sound(hz: int, loop: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(clip.mix_rate * 2)
	for i in clip.mix_rate:
		var t := float(i) / clip.mix_rate
		var phase := TAU * hz * t
		var envelope := 1.0 if loop else exp(-22.0 * fmod(t, 0.5))
		var wave := sin(phase) + 0.38 * sin(phase * 2) + 0.13 * sin(phase * 5)
		samples.encode_s16(i*2, int(wave * envelope * 18000))
	clip.data = samples
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = clip.mix_rate
	return clip

func knock() -> void:
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.stream = sound(103, false)
	player.volume_db = -9
	player.finished.connect(player.queue_free)
	player.play()

func pulse_light() -> void:
	listening = true
	for beat in 2:
		$Luz0.light_energy = 0.2
		$Panel0.visible = false
		await get_tree().create_timer(0.13).timeout
		if opened:
			return
		$Luz0.light_energy = 4.0
		$Panel0.visible = true
		await get_tree().create_timer(0.37).timeout
	listening = false

var actions := HBoxContainer.new()

func command(label: String, code: Key) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(0,34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",12)
	button.add_theme_color_override("font_color", Color("ffe6a0"))
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("171308ed")
	bg.border_width_bottom = 1
	bg.border_color = Color("b58c39")
	button.add_theme_stylebox_override("normal",bg)
	button.add_theme_stylebox_override("hover",bg)
	button.pressed.connect(handle_key.bind(code))
	actions.add_child(button)

func refresh() -> void:
	if not actions.is_inside_tree():
		add_child(actions)
		actions.position = Vector2(101,230)
		actions.size = Vector2(373,34)
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	actions.show()
	stick.returning = place != Place.CROSSING
	stick.reset()
	stick.show()
	if place == Place.CROSSING:
		command("Caja",KEY_E)
	else:
		if place == Place.CASE and not opened:
			command("Escuchar",KEY_1)
			command("Abrir",KEY_2)
		command("Volver",KEY_DOWN)
	command("Linterna",KEY_F)
	command("Sonido",KEY_M)
	if place == Place.CROSSING:
		hint.text = "Arrastra para mirar · Desliza y suelta para avanzar"
	elif place == Place.CASE:
		if opened:
			hint.text = "Está vacía. Los golpes vienen del pasillo."
		else:
			var clue := "Algo se mueve dentro." if not listened else "Dos golpes. El fluorescente parpadea al mismo ritmo."
			hint.text = clue
	else:
		hint.text = ROUTES[place]

func travel(target: Place) -> void:
	moving = true
	actions.hide()
	stick.hide()
	chart.hide()
	hint.text = ""
	view = Vector2.ZERO
	var path := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	path.tween_property(camera, "rotation", Vector3.ZERO, 0.22)
	if target == Place.CASE:
		path.tween_property(camera,"position",Vector3(1.36,1.19,2.04),0.95)
		path.parallel().tween_property(camera,"rotation",Vector3(-0.39,-0.25,0),0.95)
	elif target == Place.CROSSING:
		if place in ROUTES:
			path.tween_property(camera,"position",Vector3(camera.position.x,1.5,2.4),1.2)
		path.tween_property(camera,"position",START,0.85)
	else:
		var x := float(target - Place.CENTER) * 3.65
		path.tween_property(camera,"position",Vector3(x,1.5,2.4),0.85)
		path.tween_property(camera,"position",Vector3(x,1.5,-4),1.2)
	await path.finished
	if target in ROUTES:
		chart.visited[target - Place.LEFT] = true
		if not torch.visible:
			chart.lose_sanity(20)
		elif target == Place.LEFT:
			chart.lose_sanity(10)
	chart.track(camera)
	chart.show()
	place = target
	moving = false
	refresh()

func _unhandled_input(event: InputEvent) -> void:
	if moving:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or (chart.expanded and event.keycode in [KEY_ESCAPE, KEY_X]):
			stick.reset()
			chart.toggle()
			return
		if not chart.expanded:
			handle_key(event.keycode)
	if chart.expanded:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		view += event.relative * 0.005
		view = view.clamp(Vector2(-1.3,-0.85), Vector2(1.3,0.85))
		var base := Vector3(-0.39,-0.25,0) if place == Place.CASE else Vector3.ZERO
		camera.rotation = base - Vector3(view.y,view.x,0)

func handle_key(code: Key) -> void:
	if moving or chart.expanded:
		return
	match code:
		KEY_F:
			torch.visible = not torch.visible
		KEY_M:
			AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
		KEY_DOWN, KEY_ESCAPE:
			if place != Place.CROSSING:
				travel(Place.CROSSING)
	if place == Place.CROSSING:
		match code:
			KEY_LEFT: travel(Place.LEFT)
			KEY_UP: travel(Place.CENTER)
			KEY_RIGHT: travel(Place.RIGHT)
			KEY_E: travel(Place.CASE)
	elif place == Place.CASE and not opened:
		if code == KEY_1 and not listening:
			knock()
			if not listened:
				chart.lose_sanity(15)
			listened = true
			pulse_light()
			refresh()
		elif code == KEY_2:
			opened = true
			chart.opened = true
			chart.lose_sanity(30)
			create_tween().tween_property(lid,"rotation:x",-1.32,0.65)
			$Panel0.hide()
			$Luz0.hide()
			hum.volume_db = -42
			knock()
			refresh()

func _process(delta: float) -> void:
	chart.track(camera)
	elapsed += delta
	var flicker := fmod(elapsed, 8.0)
	var dim := flicker > 7.76 and sin(elapsed * 65.0) > 0.0
	$Luz1.light_energy = 0.15 if dim else 4.0
	$Panel1.visible = not dim
	camera.v_offset = sin(elapsed * 9.0) * 0.024 if moving else sin(elapsed * 1.7) * 0.008
