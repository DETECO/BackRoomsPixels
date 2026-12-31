extends SceneTree

const GEN := preload("res://scripts/plano_procedural.gd")
const SAVE := preload("res://scripts/partida_local.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func check_plan(seed_value: int) -> String:
	var plan := GEN.new(seed_value,GEN.VERSION)
	var twin := GEN.new(seed_value,GEN.VERSION)
	verify(plan.rooms == twin.rooms and plan.corridors == twin.corridors and plan.tags == twin.tags
		and plan.exit_room == twin.exit_room and plan.exit_wall == twin.exit_wall,"Reproducibilidad %d" % seed_value)
	verify(plan.rooms.size() in [11,12,13] and plan.corridors.size() >= plan.rooms.size()
		and plan.walkable(Vector2.ZERO),"Inicio y bucle %d" % seed_value)
	var reached := {0:true}
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var room: int = queue.pop_back()
		for other in plan.neighbors[room]:
			verify(plan.neighbors[other].has(room),"Conexión reversible")
			if not reached.has(other):
				reached[other] = true
				queue.append(other)
	verify(reached.size()==plan.rooms.size() and reached.has(plan.exit_room) and plan.exit_room != 0,"Salida alcanzable")
	var approach := plan.exit_target().get_center() - Vector3(plan.exit_wall.x,0,plan.exit_wall.y)*.4
	verify(plan.walkable(Vector2(approach.x,approach.z)),"Umbral despejado")
	for edge in plan.corridors:
		var route := plan.path(edge.x,edge.y)
		for i in 161:
			var at := route[0].lerp(route[1],i/160.0)
			verify(plan.walkable(Vector2(at.x,at.z)),"Colisión en corredor")
	for column in plan.columns:
		verify(not plan.walkable(column),"Pilar sólido")
	return str([plan.rooms,plan.corridors])

func run() -> void:
	var distinct := {}
	for value in range(128):
		distinct[check_plan(value)] = true
	verify(distinct.size() == 128,"128 diseños distintos")
	if FileAccess.file_exists(SAVE.FILE):
		printerr("Usa un directorio XDG_DATA_HOME aislado para la prueba de guardado.")
		quit(2)
		return
	var scene := load("res://scenes/nivel_0.tscn") as PackedScene
	var seed_value := 981402
	var first = scene.instantiate()
	first.next_snapshot = {"semilla":seed_value,"generador":GEN.VERSION}
	root.add_child(first)
	await process_frame
	var initial: Dictionary = first.chart.procedural_footprints()
	verify(initial.size() == 1,"Los pasillos ocultos no aparecen al empezar")
	first.handle_key(KEY_UP)
	for tick in 120:
		if not first.moving:
			break
		first.advance_route(.1)
	verify(first.place == 1,"Se puede avanzar con el control habitual")
	verify(first.chart.procedural_footprints().size() == 3,"Descubrimiento limitado a la ruta usada")
	first.camera.position.x += .5
	first.save_game()
	var stored := SAVE.read()
	verify(stored["semilla"] == seed_value and stored["sala"] == 1 and stored["caminos"].size() == 1,"Estado persistente")
	var expected: Vector3 = first.camera.position
	first.queue_free()
	await process_frame
	var next = scene.instantiate()
	next.next_snapshot = SAVE.read()
	root.add_child(next)
	await process_frame
	verify(next.place == 1 and next.camera.position.is_equal_approx(expected) and next.chart.visited.size() == 2
		and next.chart.traversed.size() == 1,"Carga conserva posición y descubrimiento")
	next.handle_key(KEY_DOWN)
	for tick in 120:
		if not next.moving:
			break
		next.advance_route(.1)
	verify(next.place == 0 and next.history.is_empty(),"Retorno tras cargar")
	next.place = next.procedural.exit_room
	next.refresh()
	verify(next.panel.options.has(KEY_G),"Salida disponible en menú contextual")
	next.handle_key(KEY_G)
	verify(next.escaped and next.menu.visible and SAVE.read().get("salida")==true,"La salida termina y guarda")
	next.queue_free()
	await process_frame
	print("B2: 128 semillas, %d diseños distintos, %d fallos" % [distinct.size(),failures])
	quit(int(failures>0))
