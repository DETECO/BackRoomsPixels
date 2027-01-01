extends "res://tests/c1_encuentro.gd"

const CODE := preload("res://scripts/codigo_partida.gd")
const PLAN := preload("res://scripts/plano_procedural.gd")

func check_actor(intro, at: float, label: String) -> void:
	intro.pose(at)
	var chest: Vector3 = npc.body.chest.global_position+Vector3.UP*.3
	check(npc.body.is_visible_in_tree() and intro.lens.is_position_in_frustum(chest),label)
	check(intro.dark < .7,"Oscuridad en "+label)

func run() -> void:
	if FileAccess.file_exists(SAVE.FILE):
		quit(2)
		return
	var settings = root.get_node("Ajustes")
	var sites := {}
	var variants := {}
	for style in 4:
		var value: int = [96,98,100,98][style]
		settings.set_picture(style%3)
		settings.set_double_press(style%2==1)
		settings.set_reduced_motion(style==3)
		var data := {"semilla":value,"generador":2,"encuentro":{}}
		var code := CODE.encode(data)
		var fresh := CODE.decode(code)
		fresh.inicio_nuevo = true
		start(fresh)
		var intro = level.intro
		var saved := SAVE.read()
		var body = npc.body
		check(not saved.has("inicio_nuevo") and CODE.encode(saved)==code,"Guardado inicial")
		check(level.procedural.rooms==PLAN.new(value,2).rooms,"Mapa conservado")
		check(not level.panel.visible and intro.lens.current,"Cámara temporal")
		sites[intro.hall.site] = true
		var variant := [intro.hall.site,intro.hall.phrases,intro.hall.gesture,intro.line]
		check(variants.get(value,variant)==variant,"Reproducible al cambiar de estilo")
		variants[value] = variant
		print(code," ",variant)
		var initial: Vector3 = level.camera.position
		var left: float = npc.remaining
		var npc_start: Vector3 = npc.position
		var extra: float = intro.EXTRA
		check(absf(intro.sound.stream.get_length()-intro.LENGTH)<.02,"Duración")
		level.handle_key(KEY_1)
		level._process(.1)
		check(npc.remaining==left and npc.question=="despertar","Diálogo bloqueado")
		check_actor(intro,1.4,"Mirada")
		check(body.head.rotation.y>1 and intro.actor.position.z>190,"Mirar al jugador")
		var first: Vector3 = intro.actor.position
		intro.look_at_scene(Vector2(-22,10))
		check_actor(intro,3.97,"Señalar")
		check(body.shoulders[1].rotation.x < -1.5 and first.z-intro.actor.position.z>.5,"Avance y gesto")
		intro.toggle_pause()
		intro._process(.1)
		check(intro.time==3.97 and intro.sound.stream_paused and intro.tracks[1].stream_paused,"Pausa")
		intro.toggle_pause()
		check_actor(intro,extra+2.01,"Cruce del suelo")
		check(intro.actor.position.y<-.4 and intro.hall.visible,"Pierde apoyo")
		var distortion: float = intro.picture.get_shader_parameter("rift")
		check((distortion>0)==(style!=3),"Distorsión y movimiento reducido")
		for r in [2.49,2.51]:
			intro.pose(extra+r)
			check(intro.dark==1,"Cubrir transición")
		check_actor(intro,extra+2.86,"Caída compartida")
		check(intro.actor.position.y>.5 and not intro.hall.visible,"En el aire")
		intro.pose(extra+3.2)
		var impact: float = intro.lens.position.y
		intro.pose(extra+3.24)
		if style!=3:
			check(impact>.18 and intro.lens.position.y>impact,"Amortiguación")
		check(body.knees[0].rotation.x>1.5 and intro.actor.position.is_equal_approx(npc_start),"Aterrizaje")
		intro.pose(extra+3.8)
		check(intro.dark==1 and level.hum.stream_paused,"Desmayo")
		check_actor(intro,extra+5.52,"Ayuda")
		check(body.shoulders[0].rotation.x<-.5 and npc.position==npc_start,"Ayuda sin desplazamiento")
		intro.pose(extra+5.9)
		check(not level.hum.stream_paused and level.camera.position==initial,"Recuperación")
		if style==3:
			check(intro.lens.position==initial and intro.lens.rotation==level.camera.rotation,"Reducido")
		if style==1:
			intro.pose(intro.LENGTH)
			check(intro.lens.transform.is_equal_approx(level.camera.transform),"Sin salto")
			intro._process(.01)
		else:
			var event := InputEventScreenTouch.new()
			event.pressed = true
			event.position = intro.button_area(true).get_center()
			intro._input(event)
		check(intro.picture.get_shader_parameter("rift")==0 and intro.picture.get_shader_parameter("defocus")==0,"Restaurar imagen")
		check(level.intro==null and level.panel.visible and level.camera.current and not intro.sound.playing,"Entrega del control")
		check(npc.body==body and body.get_parent()==npc and level.panel.stick.visible!=settings.double_press,"Figura y controles")
		level.handle_key(KEY_1)
		level.open_menu()
		start(SAVE.read())
		check(level.intro==null and npc.replies.despertar==1 and level.camera.position==initial,"Continuar")
	check(sites.size()==3,"Escenarios")
	start({"semilla":98,"generador":2,"encuentro":{},"inicio_nuevo":true})
	level.intro.pose(.75)
	level.intro.finish()
	check(npc.body.get_parent()==npc and npc.body.global_position.z<0 and npc.question=="despertar","Omisión durante caminata")
	start({"semilla":42,"generador":1,"inicio_nuevo":true})
	level.intro.pose(4)
	check(npc==null and level.intro.line.is_empty() and level.intro.tracks.size()==2,"Código sin compañero")
	level.intro.finish()
	level.free()
	await create_timer(.3).timeout
	print("Errores: ",errors)
	quit(int(errors>0))
