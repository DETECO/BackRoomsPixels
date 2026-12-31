extends Node3D

# Encuentro temporal de C1. Presentación articulada sin colisión.
const GEN := preload("res://scripts/plano_procedural.gd")
const GRAPH := preload("res://scripts/dialogos.gd")
var flags := {}
var destination := "ruido"
var known := {0:true}
var goal := "seguir"
var scout_room := -1
var idle := 0.0
var pause := 0.0
var waypoint := Vector2.ZERO
var report := ""
var scout_speed := 0.0
var plan: GEN
var replies := {}
var reaction := ""
var trust := 0
var separation := ""
var question := ""
var remaining := 0.0
var delay := 0.0
var waiting := 0.0
var wake := 0.0
var crossings := 0
var last_direction := Vector2i.ZERO
var turned := false
var last_player := Vector2.INF
var trail := PackedVector2Array()
const BODY := preload("res://scripts/superviviente.gd")
var body: BODY
signal changed

func setup(layout: GEN, data: Dictionary) -> void:
	plan = layout
	position = Vector3(.78,0,-2.85)
	if data.is_empty():
		wake = 1.25
		ask("despertar")
	else:
		replies = data.get("respuestas",{}).duplicate()
		flags = data.get("marcas",{}).duplicate()
		destination = data.get("destino","aviso" if replies.has("ruta") else ("ruta" if replies.has("ruido") else "ruido"))
		known = data.get("conocidas",{0:true}).duplicate()
		goal = data.get("objetivo","seguir")
		scout_room = data.get("explorada",-1)
		pause = data.get("demora",0.0)
		idle = data.get("quietud",0.0)
		waypoint = data.get("paso",Vector2.ZERO)
		report = data.get("informe","")
		scout_speed = data.get("ritmo",0.0)
		reaction = data.get("frase","")
		trust = data.get("confianza",0)
		separation = data.get("separacion","")
		crossings = data.get("tramos",0)
		last_direction = data.get("direccion",Vector2i.ZERO)
		turned = data.get("giro",false)
		waiting = data.get("espera",0.0)
		delay = data.get("pausa",0.0)
		question = data.get("pregunta","")
		remaining = data.get("tiempo",0.0)
		position = data.get("cuerpo",position)
		rotation.y = data.get("angulo",0.0)
		trail = data.get("huellas",PackedVector2Array())
	if separation.is_empty():
		body = BODY.new()
		add_child(body)
		body.animate(0,0,0,false)

func snapshot() -> Dictionary:
	return {"marcas":flags.duplicate(),"destino":destination,"conocidas":known.duplicate(),
		"objetivo":goal,"explorada":scout_room,"demora":pause,"quietud":idle,
		"paso":waypoint,"informe":report,"ritmo":scout_speed,"frase":reaction,
		"respuestas":replies.duplicate(),"confianza":trust,"separacion":separation,
		"tramos":crossings,"direccion":last_direction,"giro":turned,"espera":waiting,
		"pausa":delay,"pregunta":question,"tiempo":remaining,"cuerpo":position,
		"angulo":rotation.y,"huellas":trail.duplicate()}

func ask(id: String) -> void:
	if not GRAPH.available(id,replies):
		return
	question = id
	remaining = 10.0
	changed.emit()

func answer(choice: int) -> void:
	if question.is_empty():
		return
	var id := question
	replies[id] = choice # 0 registra silencio, nunca una decisión por el jugador.
	question = ""
	delay = 1.6
	var edge: Dictionary = GRAPH.NODES[id].branches[choice]
	destination = edge.to
	trust += edge.get("trust",0)
	waiting = edge.get("wait",waiting)
	reaction = edge.get("say","")
	if edge.has("flag"):
		flags[edge.flag] = true
	if id == "hallazgo" and choice == 1:
		reaction = report
		delay = 3.6
	changed.emit()

func arrived(heading: Vector2i) -> void:
	crossings += 1
	turned = last_direction != Vector2i.ZERO and Vector2(last_direction).dot(Vector2(heading)) == 0
	last_direction = heading

func reason() -> String:
	if flags.has("solo") or replies.get("ruta") == 2:
		return "decision"
	if not replies.has("aviso") or delay > 0:
		return ""
	var extra := 1 if replies.aviso == 1 else 0
	if crossings < 1 + extra:
		return ""
	if plan.seed_value % 2 == 0 and crossings < 3 + extra:
		return "esquina" if turned else ""
	return "distancia"

func tick(dt: float, camera: Camera3D, visible_line: Callable, noise: float) -> void:
	if not separation.is_empty():
		return
	var player := Vector2(camera.position.x,camera.position.z)
	var here := Vector2(position.x,position.z)
	var gap := here.distance_to(player)
	wake = maxf(0,wake-dt)
	waiting = maxf(0,waiting-dt)
	delay = maxf(0,delay-dt)
	if delay <= 0 and not reaction.is_empty():
		reaction = ""
		changed.emit()
	if not question.is_empty():
		remaining -= dt
		if remaining <= 0 or gap > 13:
			answer(0)
	elif delay <= 0 and gap < 8 and goal == "seguir":
		if destination == "hallazgo" and gap < 3.1 and clear_path(here,player):
			ask(destination)
		elif destination == "ruido" and ((noise > .1 and player.length() > 5) or crossings > 0):
			ask(destination)
		elif (destination == "ruta" and crossings > 0) or destination == "aviso":
			ask(destination)

	var why := reason()
	var hidden := false
	if not why.is_empty() and gap > 7:
		hidden = true
		for side in [-.4,0,.4]:
			for height in [.1,1.0,1.8]:
				var sample: Vector3 = position+camera.basis.x*side+Vector3.UP*height
				if camera.is_position_in_frustum(sample) and visible_line.call(camera.position,sample):
					hidden = false
	if not why.is_empty() and gap > 7 and hidden:
		separation = why
		reaction = ""
		for child in get_children():
			child.queue_free()
		body = null
		trail.clear()
		changed.emit()
		return
	var movement := player-last_player if last_player.is_finite() else Vector2.ZERO
	last_player = player
	var room := plan.room_at(here)
	if room >= 0:
		known[room] = true
	if goal == "seguir" and scout_room < 0 and crossings == 0 and destination == "ruido" and question.is_empty():
		idle = idle+dt if player.length() < .45 and movement.is_zero_approx() and delay <= 0 else 0.0
		if idle >= 2.0:
			choose_goal(here,noise)
	var next := yield_space(here,player,movement,dt)
	if goal != "seguir":
		if next == here:
			next = explore(here,player,dt)
	elif next == here and why.is_empty() and not (gap < 3.2 and movement.dot(here-player) > 0):
		next = follow(here,player,dt)
	position = Vector3(next.x,0,next.y)
	var travel := next-here
	var facing := travel if travel.length() > .001 else player-next
	if goal == "inspeccionar":
		facing = Vector2(plan.centers[scout_room])-next
	var turn := 0.0
	if facing.length() > .0001:
		turn = angle_difference(rotation.y,atan2(facing.x,facing.y))
		rotation.y += clampf(turn*(1-exp(-dt*8)),-dt*4.5,dt*4.5)
	body.animate(dt,travel.length(),turn,not question.is_empty() or not reaction.is_empty(),goal == "inspeccionar")

func clear_path(a: Vector2,b: Vector2) -> bool:
	for i in range(1,ceili(a.distance_to(b)/.12)+1):
		if not plan.walkable(a.move_toward(b,i*.12)):
			return false
	return true

# La trayectoria del jugador determina el lado de paso, incluso al mirar atrás.
func yield_space(here: Vector2, player: Vector2, movement: Vector2, dt: float) -> Vector2:
	var offset := here-player
	if offset.length() > 3.2:
		return here
	var forward := movement.normalized()
	var side := forward.orthogonal()
	var lateral := offset.dot(side)
	var ahead := offset.dot(forward)
	if side.is_zero_approx() or ahead < -.25 or absf(lateral) >= 1.25:
		if offset.length() >= 1.05:
			return here
		side = offset.normalized()

	elif lateral < 0:
		side = -side
	# Probar el lado libre antes de entrar en un rincón o rozar un pilar.
	for direction: Vector2 in [side,-side,offset.normalized()]:
		if offset.dot(direction) < -.2:
			continue
		var margin := 1.25-offset.dot(direction)
		var target := here+direction*margin
		if margin > 0 and clear_path(here,target) and clear_path(target,player):
			return here.move_toward(target,dt*3.45)
	return here

func follow(here: Vector2, player: Vector2, dt: float) -> Vector2:
	if crossings == 0 and player.length() < .25 and trail.is_empty():
		return here
	# Conserva los giros del recorrido hasta que se pueda acortar sin cruzar muros.
	if trail.is_empty() or trail[-1].distance_to(player) > .24:
		trail.append(player)
	while trail.size() > 1 and here.distance_to(trail[0]) < .05:
		trail.remove_at(0)
	if clear_path(here,player):
		trail.clear()
		trail.append(player)
		var room := here.distance_to(player)-2.1
		if room <= .001 or waiting > 0:
			return here
		var speed := minf(3.2+trust*.32,sqrt(14.0*room))
		return here.move_toward(player,minf(room,speed*dt))
	if waiting > 0:
		return here
	var step := here.move_toward(trail[0],dt*(3.2+trust*.32))
	return step if clear_path(here,step) else here

# Una salida corta desde el umbral. El punto intermedio evita pasar por el jugador.
func choose_goal(here: Vector2, noise: float) -> void:
	var best := 3.0 + noise*6 + trust*.4
	for room in plan.neighbors[0]:
		if known.has(room):
			continue
		var direction := Vector2(plan.direction_to(0,room))
		if direction.y > 0:
			continue # No cruzar el punto de despertar para investigar a espaldas del jugador.
		var via := Vector2(1.4*direction.x,-1.6) if direction.x else Vector2(1.35,1.6*direction.y)
		var target := Vector2(plan.centers[room])-direction*1.45
		if not clear_path(here,via) or not clear_path(via,target):
			continue
		var score := 4.0 + (1.0 if room == 1 else 0.0)
		if plan.tags[room].luz == "tenue":
			score += 2.0 + trust
		if plan.neighbors[room].size() == 3:
			score += 1.5
		if plan.tags[room].humedad == "humeda":
			score += 1.3
		if score > best:
			best = score
			scout_room = room
			waypoint = via
	idle = 0
	if scout_room >= 0:
		goal = "salir"
		reaction = "Voy a mirar. Vuelvo enseguida."
		delay = 1.9
		trail.clear()
		changed.emit()

func explore(here: Vector2, player: Vector2, dt: float) -> Vector2:
	var center := Vector2(plan.centers[scout_room])
	var target := center-center.normalized()*1.45
	var gap := here.distance_to(player)
	# Mantener un camino de regreso aunque el jugador cambie de pasillo.
	if trail.is_empty() or trail[-1].distance_to(player) > .3:
		trail.append(player)
	if goal == "inspeccionar":
		pause -= dt
		if pause > 0:
			return here
		goal = "volver"
		changed.emit()
	if goal == "volver" and gap <= 2.5 and clear_path(here,player):
		goal = "seguir"
		trail.clear()
		if not report.is_empty():
			destination = "hallazgo"
		changed.emit()
		return here
	if goal == "salir" and here.distance_to(waypoint) < .04:
		goal = "explorar"
	if goal == "explorar" and here.distance_to(target) < .04:
		known[scout_room] = true
		var label: String = ["Oeste","Norte","Este","Sur"][GEN.CARDINALS.find(plan.direction_to(0,scout_room))]
		var detail := "hay %d accesos." % plan.neighbors[scout_room].size() if plan.neighbors[scout_room].size() > 1 else "es un callejón."
		if plan.tags[scout_room].humedad == "humeda":
			detail = "hay humedad."
		if plan.tags[scout_room].luz == "tenue":
			detail = "la luz es débil."
		report = "Al %s, %s" % [label.to_lower(),detail]
		goal = "inspeccionar"
		scout_speed = 0
		pause = 2.2
		changed.emit()
		return here
	if goal != "volver" and (player.length() > 3.5 or gap < 1.4):
		goal = "volver"
	var aim := target if goal == "explorar" else waypoint
	if goal == "volver":
		if clear_path(here,player):
			aim = player
		elif here.distance_to(waypoint) < .08:
			goal = "seguir"
			if not report.is_empty():
				destination = "hallazgo"
			changed.emit()
			return here
	if not clear_path(here,aim):
		goal = "volver"
		return here
	var heading := aim-here
	var turn := absf(angle_difference(rotation.y,atan2(heading.x,heading.y)))
	var speed := minf(2.85,sqrt(10.0*heading.length()))
	scout_speed = move_toward(scout_speed,speed if turn < .65 else .18,dt*5)
	return here.move_toward(aim,scout_speed*dt)
