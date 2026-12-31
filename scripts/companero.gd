extends Node3D

# Encuentro temporal de C1. El cuerpo es una maqueta articulada sin colisión.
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
var trail := PackedVector2Array()
var phase := 0.0
var limbs: Array[Node3D] = []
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
		build_body()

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
		limbs.clear()
		trail.clear()
		changed.emit()
		return
	var next := here
	if why.is_empty():
		next = follow(here,player,dt)
	position = Vector3(next.x,0,next.y)
	var travel := next-here
	var facing := travel if travel.length() > .001 else player-next
	if facing.length() > .0001:
		rotation.y = lerp_angle(rotation.y,atan2(facing.x,facing.y),1-exp(-dt*7))
	phase += travel.length()*4.6
	for i in limbs.size():
		var swing := sin(phase)*.38 if not travel.is_zero_approx() else 0.0
		limbs[i].rotation.x = lerpf(limbs[i].rotation.x,swing*[-1,1,1,-1][i],minf(1,dt*12))

func clear_path(a: Vector2,b: Vector2) -> bool:
	for i in range(1,ceili(a.distance_to(b)/.12)+1):
		if not plan.walkable(a.move_toward(b,i*.12)):
			return false
	return true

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
		if here.distance_to(player) <= 2.1:
			return here
	if waiting > 0:
		return here
	var step := here.move_toward(trail[0],dt*(3.2+trust*.32))
	return step if clear_path(here,step) else here

func piece(parent: Node3D, at: Vector3, size: Vector3, color: String) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 1
	box.material = mat
	node.mesh = box
	node.position = at
	parent.add_child(node)

func build_body() -> void:
	piece(self,Vector3(0,1.16,0),Vector3(.41,.61,.26),"435251")
	piece(self,Vector3(0,1.44,0),Vector3(.44,.1,.29),"283337")
	piece(self,Vector3(0,1.62,0),Vector3(.235,.28,.225),"bc8661")
	piece(self,Vector3(0,1.755,0),Vector3(.26,.1,.25),"302528")
	piece(self,Vector3(0,1.65,-.09),Vector3(.26,.17,.09),"302528")
	piece(self,Vector3(0,1.16,-.18),Vector3(.34,.5,.18),"6d4532")
	piece(self,Vector3(0,1.07,-.28),Vector3(.3,.14,.05),"52382c")
	for side in [-1,1]:
		piece(self,Vector3(side*.056,1.644,.115),Vector3(.043,.02,.012),"3c2d27")
		piece(self,Vector3(side*.13,1.25,.14),Vector3(.05,.45,.025),"583d31")
		var leg := Node3D.new()
		leg.position = Vector3(side*.11,.89,0)
		add_child(leg)
		limbs.append(leg)
		piece(leg,Vector3(0,-.39,0),Vector3(.17,.8,.19),"353742")
		piece(leg,Vector3(0,-.82,.035),Vector3(.18,.14,.29),"231e1e")
		var arm := Node3D.new()
		arm.position = Vector3(side*.27,1.405,0)
		add_child(arm)
		limbs.append(arm)
		piece(arm,Vector3(0,-.245,0),Vector3(.135,.62,.19),"394747")
		piece(arm,Vector3(0,-.606,.01),Vector3(.11,.14,.13),"b27e5d")
