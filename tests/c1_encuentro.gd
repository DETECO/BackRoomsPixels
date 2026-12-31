extends SceneTree

const SAVE := preload("res://scripts/partida_local.gd")
var errors := 0
var level
var npc

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr(label)

func start(data: Dictionary) -> void:
	if is_instance_valid(level):
		level.free()
	level = load("res://scenes/nivel_0.tscn").instantiate()
	level.next_snapshot = data
	root.add_child(level)
	npc = level.companion

func tick(count: int) -> void:
	for i in count:
		var before: Vector3 = npc.position
		level._process(.1)
		check(before.distance_to(npc.position) < .45,"Salto visible")
		check(level.procedural.walkable(Vector2(npc.position.x,npc.position.z)),"Colisión")

func go(room: int) -> void:
	check(level.procedural.neighbors[level.place].has(room),"Ruta inválida")
	level.travel(room)
	for i in 180:
		tick(1)
		if not level.moving:
			break
	check(level.place == room,"Paso bloqueado")

func check_motion() -> void:
	for i in 8:
		start({"semilla":98,"generador":2,"encuentro":{}})
		var stick = level.panel.stick
		stick.visible = true
		var axis := Vector2.UP.rotated(i*PI/4)
		stick.aim(stick.position+stick.CENTER+axis*stick.RANGE)
		for frame in 15:
			var before: Vector3 = level.camera.position
			tick(1)
			var step: Vector3 = level.camera.position-before
			if step.length() > .001:
				check(step.angle_to(-level.camera.basis.z) < .36,"Paso antes del giro")
		check(level.camera.position.distance_to(Vector3(0,1.5,0)) > 1,"Palanca inmóvil")
	for gait in 3:
		start({"semilla":98,"generador":2,"encuentro":{}})
		level.set_gait(gait)
		for key in [KEY_UP,KEY_DOWN]:
			level.handle_key(key)
			for frame in 170:
				tick(1)
				var player: Vector3 = level.camera.position
				player.y = 0
				check(npc.position.distance_to(player) >= 1.0,"Cruce demasiado próximo")
				if not level.moving:
					break
			check(not level.moving,"Ruta bloqueada")
		check(level.place == 0,"Regreso fallido")
	start({"semilla":99,"generador":2,"encuentro":{}})
	level.handle_key(KEY_UP)
	tick(20)
	level.look(Vector2(PI,0))
	tick(8)
	check(level.camera.basis.z.z < -.99 and level.camera.position.z < -5,"Mirada voluntaria")

func run() -> void:
	if FileAccess.file_exists(SAVE.FILE):
		quit(2)
		return
	start({"semilla":98,"generador":2,"sala":0})
	check(npc == null,"Guardado B2 modificado")
	check_motion()
	for value in [98,99,100]:
		start({"semilla":value,"generador":2,"encuentro":{}})
		check(npc.question == "despertar","Despertar")
		if value == 99:
			tick(105)
			check(npc.replies.get("despertar") == 0 and npc.trust == 0,"Silencio")
		else:
			level.handle_key(KEY_1)
		go(1)
		check(npc.position.z < -14,"Seguimiento")
		check(npc.question == "ruido","Reacción")
		level.handle_key(KEY_1)
		var at: Vector3 = npc.position
		tick(18)
		check(npc.position == at and npc.question == "ruta","Espera y ruta")
		level.handle_key(KEY_2 if value == 100 else KEY_1)
		level.open_menu()
		var saved: Dictionary = npc.snapshot()
		start(SAVE.read())
		check(npc.snapshot() == saved and npc.question.is_empty(),"Restaurar encuentro")
		tick(25)
		if value != 100:
			check(npc.question == "aviso","Señal previa")
			level.handle_key(KEY_2)
			tick(18)
		go(3)
		go(2)
		var expected := "decision" if value == 100 else ("esquina" if value == 98 else "distancia")
		check(npc.separation == expected,"Separación %s / %s" % [expected,npc.separation])
		start(SAVE.read())
		check(npc.separation == expected and npc.get_child_count() == 0,"Reaparición")
		var plan = level.procedural
		var queue := [level.place]
		var paths := {level.place:[]}
		while not queue.is_empty():
			var room: int = queue.pop_front()
			for other in plan.neighbors[room]:
				if not paths.has(other):
					paths[other] = paths[room]+[other]
					queue.append(other)
		for room in paths[plan.exit_room]:
			go(room)
		level.handle_key(KEY_G)
		check(level.escaped,"Salida bloqueada")
		print(value," ",npc.separation," salida=",level.escaped)
	level.free()
	await create_timer(.45).timeout
	quit(1 if errors else 0)
