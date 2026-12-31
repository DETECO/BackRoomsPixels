extends Node3D

# Encuentro temporal de C1. Presentación articulada sin colisión.
const GEN := preload("res://scripts/plano_procedural.gd")
const LINES := {
	"despertar":["Te desmayaste. ¿Me oyes?", "Sí. Gracias", "¿Dónde estamos?"],
	"ruido":["¿Oíste eso detrás de mí?", "Espera un poco", "Sigue conmigo"],
	"ruta":["Hay otro camino. ¿Vamos juntos?", "Vamos juntos", "Voy por mi cuenta"],
	"aviso":["¡Espera! No te veo bien.", "Aquí estoy", "Te espero adelante"],
}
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
	return {"respuestas":replies.duplicate(),"confianza":trust,"separacion":separation,
		"tramos":crossings,"direccion":last_direction,"giro":turned,"espera":waiting,
		"pausa":delay,"pregunta":question,"tiempo":remaining,"cuerpo":position,
		"angulo":rotation.y,"huellas":trail.duplicate()}

func ask(id: String) -> void:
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
	if (choice == 1 and id != "ruido") or (choice == 2 and id == "ruido"):
		trust += 1
	if choice != 0:
		match id:
			"despertar": reaction = "Despacio. Te ayudo." if choice == 1 else "No sé. Antes había una escalera."
			"ruido": reaction = "Me quedo aquí un momento." if choice == 1 else "Voy detrás de ti."
			"ruta": reaction = "No nos perdamos de vista." if choice == 1 else "Está bien. Me quedo aquí."
			"aviso": reaction = "Ya te veo." if choice == 1 else "¡No te alejes!"
	if id == "ruido" and choice == 1:
		waiting = 4.0
	changed.emit()

func arrived(heading: Vector2i) -> void:
	crossings += 1
	turned = last_direction != Vector2i.ZERO and Vector2(last_direction).dot(Vector2(heading)) == 0
	last_direction = heading

func reason() -> String:
	if replies.get("ruta") == 2:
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
	elif delay <= 0 and gap < 8:
		if not replies.has("ruido") and ((noise > .1 and player.length() > 5) or crossings > 0):
			ask("ruido")
		elif crossings > 0 and replies.has("ruido") and not replies.has("ruta"):
			ask("ruta")
		elif replies.has("ruta") and replies.ruta != 2 and not replies.has("aviso"):
			ask("aviso")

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
	var next := yield_space(here,player,movement,dt)
	if next == here and why.is_empty() and not (gap < 3.2 and movement.dot(here-player) > 0):
		next = follow(here,player,dt)
	position = Vector3(next.x,0,next.y)
	var travel := next-here
	var facing := travel if travel.length() > .001 else player-next
	var turn := 0.0
	if facing.length() > .0001:
		turn = angle_difference(rotation.y,atan2(facing.x,facing.y))
		rotation.y += clampf(turn*(1-exp(-dt*8)),-dt*4.5,dt*4.5)
	body.animate(dt,travel.length(),turn,not question.is_empty() or not reaction.is_empty())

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
