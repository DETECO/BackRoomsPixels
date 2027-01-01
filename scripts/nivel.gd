extends Node3D

const ROOMS := preload("res://scripts/escenario.gd")
const SAVE := preload("res://scripts/partida_local.gd")
const GENERATED := preload("res://scripts/plano_procedural.gd")
const PLAN := preload("res://scripts/plano.gd")
const Place = PLAN.Place
const STEP_SOUND := preload("res://scripts/pasos.gd")
const GAIT_KEYS := [KEY_C, KEY_V, KEY_B]
const LOOK_SPEED := Vector2(2.15,1.45)
const TRAJECTORY := preload("res://scripts/trayecto.gd")
const SPEEDS := [3.0, 4.8, 1.55]
const LOCAL_FLOOR := Rect2(-1.15,2.0,2.30,4.3)
const CASE_ANGLE := Vector3(-.36,-.32,0)
const CRATE_TARGET := AABB(Vector3(1.20,0,.10),Vector3(1.55,.79,1.02))
const PHOTO_PEDESTAL := Rect2(PLAN.PHOTO.x-.26,PLAN.PHOTO.z-.28,.52,.46)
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

const INTRO := preload("res://scripts/umbral.gd")
var intro: INTRO
var play_intro := false
static var next_snapshot: Dictionary = {}
var snapshot: Dictionary = {}
const ENCOUNTER := preload("res://scripts/companero.gd")
var companion: ENCOUNTER
var uses_save := false
var escaped := false
var procedural: GENERATED
var place: int = Place.CROSSING
var passage_end := -1
var history: Array[int] = []
var moving := false
var opened := false
var listened := false
var photo_taken := false
var listening := false
var has_started := false
var lid: Node3D
var chart := preload("res://scripts/mapa.gd").new()
var panel := preload("res://scripts/panel.gd").new()
var menu := preload("res://scripts/menu.gd").new()
var steps := STEP_SOUND.new()
var hum := AudioStreamPlayer.new()
var gallery_hum := AudioStreamPlayer3D.new()
var elapsed := 0.0
var track := TRAJECTORY.new()
var walked := 0.0
var step_distance := 0.0
var stride_phase := 0.0
var velocity := 0.0
var direction := 1
var travel_target := 0
var travel_back := false
var local_walk := false
var stopped := false
var gait := 0
var joystick_heading := 0.0
var joystick_active := false
var joystick_velocity := 0.0
var noise := 0.0
var manual_look := 0.0
var walk_turn := 0.0
var local_candidate := Vector3.ZERO
var pulse_player := AudioStreamPlayer.new()
var beat_phase := 0.0
var pulse := 67.0
var alarm := 0.0

func _enter_tree() -> void:
	if not next_snapshot.is_empty():
		snapshot = next_snapshot
		play_intro = snapshot.erase("inicio_nuevo")
		next_snapshot = {}
		uses_save = true
		procedural = GENERATED.new(snapshot["semilla"],snapshot["generador"])
		$Salas.procedural = procedural
		return
	var seed_text := ""
	if OS.has_feature("web"):
		var value: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('semilla')")
		if value is String:
			seed_text = value
	else:
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("--semilla="):
				seed_text = argument.trim_prefix("--semilla=")
	if seed_text.is_valid_int():
		procedural = GENERATED.new(seed_text.to_int())
		$Salas.procedural = procedural

func _exit_tree() -> void:
	hum.stop()
	gallery_hum.stop()
	if is_instance_valid($AmbienteSonoro):
		$AmbienteSonoro.stop()
	Input.emulate_mouse_from_touch = false

func _ready() -> void:
	if procedural == null:
		build_case()
	else:
		camera.position = procedural.stop(GENERATED.START)
		chart.procedural = procedural
		steps.procedural = procedural
		if uses_save:
			restore_snapshot()
		# Las partidas anteriores y los enlaces de demostración mantienen su escena.
		if uses_save and snapshot.get("encuentro") is Dictionary:
			companion = ENCOUNTER.new()
			add_child(companion)
			companion.setup(procedural,snapshot.encuentro)
			if play_intro:
				companion.wake = 0
			panel.companion = companion
			companion.changed.connect(panel.queue_redraw)
			companion.changed.connect(save_game)
		for node in [$Panel0,$Panel1,$Luz0,$Luz1]:
			node.hide()
	add_dust()
	add_child(steps)
	steps.contact.connect(player_step)
	add_child(hum)
	hum.stream = sound(60,true)
	hum.bus = &"Ambiente"
	hum.volume_db = -29
	gallery_hum.stream = hum.stream
	gallery_hum.bus = &"Ambiente"
	gallery_hum.position = Vector3(12.5,2.45,-9)
	gallery_hum.pitch_scale = 1.025
	gallery_hum.volume_db = -18
	gallery_hum.max_distance = 10.0
	add_child(gallery_hum)
	# Las escenas restauradas siguen a una acción explícita del menú.
	if uses_save:
		start_ambience()
	else:
		menu.first_gesture.connect(start_ambience,CONNECT_ONE_SHOT)
	add_child(chart)
	panel.chart = chart
	panel.scene_action = scene_action
	panel.scene_identity = action_identity
	add_child(panel)
	panel.chosen.connect(handle_key)
	panel.look_dragged.connect(look)
	refresh()
	add_child(menu)
	if procedural != null and not uses_save:
		menu.entry_title = "Semilla del enlace"
	menu.play_requested.connect(resume)
	menu.new_requested.connect(new_game)
	menu.code_requested.connect(switch_game)
	menu.saved_requested.connect(continue_saved)
	menu.audition_requested.connect(steps.preview)
	menu.room_requested.connect(steps.preview_room)
	panel.safe_layout_changed.connect(menu.set_safe_bounds)
	Ajustes.picture_changed.connect(apply_picture)
	apply_picture(Ajustes.picture)
	menu.set_safe_bounds(panel.safe_bounds)
	chart.track(camera)
	pulse_player.stream = heartbeat()
	add_child(pulse_player)
	open_menu()
	if play_intro:
		menu.resume_game()
		intro = INTRO.new()
		add_child(intro)
		intro.finished.connect(func():
			intro = null
			resume())
		intro.start(self)
	elif uses_save:
		resume()

func start_ambience() -> void:
	$AmbienteSonoro.play()
	hum.play()
	if procedural == null:
		gallery_hum.play()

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
	lid = Node3D.new()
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
	alarm = .9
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

func new_game() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var fresh := rng.randi_range(1,2147483647)
	var previous: int = SAVE.read().get("semilla",-1)
	while fresh == previous:
		fresh = rng.randi_range(1,2147483647)
	switch_game({"semilla":fresh,"generador":GENERATED.VERSION,"encuentro":{}})

func continue_saved() -> void:
	var saved := SAVE.read()
	if not saved.is_empty():
		switch_game(saved,false)

func switch_game(saved: Dictionary, fresh := true) -> void:
	next_snapshot = saved.duplicate()
	if fresh:
		next_snapshot.inicio_nuevo = true
	get_tree().reload_current_scene()

func restore_snapshot() -> void:
	# A damaged snapshot falls back to safe values on the same map.
	var history_value: Variant = snapshot.get("historial",[])
	var destination: Variant = snapshot.get("sala",0)
	var valid_route := history_value is Array and typeof(destination) == TYPE_INT
	var previous := -1
	if valid_route:
		var chain: Array = history_value.duplicate()
		chain.append(destination)
		valid_route = chain.front() == GENERATED.START
		for room in chain:
			if typeof(room) != TYPE_INT or room < 0 or room >= procedural.rooms.size() \
					or (previous >= 0 and not procedural.neighbors[previous].has(room)):
				valid_route = false
				break
			previous = room
	if valid_route:
		history.assign(history_value)
		place = destination
	camera.position = procedural.stop(place)
	var position: Variant = snapshot.get("posicion")
	if position is Vector3 and position.is_finite():
		var point := Vector2(position.x,position.z)
		if procedural.anchored(place,point) and procedural.walkable(point):
			camera.position = Vector3(point.x,1.5,point.y)
			var edge := procedural.passage_at(point)
			if edge.x >= 0:
				passage_end = edge.y if place == edge.x else edge.x
	var rotation: Variant = snapshot.get("mirada")
	if rotation is Vector3 and rotation.is_finite():
		camera.rotation = Vector3(clampf(rotation.x,-1.2,1.2),wrapf(rotation.y,-PI,PI),0)
	var discovered: Variant = snapshot.get("descubiertas",[])
	if discovered is Array:
		for room in discovered:
			if typeof(room) == TYPE_INT and room >= 0 and room < procedural.rooms.size():
				chart.visited[room] = true
	chart.visited[place] = true
	var routes: Variant = snapshot.get("caminos",[])
	if routes is Array:
		for edge in routes:
			if edge is Vector2i and procedural.corridors.has(edge) and (chart.visited.has(edge.x) or chart.visited.has(edge.y)):
				chart.traversed[edge] = true
	var saved_sanity: Variant = snapshot.get("cordura",100)
	if typeof(saved_sanity) == TYPE_INT:
		chart.sanity = clampi(saved_sanity,0,100)
	torch.visible = snapshot.get("linterna",true) == true
	panel.light_on = torch.visible
	var saved_gait: Variant = snapshot.get("marcha",0)
	if typeof(saved_gait) == TYPE_INT:
		set_gait(clampi(saved_gait,0,SPEEDS.size()-1))
	escaped = snapshot.get("salida",false) == true

func save_game() -> void:
	if not uses_save:
		return
	var result := SAVE.write({
		"semilla":procedural.seed_value,"generador":procedural.version,
		"encuentro":companion.snapshot() if companion != null else null,
		"sala":place,"posicion":camera.position,"mirada":camera.rotation,"historial":history,
		"descubiertas":chart.visited.keys(),"caminos":chart.traversed.keys(),
		"cordura":chart.sanity,"linterna":torch.visible,"marcha":gait,"salida":escaped,
	})
	if result != OK:
		push_warning("No se pudo guardar la partida local: "+error_string(result))

func open_menu() -> void:
	save_game()
	var stored := SAVE.read()
	menu.saved.visible = not uses_save and not stored.is_empty()
	menu.set_share(snapshot if uses_save else (stored if not has_started else {}))
	menu.status.text = "Salida encontrada"
	menu.status.visible = escaped
	stop_joystick()
	pulse_player.stop()
	panel.hide()
	chart.hide()
	menu.show_home(has_started)

func resume() -> void:
	has_started = true
	menu.resume_game()
	if moving:
		panel.show()
	else:
		refresh()
	chart.show()

func choices_here() -> Dictionary:
	if passage_end >= 0:
		return {KEY_UP:passage_end,KEY_DOWN:place}
	if procedural != null:
		var previous: int = -1 if history.is_empty() else history.back()
		var available := {}
		var southern := -1
		var keys := [KEY_LEFT,KEY_UP,KEY_RIGHT]
		for room in procedural.neighbors[place]:
			if room == previous:
				continue
			var index := GENERATED.CARDINALS.find(procedural.direction_to(place,room))
			if index < keys.size():
				available[keys[index]] = room
			else:
				southern = room
		if southern >= 0:
			for key in keys:
				if not available.has(key):
					available[key] = southern
					break
		return available
	var available: Dictionary = FORWARD_OPTIONS.get(place,{})
	if not history.is_empty() and available.values().has(history.back()):
		available = available.duplicate()
		available.erase(available.find_key(history.back()))
	return available

func apply_picture(style: int) -> void:
	$Acabado.material.set_shader_parameter("style",style)

func route_opening(code: Key, target: int) -> Vector3:
	if place == Place.CROSSING:
		match code:
			KEY_LEFT: return Vector3(-5.6,1.12,-.25)
			KEY_UP: return Vector3(0,1.12,-.25)
			KEY_RIGHT: return Vector3(5.6,1.12,-.25)
	if place == Place.PILLARS:
		# The two paths share their first corner. Mark each side of the junction.
		if target == Place.LEFT:
			return Vector3(-6.25,1.18,-15.75)
		if target == Place.WET:
			return Vector3(-6.25,1.18,-18.0)
	var route := PLAN.path_between(place,target)
	var first := route[0]
	var corner := route[1]
	var horizontal := Vector2(corner.x-first.x,corner.z-first.z)
	var at: Vector3
	if route.size() > 2 and horizontal.length() < 1.15:
		# Show the two openings beyond a short shared approach, inside their thresholds.
		at = corner.move_toward(route[2],1.7)
	else:
		at = first.move_toward(corner,2.15)
	at.y = 1.18
	return at

func route_target(code: Key, target: int) -> AABB:
	if procedural != null:
		var edge := procedural.passage_at(Vector2(camera.position.x,camera.position.z))
		if edge.x >= 0 and target in [edge.x,edge.y]:
			return procedural.doorway(target,passage_end if target == place else place)
		return procedural.doorway(place,target)
	var at := route_opening(code,target)
	if place == Place.CROSSING:
		var edge := -7.6 if code == KEY_LEFT else (4.4 if code == KEY_RIGHT else -1.7)
		return AABB(Vector3(edge,.20,-.31),Vector3(3.2,2.65,.22))
	var path := PLAN.path_between(place,target)
	var approach := path[1] - path[0]
	if path.size() > 2 and approach.length() < 1.15:
		approach = path[2] - path[1]
	var footprint := Vector2(.35,1.9) if absf(approach.x) > absf(approach.z) else Vector2(1.9,.35)
	return AABB(Vector3(at.x-footprint.x/2,.20,at.z-footprint.y/2),Vector3(footprint.x,2.60,footprint.y))

func scene_columns() -> Array:
	return procedural.columns if procedural != null else ROOMS.COLUMNS

func target_visible(origin: Vector3, hit: Vector3) -> bool:
	for column: Vector2 in scene_columns():
		var bounds := AABB(Vector3(column.x-.39,0,column.y-.41),Vector3(.78,ROOMS.HEIGHT,.82))
		if bounds.intersects_segment(origin,hit) != null:
			return false
	var distance := origin.distance_to(hit)
	for i in range(1,ceili(distance/.16)):
		var at := origin.move_toward(hit,i*.16)
		if not $Salas.cells.has(Vector2i(floori(at.x),floori(at.z))):
			return false
	return $Salas.cells.has(Vector2i(floori(hit.x),floori(hit.z)))

func scene_action(point: Vector2) -> Key:
	if not Ajustes.double_press or (moving and not local_walk):
		return KEY_NONE
	if Ajustes.picture != Ajustes.Picture.CLEAN:
		var height := get_viewport().get_visible_rect().size.y
		point.y = height*.5 + (point.y-height*.41)*.74
	var origin := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	var targets := {}
	if not moving:
		var available := choices_here()
		for code in available:
			targets[code] = route_target(code,available[code])
		if passage_end < 0 and not history.is_empty():
			targets[KEY_DOWN] = route_target(KEY_DOWN,history.back())
		if procedural != null and passage_end < 0 and place == procedural.exit_room and not escaped:
			targets[KEY_G] = procedural.exit_target()
		if procedural == null and place == Place.ARCHIVE and not photo_taken:
			targets[KEY_G] = PHOTO_TARGET
		if procedural == null and place in [Place.CROSSING,Place.CASE]:
			targets[KEY_E if place == Place.CROSSING else (KEY_NONE if opened else KEY_2)] = CRATE_TARGET
	var selected := KEY_NONE
	var nearest := INF
	for code in targets:
		var hit: Variant = targets[code].intersects_ray(origin,ray)
		if hit == null:
			continue
		var distance := origin.distance_squared_to(hit)
		if distance < nearest and target_visible(origin,hit):
			selected = code
			nearest = distance
	# An opened crate still occludes the floor beneath it.
	if nearest < INF:
		return selected
	if (procedural != null or place == Place.CROSSING) and ray.y < -.01:
		var floor_hit := origin + ray * (-origin.y/ray.y)
		var point_on_floor := Vector2(floor_hit.x,floor_hit.z).snapped(Vector2(.4,.4))
		var target := Vector3(point_on_floor.x,1.5,point_on_floor.y)
		var floor_area := room_area().grow(-GENERATED.CLEARANCE) if procedural != null else LOCAL_FLOOR
		var from := Vector2(camera.position.x,camera.position.z)
		if floor_area.has_point(point_on_floor) and camera.position.distance_to(target) > .50 and target_visible(origin,floor_hit) \
				and (procedural == null or procedural.segment_clear(from,point_on_floor)):
			local_candidate = target
			return KEY_Z
	return KEY_NONE

func action_identity(code: Key) -> Variant:
	return local_candidate if code == KEY_Z else code

func refresh() -> void:
	if passage_end >= 0:
		panel.configure("",[KEY_UP,KEY_DOWN],true,{KEY_UP:"Continuar",KEY_DOWN:"Regresar"})
		return
	if procedural != null:
		var available := choices_here()
		var choices := available.keys()
		var names := {}
		for key in choices:
			var index := GENERATED.CARDINALS.find(procedural.direction_to(place,available[key]))
			names[key] = ["Oeste","Norte","Este","Sur"][index]
		if not history.is_empty():
			choices.append(KEY_DOWN)
			names[KEY_DOWN] = "Regresar"
		if place == procedural.exit_room and not escaped:
			choices.append(KEY_G)
			names[KEY_G] = "Salir"
		panel.configure("",choices,true,names)
		return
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
	if place in [Place.CENTER,Place.WET,Place.FAR,Place.INVERTED,Place.ARCHIVE] and not (place == Place.ARCHIVE and photo_taken):
		clue = ""
	panel.configure(clue,choices,place != Place.CROSSING,labels)

# Desde un pasillo se vuelve al eje antes de cruzar el umbral. Dentro
# de una sala, rodear el pilar si intercepta el tramo hasta el centro.
func approach_route(target: int) -> PackedVector3Array:
	var point := Vector2(camera.position.x,camera.position.z)
	var path := PackedVector3Array([camera.position])
	var edge := procedural.passage_at(point)
	var center := procedural.stop(place)
	if edge.x >= 0:
		var axis := Vector2(procedural.direction_to(edge.x,edge.y))
		var offset := (point-Vector2(procedural.centers[place])).project(axis)
		var projected := center+Vector3(offset.x,0,offset.y)
		if projected.distance_to(camera.position) > .001:
			path.append(projected)
		if target == edge.x or target == edge.y:
			path.append(procedural.stop(target))
			return path
	elif not procedural.segment_clear(point,Vector2(center.x,center.z)):
		for corner in [Vector2(point.x,center.z),Vector2(center.x,point.y)]:
			if procedural.segment_clear(point,corner) and procedural.segment_clear(corner,Vector2(center.x,center.z)):
				path.append(Vector3(corner.x,1.5,corner.y))
				break
	if path[-1].distance_to(center) > .001:
		path.append(center)
	if target != place:
		path.append(procedural.stop(target))
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		if not procedural.segment_clear(Vector2(a.x,a.z),Vector2(b.x,b.z)):
			return PackedVector3Array()
	return path

func travel(target: int, returning := false) -> void:
	var route := approach_route(target) if procedural != null else PLAN.path_between(place,target)
	if route.size() < 2:
		return
	if camera.position.distance_to(route[0]) > .04:
		route.insert(0,camera.position)
	travel_target = target
	travel_back = returning
	begin_route(route,false)

func begin_route(route: PackedVector3Array, local: bool) -> void:
	stop_joystick()
	track.setup(route)
	local_walk = local
	walked = 0
	step_distance = 0
	velocity = 0
	direction = 1
	stopped = false
	moving = true
	walk_turn = .50 if not Ajustes.reduced_motion and absf(angle_difference(camera.rotation.y,track.yaw(0,1))) > 1.35 else .18
	steps.begin_walk()
	panel.set_travel(true)

func turn_towards(heading: float, delta: float) -> float:
	var error := angle_difference(camera.rotation.y,heading)
	camera.rotation.y += clampf(error*(1-exp(-8.0*delta)),-5.0*delta,5.0*delta)
	return absf(angle_difference(camera.rotation.y,heading))

func advance_route(delta: float) -> void:
	if stopped:
		return
	var remaining := track.length-walked if direction > 0 else walked
	if not Ajustes.reduced_motion and manual_look <= 0:
		var heading := track.yaw(walked,direction)
		var pitch := 0.0
		if procedural == null and direction > 0 and not local_walk:
			var arrival := 1.0-smoothstep(.0,1.1,remaining)
			if travel_target == Place.CASE:
				heading = lerp_angle(heading,CASE_ANGLE.y,arrival)
				pitch = CASE_ANGLE.x*arrival
			elif travel_target == Place.INVERTED:
				pitch = .23*arrival
		var turn_left := turn_towards(heading,delta)
		camera.rotation.x = lerpf(camera.rotation.x,pitch,1-exp(-5.0*delta))
		if walk_turn > 0 and turn_left > .35:
			walk_turn = maxf(.001,walk_turn-delta)
			return
	walk_turn = maxf(0,walk_turn-delta)
	if walk_turn > 0:
		return
	velocity = move_toward(velocity,minf(SPEEDS[gait],sqrt(10.0*remaining)),6.0*delta)
	var progress := minf(remaining,velocity*delta)
	if remaining < .023:
		progress = remaining
	walked += direction*progress
	camera.position = track.at(walked)
	if procedural != null:
		update_location()
	stride_phase += TAU*progress/STEP_SOUND.STRIDES[gait]
	step_distance += progress
	if progress > 0:
		steps.advance(step_distance,camera,remaining,gait)
	if remaining-progress <= .0001:
		end_route()

func update_location() -> void:
	var point := Vector2(camera.position.x,camera.position.z)
	var room := procedural.room_at(point)
	if room < 0:
		var edge := procedural.passage_at(point)
		if edge.x >= 0:
			chart.traversed[edge] = true
			if passage_end < 0:
				passage_end = edge.y if place == edge.x else edge.x
				if not moving:
					refresh()
		return
	if passage_end >= 0:
		passage_end = -1
		if room == place and not moving:
			refresh()
	# El pasillo conserva la última sala hasta alcanzar la opuesta.
	if room == place or not procedural.neighbors[place].has(room):
		return
	chart.traversed[GENERATED.edge(place,room)] = true
	if not history.is_empty() and room == history.back():
		history.pop_back()
	else:
		history.append(place)
		chart.discover(room)
		if not torch.visible:
			chart.lose_sanity(20)
	if companion != null:
		companion.arrived(procedural.direction_to(place,room))
	place = room
	if not moving:
		refresh()
		save_game()

func end_route() -> void:
	if procedural != null:
		update_location()
	elif direction > 0 and not local_walk:
		if travel_back:
			history.pop_back()
		else:
			history.append(place)
			if travel_target != Place.CASE:
				chart.discover(travel_target)
				if not torch.visible:
					chart.lose_sanity(20)
				elif travel_target == Place.LEFT:
					chart.lose_sanity(10)
		place = travel_target
	moving = false
	velocity = 0
	stopped = false
	panel.set_travel(false)
	refresh()
	save_game()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if menu.visible:
		if event.keycode == KEY_ESCAPE:
			if menu.settings.visible or menu.code_page.visible:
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
	stop_joystick()
	chart.toggle()
	panel.close_wheel()

func look(change: Vector2) -> void:
	manual_look = 1.7
	var pitch := clampf(camera.rotation.x-change.y,-1.2,1.2)
	var yaw := wrapf(camera.rotation.y-change.x,-PI,PI)
	camera.rotation = Vector3(pitch,yaw,0)

func set_gait(value: int) -> void:
	gait = value
	panel.gait = gait
	panel.queue_redraw()

func player_step(damp: bool) -> void:
	var stride_strength := 1.0 if moving else maxf(.25,joystick_velocity/SPEEDS[gait])
	noise = maxf(noise,([.46,.83,.22][gait]+(.13 if damp else 0.0))*stride_strength)

func stop_joystick() -> void:
	if joystick_active:
		save_game()
	joystick_active = false
	joystick_velocity = 0.0

func clear_of_obstacle(from: Vector2, to: Vector2, obstacle: Rect2) -> bool:
	var box := obstacle.grow(.23)
	var bounds := AABB(Vector3(box.position.x,-1,box.position.y),Vector3(box.size.x,2,box.size.y))
	return bounds.intersects_segment(Vector3(from.x,0,from.y),Vector3(to.x,0,to.y)) == null

func room_area() -> Rect2:
	if procedural != null:
		return Rect2(procedural.rooms[place])
	var room := PLAN.Place.CROSSING if place == Place.CASE else place
	return Rect2(PLAN.ROOMS[room])

func joystick_clear(from: Vector2, to: Vector2) -> bool:
	if procedural != null:
		return procedural.segment_clear(from,to)
	if not room_area().grow(-GENERATED.CLEARANCE).has_point(to):
		return false
	for column: Vector2 in scene_columns():
		if not clear_of_obstacle(from,to,Rect2(column-Vector2(.39,.41),Vector2(.78,.82))):
			return false
	if place in [Place.CROSSING,Place.CASE] and not clear_of_obstacle(from,to,Rect2(CRATE_TARGET.position.x,CRATE_TARGET.position.z,CRATE_TARGET.size.x,CRATE_TARGET.size.z)):
		return false
	return place != Place.ARCHIVE or clear_of_obstacle(from,to,PHOTO_PEDESTAL)

func joystick_position(from: Vector2, desired: Vector2) -> Vector2:
	if procedural != null:
		# Subpasos y deslizamiento por cada eje, incluso al correr.
		var at := from
		var count := maxi(1,ceili(from.distance_to(desired)/.08))
		var increment := (desired-from)/count
		for i in count:
			var next := at+increment
			if procedural.walkable(next):
				at = next
			elif procedural.walkable(Vector2(next.x,at.y)) and absf(increment.x) > .00001:
				at.x = next.x
			elif procedural.walkable(Vector2(at.x,next.y)):
				at.y = next.y
		return at
	# The stop stays reachable on a straight segment when joining the authored route.
	var stop: Vector3 = PLAN.STOPS[place]
	var anchor := Vector2(stop.x,stop.z)
	for at in [desired,Vector2(desired.x,from.y),Vector2(from.x,desired.y)]:
		if joystick_clear(from,at) and joystick_clear(anchor,at):
			return at
	return from

func keyboard_axis() -> Vector2:
	if procedural == null or panel.radial or panel.scene_sheet:
		return Vector2.ZERO
	var x := int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
	var y := int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
	return Vector2(x,y).limit_length(1.0)

func advance_joystick(delta: float, axis := panel.stick.axis()) -> void:
	if axis.is_zero_approx():
		stop_joystick()
		return
	if not joystick_active:
		joystick_heading = camera.rotation.y
		joystick_active = true
		step_distance = 0.0
		steps.begin_walk()
	var direction_2d := axis.rotated(-joystick_heading)
	var alignment := 1.0
	if not Ajustes.reduced_motion and manual_look <= 0:
		var yaw := atan2(-direction_2d.x,-direction_2d.y)
		var error := turn_towards(yaw,delta)
		alignment = 1.0-smoothstep(.09,.35,error)
		camera.rotation.x = lerpf(camera.rotation.x,0.0,1-exp(-5.0*delta))
	# Iniciar el paso solo cuando la mirada natural acompaña al nuevo rumbo.
	var target_speed: float = SPEEDS[gait]*axis.length()
	joystick_velocity = minf(move_toward(joystick_velocity,target_speed,8.0*delta),SPEEDS[1]*alignment)
	var from := Vector2(camera.position.x,camera.position.z)
	var at := joystick_position(from,from+direction_2d.normalized()*joystick_velocity*delta)
	var distance := from.distance_to(at)
	camera.position.x = at.x
	camera.position.z = at.y
	joystick_velocity = distance/delta
	if distance > 0:
		stride_phase += TAU*distance/STEP_SOUND.STRIDES[gait]
		step_distance += distance
		steps.advance(step_distance,camera,1.0,gait)
		if procedural != null:
			update_location()

func handle_key(code: Key) -> void:
	if intro != null or menu.visible:
		return
	if code == KEY_TAB:
		toggle_map()
		return
	if chart.expanded:
		return
	if companion != null and code in [KEY_1,KEY_2] and not panel.scene_sheet:
		companion.answer(1 if code == KEY_1 else 2)
		return
	if code == KEY_I:
		panel.toggle_scene_sheet()
		return
	if code in GAIT_KEYS:
		set_gait(GAIT_KEYS.find(code))
		return
	match code:
		KEY_SPACE:
			if moving and procedural != null:
				end_route()
				return
			if moving:
				stopped = not stopped
				velocity = 0
				panel.stopped = stopped
				panel.queue_redraw()
			return
		KEY_R:
			set_gait((gait+1)%SPEEDS.size())
			return
		KEY_Z:
			if moving and not local_walk:
				return
			if procedural != null:
				var from := Vector2(camera.position.x,camera.position.z)
				var destination := Vector2(local_candidate.x,local_candidate.z)
				if camera.position.distance_to(local_candidate) > .50 and local_candidate.y == 1.5 \
						and procedural.segment_clear(from,destination):
					begin_route(PackedVector3Array([camera.position,local_candidate]),true)
			elif place == Place.CROSSING:
				begin_route(PackedVector3Array([camera.position,local_candidate]),true)
			return
		KEY_O:
			open_menu()
			menu.show_settings()
			return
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
			if moving:
				direction = -direction
				velocity = 0
				stopped = false
				panel.stopped = false
				walk_turn = .53 if not Ajustes.reduced_motion else 0.0
				panel.queue_redraw()
			elif passage_end >= 0:
				travel(place,true)
			elif not history.is_empty():
				travel(history.back(),true)
			elif code == KEY_ESCAPE:
				open_menu()
			return
	if moving:
		return
	var available := choices_here()
	if available.has(code):
		travel(available[code])
	elif procedural != null:
		if code == KEY_G and passage_end < 0 and place == procedural.exit_room and not escaped:
			escaped = true
			refresh()
			open_menu()
		return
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
			noise = maxf(noise,.74)
			chart.opened = true
			chart.lose_sanity(30)
			create_tween().tween_property(lid,"rotation:x",-1.32,.65)
			$Panel0.hide()
			$Luz0.hide()
			hum.volume_db = -39
			knock()
			refresh()

func _process(delta: float) -> void:
	if intro != null:
		return
	if not menu.visible and not chart.expanded:
		if not joystick_active or procedural == null:
			manual_look = maxf(0,manual_look-delta)
		var stick_held := panel.stick.visible and panel.stick.dragging
		var axis := panel.stick.axis() if stick_held else keyboard_axis()
		var tick := minf(delta,.10)
		if moving and procedural != null and not axis.is_zero_approx():
			end_route()
		if moving:
			if stick_held:
				look(panel.stick.axis()*LOOK_SPEED*tick)
			advance_route(tick)
		elif not axis.is_zero_approx() and tick > 0.0:
			advance_joystick(tick,axis)
		else:
			stop_joystick()
		if companion != null and not escaped:
			companion.tick(tick,camera,target_visible,noise)
			if companion.wake > 0 or panel.waking:
				panel.queue_redraw()
		chart.noise = noise
		noise = move_toward(noise,0.0,delta*.89)
		update_pulse(delta)
	chart.track(camera)
	elapsed += delta
	if procedural == null:
		var flicker := fmod(elapsed,8.0)
		var dim := flicker > 7.76 and sin(elapsed*65.0) > 0.0
		$Luz1.light_energy = .15 if dim else 1.7
		$Panel1.visible = not dim
	var effort: float = maxf(velocity,joystick_velocity)/SPEEDS[1]
	var bob := sin(stride_phase)*.012*effort + sin(elapsed*2.1)*.002*(1-effort)
	camera.v_offset = lerpf(camera.v_offset,0.0 if Ajustes.reduced_motion else bob,1-exp(-10.0*delta))

func update_pulse(delta: float) -> void:
	alarm = move_toward(alarm,0.0,delta*.09)
	var effort := maxf(velocity,joystick_velocity)/4.8
	var target := 66.0 + effort*69.0 + (0.0 if torch.visible else 24.0) + alarm*25.0
	pulse = lerpf(pulse,target,1-exp(-1.25*delta))
	beat_phase += delta*pulse/60.0
	if beat_phase >= 1:
		beat_phase = fposmod(beat_phase,1.0)
		if Ajustes.heartbeat_volume > 0:
			pulse_player.volume_db = linear_to_db(Ajustes.heartbeat_volume)-23.0
			pulse_player.play()
	chart.set_pulse(pulse,beat_phase)

func heartbeat() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 16000
	var data := PackedByteArray()
	data.resize(6400)
	for i in 3200:
		var t := i/16000.0
		var second := maxf(0,t-.105)
		var beat := sin(TAU*59.0*t)*exp(-47.0*t)
		beat += sin(TAU*48.0*second)*exp(-68.0*second)*.48
		data.encode_s16(i*2,roundi(beat*16000))
	wave.data = data
	return wave
