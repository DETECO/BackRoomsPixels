extends "res://tests/c1_encuentro.gd"

const GRAPH := preload("res://scripts/dialogos.gd")

func run() -> void:
	if FileAccess.file_exists(SAVE.FILE):
		quit(2)
		return
	check(GRAPH.valid(GRAPH.NODES),"Grafo inválido")
	var broken := GRAPH.NODES.duplicate(true)
	broken.ruta.branches[1].to = "inexistente"
	check(not GRAPH.valid(broken),"Destino inválido aceptado")
	# Instantánea anterior al grafo. No repetir el despertar ni perder confianza.
	start({"semilla":98,"generador":2,"encuentro":{"respuestas":{"despertar":1},"confianza":1}})
	tick(5)
	check(npc.question.is_empty() and npc.trust == 1 and npc.destination == "ruido","Migración C1")
	var explored := {}
	for value in [98,99,100]:
		start({"semilla":value,"generador":2,"encuentro":{}})
		if value != 99:
			level.handle_key(KEY_1)
		else:
			tick(103)
			check(npc.replies.get("despertar") == 0,"Silencio")
		level.camera.rotation.y = PI
		tick(71)
		check(npc.goal == "explorar" and npc.position.length() > 5,"Iniciativa")
		level.open_menu()
		var saved: Dictionary = npc.snapshot()
		start(SAVE.read())
		check(npc.snapshot() == saved,"Recarga en camino")
		for frame in 220:
			if npc.goal == "inspeccionar":
				break
			tick(1)
		check(npc.goal == "inspeccionar","No llegó a la luz")
		check(npc.known.has(npc.scout_room) and level.chart.visited.size()==1,"Mapa independiente")
		explored[npc.scout_room] = true
		for frame in 180:
			if npc.question == "hallazgo":
				break
			tick(1)
		check(npc.question == "hallazgo" and npc.position.length() < 3,"Regreso")
		if value == 99:
			tick(105)
		else:
			level.handle_key(KEY_1 if value == 98 else KEY_2)
		check(npc.flags.has("compartido") == (value==98),"Compartir sin permiso")
		level.open_menu()
		start(SAVE.read())
		tick(45)
		check(npc.question.is_empty() and npc.replies.has("hallazgo"),"Repetición")
		print(value," sala ",npc.scout_room," ",npc.report," respuesta ",npc.replies.get("hallazgo"))
		go(1)
		check(npc.question == "ruido","Transición a C1")
	check(explored.size() > 1,"Falta variedad")
	start({"semilla":98,"generador":2,"encuentro":{}})
	level.handle_key(KEY_1)
	tick(80)
	go(1)
	tick(160)
	check(npc.position.distance_to(level.camera.position) < 4,"No recupera al jugador en movimiento")
	level.free()
	await create_timer(.45).timeout
	quit(1 if errors else 0)
