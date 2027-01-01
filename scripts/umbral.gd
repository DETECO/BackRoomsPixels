extends Control

signal finished
const FONT := preload("res://ui/VT323.ttf")
const CALLS := ["Eh… abre los ojos.", "Estoy aquí. Respira.", "Despacio… mírame."]
const ORIGIN := Vector3(0,0,200)
var lens := Camera3D.new()
var hall := Node3D.new()
var sound := AudioStreamPlayer.new()
var level
var line := ""
var paused := false
var dark := 0.0
var time := 0.0
var last_ms := 0
var ambient_db: Array[float] = []
var ambient: Array[AudioStreamPlayer] = []

func start(scene: Node) -> void:
	level = scene
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	ambient.assign([level.hum,level.get_node("AmbienteSonoro")])
	for player in ambient:
		ambient_db.append(player.volume_db)
		player.stream_paused = true
	if level.companion != null:
		line = CALLS[posmod(level.procedural.seed_value,CALLS.size())]
	add_child(hall)
	hall.position = ORIGIN
	build_hall()
	lens.keep_aspect = level.camera.keep_aspect
	lens.fov = level.camera.fov
	add_child(lens)
	lens.make_current()
	sound.stream = preload("res://audio/umbral.ogg")
	sound.bus = &"Ambiente"
	add_child(sound)
	pose(0)
	sound.play()
	last_ms = Time.get_ticks_msec()

# Vestíbulo de oficinas. La cámara del jugador conserva su pose de guardado.
func build_hall() -> void:
	var glass := Color("94b6ca")
	var metal := Color("26353e")
	level.block(hall,Vector3(0,-.06,-3),Vector3(6,.12,16),Color("819097"))
	level.block(hall,Vector3(0,3.26,-3),Vector3(6,.12,16),Color("cad4da"))
	level.block(hall,Vector3(0,1.6,-9),Vector3(6,3.2,.1),Color("abbcc1"))
	level.block(hall,Vector3(2.85,1.6,-3),Vector3(.1,3.2,14),Color("a1b1b5"))
	for i in range(-3,4):
		level.block(hall,Vector3(i*.84,.001,-3),Vector3(.012,.003,14),metal)
	for i in range(12):
		level.block(hall,Vector3(0,.001,2-i),Vector3(6,.003,.012),metal)
	for i in range(5):
		var z := 1.0-2.2*i
		level.block(hall,Vector3(-2.8,1.6,z),Vector3(.12,3.2,2.2),glass)
		var window: MeshInstance3D = hall.get_child(-1)
		window.mesh.material.emission_enabled = true
		window.mesh.material.emission = Color("779eb4")
		level.block(hall,Vector3(-2.67,1.6,z-1.1),Vector3(.16,3.2,.1),metal)
		level.block(hall,Vector3(2.75,1.08,z),Vector3(.15,.18,2.2),Color("245471"))
		level.block(hall,Vector3(0,3.14,z),Vector3(.28,.05,1.52),Color.WHITE)
		var lamp: MeshInstance3D = hall.get_child(-1)
		lamp.mesh.material.emission_enabled = true
		lamp.mesh.material.emission = Color("dceffd")
	for side in [-1,1]:
		level.block(hall,Vector3(.52*side,1.16,-8.89),Vector3(1.01,2.32,.12),metal)
		level.block(hall,Vector3(.52*side,1.41,-8.8),Vector3(.85,1.56,.06),glass)
		level.block(hall,Vector3(.15*side,1.08,-8.72),Vector3(.04,.46,.06),Color.WHITE)
	for i in 4:
		var z := -2.8-i*.82
		level.block(hall,Vector3(2.15,.46,z),Vector3(.7,.12,.76),Color("255678"))
		level.block(hall,Vector3(2.47,.8,z),Vector3(.11,.6,.76),Color("255678"))
		level.block(hall,Vector3(2.15,.2,z),Vector3(.14,.4,.46),metal)
	for z in [0,-5]:
		var light := OmniLight3D.new()
		light.position = Vector3(-1,2.65,z)
		light.light_color = Color("d8f0ff")
		light.omni_range = 6
		light.light_energy = 2.2
		hall.add_child(light)

func pose(t: float) -> void:
	time = t
	var reduced := Ajustes.reduced_motion
	var break_in := smoothstep(1.5,2.5,t)
	var fall := clampf((t-2.5)/.7,0,1)
	var wake := smoothstep(4.5,7,t)
	var force := 0.0 if reduced else 1.0
	var rift := break_in*(1.0-smoothstep(2.5,3.1,t))
	level.get_node("Acabado").material.set_shader_parameter("rift",rift*force)
	hall.visible = t < 2.5
	if hall.visible:
		lens.position = ORIGIN+Vector3(.12,1.56-1.45*break_in*force,1.7-minf(t,2.5)*force)
		lens.rotation = Vector3(-.12-.74*break_in*force,0,-.16*break_in*force)
	else:
		lens.position = level.camera.position+Vector3.UP*(1.04-2.25*fall*fall+1.21*wake)*force
		lens.rotation = level.camera.rotation+Vector3(-.39*(1.0-fall)-.12*(1.0-wake),-.10*(1.0-wake),-.31*(1.0-wake))*force
	dark = maxf(smoothstep(2.09,2.49,t)*(1-smoothstep(2.5,2.94,t)),smoothstep(3.2,3.49,t)*(1-smoothstep(4.5,6.8,t)))
	for i in ambient.size():
		ambient[i].volume_db = ambient_db[i]+linear_to_db(maxf(.0001,wake))
		ambient[i].stream_paused = paused or t < 4.5
	queue_redraw()

func _process(_delta: float) -> void:
	if paused:
		return
	var now := Time.get_ticks_msec()
	pose(time+(now-last_ms)*.001)
	last_ms = now
	if time >= 7:
		finish()

func finish() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	sound.stop()
	level.camera.make_current()
	level.get_node("Acabado").material.set_shader_parameter("rift",0.0)
	for i in ambient.size():
		ambient[i].volume_db = ambient_db[i]
		ambient[i].stream_paused = false
	finished.emit()
	queue_free()

func toggle_pause() -> void:
	paused = not paused
	last_ms = Time.get_ticks_msec()
	sound.stream_paused = paused
	pose(time)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and last_ms > 0 and visible and not paused:
		toggle_pause()

func button_area(skip: bool) -> Rect2:
	var area: Rect2 = level.panel.safe_bounds
	var right := skip != Ajustes.left_handed
	return Rect2(area.end.x-118 if right else area.position.x+14,area.end.y-65,104,48)

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE,KEY_ENTER]:
			finish()
		elif event.keycode in [KEY_P,KEY_ESCAPE]:
			toggle_pause()
	elif (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		if button_area(true).has_point(event.position):
			finish()
		elif button_area(false).has_point(event.position):
			toggle_pause()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,maxf(.55 if paused else 0,dark)))
	if time >= 5.25 and not line.is_empty():
		var y := button_area(true).position.y-56
		draw_rect(Rect2(0,y,size.x,40),Color(0,0,0,.65))
		draw_string(FONT,Vector2(0,y+26),line,HORIZONTAL_ALIGNMENT_CENTER,size.x,23,Color("fff1cd"))
	for skip in [false,true]:
		var box := button_area(skip)
		var title := "Omitir" if skip else ("Reanudar" if paused else "Pausa")
		draw_rect(box,Color(0,0,0,.62))
		draw_rect(box,Color(1,.91,.72,.45),false,1)
		draw_string(FONT,box.position+Vector2(0,31),title,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,20,Color("fff1cd"))
