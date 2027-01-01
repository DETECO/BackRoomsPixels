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
		intro.pose(2.2)
		intro.toggle_pause()
		intro._process(.1)
		check(intro.time==2.2 and intro.sound.stream_paused,"Pausa")
		intro.toggle_pause()
		intro.pose(3.8)
		check(intro.dark==1 and level.hum.stream_paused,"Desmayo")
		intro.pose(5.9)
		check(not level.hum.stream_paused and level.camera.position==initial,"Recuperación")
		if style==2:
			check(intro.lens.position==initial and intro.lens.rotation==level.camera.rotation,"Reducido")
		if style==1:
			intro.pose(7)
			intro._process(.01)
		else:
			var event := InputEventScreenTouch.new()
			event.pressed = true
			event.position = intro.button_area(true).get_center()
			intro._input(event)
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
