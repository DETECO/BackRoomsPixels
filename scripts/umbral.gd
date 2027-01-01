extends Control

signal finished
const FONT := preload("res://ui/VT323.ttf")
const CALLS := ["Eh… abre los ojos.", "Estoy aquí. Respira.", "Despacio… mírame."]
const ORIGIN := Vector3(0,0,200)
var lens := Camera3D.new()
const EXTRA := 4.34 # siete pasos más antes de la pérdida de apoyo
const LENGTH := EXTRA+7.0
const LOCATIONS := preload("res://scripts/antes.gd")
var hall := LOCATIONS.new()
var actor: Node3D
var shadow: MeshInstance3D
var glance := Vector2.ZERO
var pointer := -1
var last_touch := Vector2.ZERO
var sound := AudioStreamPlayer.new()
var tracks: Array[AudioStreamPlayer] = []
var level
var picture: ShaderMaterial
var line := ""
var paused := false
var dark := 0.0
var time := 0.0
var last_ms := 0
var ambient_db: Array[float] = []
var ambient: Array[AudioStreamPlayer] = []

func start(scene: Node) -> void:
	level = scene
	picture = level.get_node("Acabado").material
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
	hall.build(level.procedural.seed_value)
	if level.companion != null:
		actor = Node3D.new()
		add_child(actor)
		# La misma figura atraviesa los dos espacios. El estado lógico y el
		# guardado conservan la entrada de Nivel 0, incluso si se omite.
		level.companion.body.reparent(actor,false)
		contact_shadow()
	lens.keep_aspect = level.camera.keep_aspect
	lens.fov = level.camera.fov
	add_child(lens)
	lens.make_current()
	sound.stream = preload("res://audio/umbral.ogg")
	sound.bus = &"Ambiente"
	# Mantener los pasos independientes del volumen de ambiente.
	tracks.append(sound)
	footfalls(preload("res://audio/pasos_previos.ogg"))
	if level.companion != null:
		footfalls(preload("res://audio/pasos_acompanante.ogg"))
	pose(0)
	for track in tracks:
		add_child(track)
		track.play()
	last_ms = Time.get_ticks_msec()

func footfalls(clip: AudioStream) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = clip
	player.bus = &"Pasos"
	tracks.append(player)

func contact_shadow() -> void:
	shadow = MeshInstance3D.new()
	var disk := PlaneMesh.new()
	disk.size = Vector2(.97,.75)
	var shade := GradientTexture2D.new()
	shade.width = 32
	shade.height = 32
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(.5,.5)
	shade.fill_to = Vector2(1,.5)
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color(0,0,0,.62),Color(0,0,0,0)])
	var ink := StandardMaterial3D.new()
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_texture = shade
	disk.material = ink
	shadow.mesh = disk
	add_child(shadow)

# Caminata guiada. La mirada vuelve suavemente al incidente.
func approach(t: float) -> void:
	var phase := (time-.25)*PI/.62
	var weight := 1.0-smoothstep(1.45,1.85,t)
	var slip := smoothstep(1.48,1.86,t)
	var drop := pow(clampf((t-1.74)/.76,0,1),2)
	var sway := sin(phase)*weight
	var x := .12+.033*sway-.16*slip+.08*drop
	var y := 1.56-.018*cos(2*phase)*weight-.14*slip-1.29*drop
	var look := smoothstep(.02,.53,time)*(1-smoothstep(5.13,5.82,time))
	var turn := 0.0
	if level.companion != null:
		turn = -.19-.19*smoothstep(.22,.98,time)*(1-smoothstep(2.45,3.52,time))
		turn += .16*smoothstep(3.38,4.15,time)*(1-smoothstep(4.94,5.78,time))
	lens.position = ORIGIN+Vector3(x,y,1.7-1.17*time+.23*slip)
	lens.rotation = Vector3(-.118-.008*sway-.09*slip-.45*drop,turn+.013*sway-.05*slip,.009*sway+.052*slip-.19*drop)
	lens.rotation += Vector3(glance.y,glance.x,0)*look

func distance_walked(at: float) -> float:
	# Se queda un poco atrás al hablar y se adelanta al señalar.
	return 1.13*at-.32*smoothstep(.38,2.28,at)+.91*smoothstep(2.7,5.49,at)

func companion_pose(t: float, dt: float) -> void:
	var npc = level.companion
	if npc == null:
		return
	if hall.visible:
		var step := distance_walked(time)
		var slip := smoothstep(1.48,2.22,t)
		var sink := pow(clampf((t-1.55)/.86,0,1),2)
		var side := .91+.17*sin(time*1.35)-.19*slip
		var z := -.36-step+.42*slip
		if Ajustes.reduced_motion:
			z = .08-step*.28
		actor.position = ORIGIN+Vector3(side,-1.85*sink,z)
		var glance_back := smoothstep(.12,.74,time)*(1-smoothstep(2.18,2.85,time))
		actor.rotation.y = -PI+.38*glance_back+2.81*slip
		actor.rotation.z = -.15*slip
		var travel := (step-distance_walked(time-dt))*(.28 if Ajustes.reduced_motion else 1.0)
		npc.body.stroll(dt,travel,time,hall.gesture,slip)
	else:
		var fall := clampf((t-2.5)/.64,0,1)
		actor.position = npc.position+Vector3(-.14*(1-fall),1.66-1.26*fall-.40*fall*fall,.4*(1-fall))
		actor.rotation.y = -.33*(1-smoothstep(3.3,6.96,t))
		actor.rotation.z = -.15*(1-smoothstep(3.07,3.36,t))
		npc.body.stumble(dt,t,level.procedural.seed_value)
	shadow.position = Vector3(actor.position.x,.012,actor.position.z)
	shadow.visible = t<1.69 or (t>2.5 and t<6.99)
	shadow.transparency = 1-smoothstep(2.68,3.18,t)+smoothstep(6.1,6.96,t) if t>2.5 else smoothstep(1.49,1.69,t)

func land(t: float, wake: float) -> void:
	# La caída conserva inclinación y velocidad al atravesar el plano.
	var f := clampf((t-2.5)/.7,0,1)
	var contact := maxf(t-3.2,0)
	var recoil := sin(contact*24)*exp(-contact*13)
	var roll := smoothstep(2.55,3.34,t)
	var breath := sin((t-4.65)*5.2)*smoothstep(4.65,5.05,t)*(1-wake)
	var rise := .23*smoothstep(4.77,5.61,t)+.77*smoothstep(5.46,7,t)
	var offset := Vector3(-.07+.16*f,.94-1.58*f-.61*f*f,.32*pow(1-f,2))
	offset.y += .087*recoil+.021*breath
	var pitch := -.44+.39*smoothstep(2.52,3.21,t)-.085*recoil+.24*smoothstep(4.6,5.54,t)
	var yaw := -.24+.07*roll-.045*smoothstep(4.75,5.51,t)
	lens.position = level.camera.position+offset*(1-rise)
	lens.rotation = level.camera.rotation+Vector3(pitch+.012*breath,yaw,-.14-.11*roll-.036*recoil)*(1-wake)

func pose(elapsed: float) -> void:
	var dt := maxf(0,elapsed-time)
	time = elapsed
	var t := time-EXTRA
	var reduced := Ajustes.reduced_motion
	var wake := smoothstep(4.85,7,t)
	var rift := smoothstep(1.49,2.28,t)*(1-smoothstep(2.51,3.08,t))
	var blur := smoothstep(3.18,3.42,t)*(1-smoothstep(4.75,6.21,t))
	picture.set_shader_parameter("rift",0.0 if reduced else rift)
	picture.set_shader_parameter("defocus",0.0 if reduced else maxf(blur,rift*.54))
	hall.visible = t < 2.5
	if hall.visible:
		hall.incident(time)
	companion_pose(t,dt)
	if reduced:
		lens.transform = level.camera.transform
		if hall.visible:
			lens.position = ORIGIN+Vector3(.12,1.56,1.7)
			lens.rotation = Vector3(-.12,-.16,0)
	elif hall.visible:
		approach(t)
	else:
		land(t,wake)
	# Ocultar el cambio de espacio aun si se pierde un cuadro al cruzar.
	dark = smoothstep(2.33,2.47,t)*(1-smoothstep(2.53,2.69,t))
	var blink := 0.0 if reduced else .18*smoothstep(5.08,5.25,t)*(1-smoothstep(5.25,5.53,t))
	dark = maxf(dark,smoothstep(3.21,3.47,t)*(1-smoothstep(4.5,5.83,t))+blink)
	for i in ambient.size():
		ambient[i].volume_db = ambient_db[i]+linear_to_db(maxf(.0001,smoothstep(4.55,6.85,t)))
		ambient[i].stream_paused = paused or t < 4.5
	queue_redraw()

func _process(delta: float) -> void:
	if paused:
		return
	var now := Time.get_ticks_msec()
	# El grabador de Godot mezcla audio a paso fijo. En web no se debe
	# acumular el delta recortado en cuadros lentos.
	var step := delta if not Engine.get_write_movie_path().is_empty() else (now-last_ms)*.001
	pose(time+step)
	last_ms = now
	if time >= LENGTH:
		finish()

func finish() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	for track in tracks:
		track.stop()
	level.camera.make_current()
	picture.set_shader_parameter("rift",0.0)
	picture.set_shader_parameter("defocus",0.0)
	if level.companion != null:
		var body = level.companion.body
		body.reparent(level.companion,false)
		body.motion = 0
		body.stride = 0
		body.animate(0,0,0,false)
	for i in ambient.size():
		ambient[i].volume_db = ambient_db[i]
		ambient[i].stream_paused = false
	finished.emit()
	queue_free()

func toggle_pause() -> void:
	paused = not paused
	last_ms = Time.get_ticks_msec()
	for track in tracks:
		track.stream_paused = paused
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
	elif event is InputEventScreenDrag and event.index == pointer:
		look_at_scene(event.position)
	elif event is InputEventMouseMotion and pointer == -2:
		look_at_scene(event.position)
	elif event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		var id: int = event.index if event is InputEventScreenTouch else -2
		if not event.pressed:
			if pointer == id:
				pointer = -1
			return
		if button_area(true).has_point(event.position):
			finish()
		elif button_area(false).has_point(event.position):
			toggle_pause()
		elif pointer == -1:
			pointer = id
			last_touch = event.position

func look_at_scene(point: Vector2) -> void:
	if not paused and not Ajustes.reduced_motion and time < EXTRA+1.48:
		glance = (glance-(point-last_touch)*.005).clamp(Vector2(-.19,-.13),Vector2(.18,.10))
	last_touch = point

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,maxf(.55 if paused else 0,dark)))
	var t := time-EXTRA
	var caption := line
	var opacity := smoothstep(5.18,5.45,t)*(1-smoothstep(6.7,6.98,t))
	if time < 2.88:
		caption = hall.phrases[0]
		opacity = smoothstep(.24,.46,time)*(1-smoothstep(2.52,2.8,time))
	elif time < 5.8:
		caption = hall.phrases[1]
		opacity = smoothstep(2.92,3.14,time)*(1-smoothstep(5.32,5.63,time))
	if opacity > 0 and not line.is_empty():
		var y := button_area(true).position.y-56
		draw_rect(Rect2(0,y,size.x,40),Color(0,0,0,.65*opacity))
		draw_string(FONT,Vector2(0,y+26),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x,21,Color(Color("fff1cd"),opacity))
	for skip in [false,true]:
		var box := button_area(skip)
		var title := "Omitir" if skip else ("Reanudar" if paused else "Pausa")
		draw_rect(box,Color(0,0,0,.62))
		draw_rect(box,Color(1,.91,.72,.45),false,1)
		draw_string(FONT,box.position+Vector2(0,31),title,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,20,Color("fff1cd"))
