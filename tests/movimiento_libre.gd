extends "res://tests/c1_encuentro.gd"

func aim(axis: Vector2) -> void:
	var stick = level.panel.stick
	stick.visible = true
	stick.aim(stick.position+stick.CENTER+axis*stick.RANGE)

func physical(code: Key, held: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = held
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func run() -> void:
	if FileAccess.file_exists(SAVE.FILE):
		quit(2)
		return
	var settings = root.get_node("Ajustes")
	settings.set_double_press(false)
	for value in [42,98,117]:
		start({"semilla":value,"generador":1 if value != 98 else 2,"encuentro":{}})
		level.handle_key(KEY_1)
		level.set_gait(1)
		aim(Vector2.UP)
		tick(22)
		var point: Vector3 = level.camera.position
		check(level.passage_end == 1 and level.place == 0 and level.chart.visited.size()==1,"Pasillo")
		check(level.chart.traversed.size()==1 and level.chart.player==Vector2(point.x,point.z),"Mapa")
		level.open_menu()
		tick(4)
		check(level.camera.position == point,"Pausa")
		start(SAVE.read())
		check(level.camera.position.is_equal_approx(point) and level.passage_end==1 and npc.replies.despertar==1,"Reabrir")
		aim(Vector2.UP)
		level.look(Vector2(.7,0))
		var yaw: float = level.camera.rotation.y
		tick(1)
		check(is_equal_approx(level.camera.rotation.y,yaw),"Mirada")
		level.panel.stick.reset()
		tick(1)
		level.camera.rotation.y = 0
		aim(Vector2.UP)
		tick(22)
		check(level.place==1 and npc.crossings==1 and level.history==[0] and level.panel.stick.dragging,"Entrada única")
		var original: Vector3 = level.camera.position
		var boundary: float = level.procedural.rooms[1].end.y
		var sanity: int = level.chart.sanity
		level.torch.visible = false
		for offset in [.05,-.05,.05,-.05]:
			level.camera.position.z = boundary+offset
			level.update_location()
		level.camera.position = original
		check(npc.crossings==1 and level.chart.sanity==sanity and level.history==[0],"Oscilación")
		level.torch.visible = true
		aim(Vector2.DOWN)
		for frame in 60:
			tick(1)
			if level.camera.position.z >= 0:
				break
		check(level.place==0 and npc.crossings==2 and level.history.is_empty(),"Regreso")
		level.panel.stick.reset()
		tick(1)
		settings.set_double_press(true)
		level.refresh()
		level.panel.activate(KEY_UP,false)
		check(not level.moving,"Esperar segundo toque")
		level.panel.activate(KEY_UP,false)
		check(level.moving,"Confirmar ruta")
		for frame in 60:
			tick(1)
			if level.camera.position.z <= -9.5:
				break
		level.handle_key(KEY_SPACE)
		check(not level.moving and level.passage_end==1,"Cancelar en pasillo")
		level.handle_key(KEY_DOWN)
		tick(50)
		check(level.place==0 and npc.crossings==2 and not level.moving,"Volver sin visita falsa")
		settings.set_double_press(false)
		var plan = level.procedural
		for column in plan.columns:
			var hit: Vector2 = level.joystick_position(column+Vector2(2,0),column-Vector2(2,0))
			check(hit.x > column.x+.60 and plan.walkable(hit),"Pilar")
		var wall: Vector2 = level.joystick_position(Vector2(0,-10),Vector2(8,-10))
		check(wall.x < 1.78 and plan.walkable(wall),"Pared")
		print(value," posición ",point," cruces ",npc.crossings)
	start({"semilla":42,"generador":1,"sala":0,"posicion":Vector3(1,1.5,1)})
	check(npc==null and level.camera.position==Vector3(1,1.5,1),"B2")
	for key in [KEY_W,KEY_A,KEY_S,KEY_D]:
		level.camera.rotation = Vector3.ZERO
		level.camera.position = Vector3(0,1.5,0)
		physical(key,true)
		for frame in 14:
			level._process(.1)
		physical(key,false)
		var before: Vector3 = level.camera.position
		level._process(.1)
		var expected: Vector3 = {KEY_W:Vector3.FORWARD,KEY_A:Vector3.LEFT,KEY_S:Vector3.BACK,KEY_D:Vector3.RIGHT}[key]
		check(before.dot(expected)>1 and before==level.camera.position,"Tecla "+str(key))
	level.free()
	await create_timer(.3).timeout
	print("Errores: ",errors)
	quit(int(errors>0))
