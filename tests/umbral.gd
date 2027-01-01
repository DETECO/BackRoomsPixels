extends "res://tests/c1_encuentro.gd"

func run() -> void:
	if FileAccess.file_exists(SAVE.FILE):
		quit(2)
		return
	var settings = root.get_node("Ajustes")
	var lines := {}
	for style in 3:
		settings.set_picture(style)
		settings.set_reduced_motion(style==2)
		start({"semilla":98+style,"generador":2,"encuentro":{},"inicio_nuevo":true})
		var intro = level.intro
		var saved := SAVE.read()
		check(not saved.has("inicio_nuevo") and saved.semilla==98+style,"Guardado inicial")
		check(not level.panel.visible and intro.lens.current,"Cámara temporal")
		lines[intro.line] = true
		var initial: Vector3 = level.camera.position
		var left: float = npc.remaining
		level.handle_key(KEY_1)
		level._process(.1)
		check(npc.remaining == left and npc.question=="despertar","Diálogo bloqueado")
		var npc_start: Vector3 = npc.position
		intro.pose(2.2)
		var distortion: float = intro.picture.get_shader_parameter("rift")
		check((distortion > 0) == (style!=2),"Distorsión y movimiento reducido")
		intro.toggle_pause()
		intro._process(.1)
		check(intro.time==2.2 and intro.sound.stream_paused,"Pausa")
		intro.toggle_pause()
		intro.pose(2.49)
		check(intro.dark==1,"Cubrir el final del vestíbulo")
		intro.pose(2.51)
		check(intro.dark==1,"Cubrir el inicio de la caída")
		intro.pose(3.2)
		var impact: float = intro.lens.position.y
		intro.pose(3.24)
		if style!=2:
			check(impact > .18 and intro.lens.position.y > impact,"Amortiguación")
		intro.pose(3.8)
		check(intro.dark==1 and level.hum.stream_paused,"Desmayo")
		intro.pose(5.52)
		check(npc.body.shoulders[0].rotation.x < -.5 and npc.position==npc_start,"Ayuda sin desplazamiento")
		intro.pose(5.9)
		check(not level.hum.stream_paused and level.camera.position==initial,"Recuperación")
		if style==2:
			check(intro.lens.position==initial and intro.lens.rotation==level.camera.rotation,"Reducido")
		if style==1:
			intro.pose(7)
			check(intro.lens.transform.is_equal_approx(level.camera.transform),"Sin salto al entregar el control")
			intro._process(.01)
		else:
			var event := InputEventScreenTouch.new()
			event.pressed = true
			event.position = intro.button_area(true).get_center()
			intro._input(event)
		check(intro.picture.get_shader_parameter("rift")==0 and intro.picture.get_shader_parameter("defocus")==0,"Restaurar imagen")
		check(level.intro==null and level.panel.visible and level.camera.current and not intro.sound.playing,"Entrega del control")
		level.handle_key(KEY_1)
		level.open_menu()
		start(SAVE.read())
		check(level.intro==null and npc.replies.despertar==1 and level.camera.position==initial,"Continuar")
	check(lines.size()==3,"Variación")
	level.free()
	await create_timer(.3).timeout
	print("Errores: ",errors)
	quit(int(errors>0))
