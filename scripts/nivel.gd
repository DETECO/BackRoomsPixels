extends Node3D

const PLAN := preload("res://scripts/plano.gd")
const Place = PLAN.Place
const STEP_SOUND := preload("res://scripts/pasos.gd")
const LOOK_SPEED := Vector2(2.15,1.45)
const WALK_SPEED := 3.0
const CASE_ANGLE := Vector3(-.36,-.32,0)
const CRATE_TARGET := AABB(Vector3(1.20,0,.10),Vector3(1.55,.79,1.02))
const PHOTO_TARGET := AABB(PLAN.PHOTO-Vector3(.30,.21,.11),Vector3(.60,.42,.23))
const FORWARD_OPTIONS := {
	Place.CROSSING: {KEY_LEFT:Place.LEFT, KEY_UP:Place.CENTER, KEY_RIGHT:Place.RIGHT},
	Place.LEFT: {KEY_UP:Place.PILLARS},
	Place.CENTER: {KEY_UP:Place.WET},
	Place.RIGHT: {KEY_UP:Place.GALLERY},
	Place.PILLARS: {KEY_UP:Place.WET},
	Place.WET: {KEY_LEFT:Place.PILLARS, KEY_UP:Place.FAR},
	Place.FAR: {KEY_UP:Place.REPEATED},
	Place.REPEATED: {KEY_LEFT:Place.INVERTED, KEY_RIGHT:Place.ARCHIVE},
	Place.ARCHIVE: {KEY_UP:Place.ECHO},
}
const CLUES := {
	Place.CROSSING: "¿Qué camino eliges?",
	Place.LEFT: "Las marcas siguen hasta una sala de pilares.",
	Place.CENTER: "La moqueta está húmeda. Al fondo cambia el sonido.",
	Place.RIGHT: "El zumbido viene de la galería.",
	Place.PILLARS: "La luz apenas alcanza entre los pilares.",
	Place.WET: "La moqueta cede bajo tus zapatos.",
	Place.GALLERY: "El zumbido sale de un fluorescente de la galería.",
	Place.FAR: "El zumbido queda atrás. La moqueta vuelve a estar seca.",
	Place.REPEATED: "La misma puerta. La misma manilla. Otra vez.",
	Place.INVERTED: "La silla está apoyada en el techo.",
	Place.ARCHIVE: "Hay una fotografía sobre el pedestal.",
	Place.ECHO: "El cruce se parece al primero. Antes solo había un pasillo al frente.",
}

@onready var camera: Camera3D = $Camara
@onready var torch: SpotLight3D = $Camara/Linterna

var place := Place.CROSSING
var history: Array[int] = []
var moving := false
var opened := false
var listened := false
var photo_taken := false
var listening := false
var has_started := false
var lid := Node3D.new()
var chart := preload("res://scripts/mapa.gd").new()
var panel := preload("res://scripts/panel.gd").new()
var menu := preload("res://scripts/menu.gd").new()
var steps := STEP_SOUND.new()
var hum := AudioStreamPlayer.new()
var gallery_hum := AudioStreamPlayer3D.new()
var elapsed := 0.0
var walk_points := PackedVector3Array()
var walked := 0.0
var walk_length := 0.0

func _exit_tree() -> void:
	hum.stop()
	gallery_hum.stop()
	if is_instance_valid($AmbienteSonoro):
		$AmbienteSonoro.stop()
	Input.emulate_mouse_from_touch = false

func _ready() -> void:
	build_case()
	add_dust()
	add_child(steps)
	add_child(hum)
	hum.stream = sound(60,true)
	hum.bus = &"Ambiente"
	hum.volume_db = -29
	hum.play()
	gallery_hum.stream = hum.stream
	gallery_hum.bus = &"Ambiente"
	gallery_hum.position = Vector3(12.5,2.45,-9)
	gallery_hum.pitch_scale = 1.025
	gallery_hum.volume_db = -18
	gallery_hum.max_distance = 10.0
	add_child(gallery_hum)
	gallery_hum.play()
	add_child(chart)
	panel.chart = chart
	panel.scene_action = scene_action
	add_child(panel)
	panel.chosen.connect(handle_key)
	panel.look_dragged.connect(look)
	refresh()
	add_child(menu)
	menu.play_requested.connect(resume)
	menu.audition_requested.connect(steps.preview)
	panel.safe_layout_changed.connect(menu.set_safe_bounds)
	Ajustes.picture_changed.connect(apply_picture)
	apply_picture(Ajustes.picture)
	menu.set_safe_bounds(panel.safe_bounds)
	chart.track(camera)
	open_menu()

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
		$Luz0.light_energy = 2.25
		$Panel0.visible = true
		await get_tree().create_timer(0.37).timeout
	listening = false

func open_menu() -> void:
	panel.hide()
	chart.hide()
	menu.show_home(has_started)

func resume() -> void:
	has_started = true
	menu.resume_game()
	refresh()
	chart.show()

func choices_here() -> Dictionary:
	var available: Dictionary = FORWARD_OPTIONS.get(place,{})
	if not history.is_empty() and available.values().has(history.back()):
		available = available.duplicate()
		available.erase(available.find_key(history.back()))
	return available

func apply_picture(style: int) -> void:
	$Acabado.material.set_shader_parameter("style",style)

func scene_action(point: Vector2) -> Key:
	# Both VHS profiles crop the 3D view vertically before the HUD is drawn.
	if Ajustes.picture != Ajustes.Picture.CLEAN:
		var height := get_viewport().get_visible_rect().size.y
		point.y = height*.5 + (point.y-height*.41)*.74
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	if place == Place.ARCHIVE and not photo_taken and PHOTO_TARGET.intersects_ray(origin,direction) != null:
		return KEY_G
	if (place == Place.CROSSING or place == Place.CASE) and CRATE_TARGET.intersects_ray(origin,direction) != null:
		if place == Place.CROSSING:
			return KEY_E
		if not opened:
			return KEY_2
	if place != Place.CROSSING or direction.z >= -.01:
		return KEY_NONE
	var doorway := origin + direction * ((-.12-origin.z)/direction.z)
	if doorway.y < .2 or doorway.y > 2.85:
		return KEY_NONE
	if absf(doorway.x) < 1.7:
		return KEY_UP
	if doorway.x > -7.6 and doorway.x < -4.4:
		return KEY_LEFT
	if doorway.x > 4.4 and doorway.x < 7.6:
		return KEY_RIGHT
	return KEY_NONE

func refresh() -> void:
	if place == Place.CASE:
		if opened:
			panel.configure("Está vacía. Los golpes vienen del pasillo.",[KEY_DOWN],true)
		else:
			var clue := "Dos golpes. La luz sigue el ritmo." if listened else "Algo se mueve dentro de la caja."
			panel.configure(clue,[KEY_1,KEY_2,KEY_DOWN],true)
		return
	var available := choices_here()
	var choices := available.keys()
	var labels := {}
	if place != Place.CROSSING:
		for code in available:
			labels[code] = PLAN.NAMES[available[code]]
		if place == Place.ARCHIVE and not photo_taken:
			choices.append(KEY_G)
		choices.append(KEY_DOWN)
	var clue: String = CLUES[place]
	if place == Place.ARCHIVE and photo_taken:
		clue = "La foto muestra una puerta del cruce, vista desde este lado."
	panel.configure(clue,choices,place != Place.CROSSING,labels)

func travel(target: int, returning := false) -> void:
	var route := PLAN.path_between(place,target)
	if route.size() < 2:
		return
	if returning:
		history.pop_back()
	else:
		history.append(place)
	moving = true
	panel.hide()
	chart.hide()
	walk_points = route
	walk_points[0] = camera.position
	walk_length = 0
	walked = 0
	for i in range(1,walk_points.size()):
		walk_length += walk_points[i-1].distance_to(walk_points[i])
	steps.begin_walk()
	var angle := Vector3.ZERO
	if target == Place.CASE:
		angle = CASE_ANGLE
	elif target == Place.GALLERY:
		angle.y = -PI/2
	elif target == Place.INVERTED:
		angle = Vector3(.23,1.46,0)
	var path := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	path.tween_property(camera,"rotation",angle,.24)
	path.tween_method(walk_to,0.0,walk_length,walk_length/WALK_SPEED).set_trans(Tween.TRANS_LINEAR)
	await path.finished
	if not returning and target != Place.CASE:
		chart.discover(target)
		if not torch.visible:
			chart.lose_sanity(20)
		elif target == Place.LEFT:
			chart.lose_sanity(10)
	chart.track(camera)
	chart.show()
	place = target
	moving = false
	refresh()

func walk_to(distance: float) -> void:
	walked = distance
	var remaining := distance
	for i in range(1,walk_points.size()):
		var start := walk_points[i-1]
		var finish := walk_points[i]
		var segment := start.distance_to(finish)
		if remaining <= segment or i == walk_points.size()-1:
			camera.position = start.move_toward(finish,remaining)
			break
		remaining -= segment
	steps.advance(distance,camera,walk_length-distance)

func _unhandled_input(event: InputEvent) -> void:
	if moving or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if menu.visible:
		if event.keycode == KEY_ESCAPE:
			if menu.settings.visible:
				menu.back()
			elif has_started:
				resume()
		return
	if event.keycode == KEY_TAB or (chart.expanded and event.keycode in [KEY_ESCAPE,KEY_X]):
		toggle_map()
		return
	if panel.radial:
		panel.close_wheel()
		return
	panel.clear_confirmation()
	handle_key(event.keycode)

func toggle_map() -> void:
	chart.toggle()
	panel.close_wheel()

func look(change: Vector2) -> void:
	var pitch := clampf(camera.rotation.x-change.y,-1.2,1.2)
	var yaw := wrapf(camera.rotation.y-change.x,-PI,PI)
	camera.rotation = Vector3(pitch,yaw,0)

func handle_key(code: Key) -> void:
	if moving or menu.visible:
		return
	if code == KEY_TAB:
		toggle_map()
		return
	if chart.expanded:
		return
	match code:
		KEY_P:
			open_menu()
			return
		KEY_F:
			torch.visible = not torch.visible
			panel.light_on = torch.visible
			return
		KEY_M:
			AudioServer.set_bus_mute(0,not AudioServer.is_bus_mute(0))
			return
		KEY_DOWN, KEY_ESCAPE:
			if not history.is_empty():
				travel(history.back(),true)
			elif code == KEY_ESCAPE:
				open_menu()
			return
	var available := choices_here()
	if available.has(code):
		travel(available[code])
	elif place == Place.CROSSING and code == KEY_E:
		travel(Place.CASE)
	elif place == Place.ARCHIVE and code == KEY_G and not photo_taken:
		photo_taken = true
		$Salas.photograph.hide()
		refresh()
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
			create_tween().tween_property(lid,"rotation:x",-1.32,.65)
			$Panel0.hide()
			$Luz0.hide()
			hum.volume_db = -39
			knock()
			refresh()

func _process(delta: float) -> void:
	if not moving and not menu.visible and not chart.expanded and not panel.radial and panel.stick.dragging:
		look(panel.stick.look_input()*LOOK_SPEED*delta)
	chart.track(camera)
	elapsed += delta
	var flicker := fmod(elapsed,8.0)
	var dim := flicker > 7.76 and sin(elapsed*65.0) > 0.0
	$Luz1.light_energy = .15 if dim else 1.7
	$Panel1.visible = not dim
	if moving:
		camera.v_offset = sin(walked*TAU/STEP_SOUND.STRIDE)*.022
	else:
		camera.v_offset = sin(elapsed*1.7)*.008
