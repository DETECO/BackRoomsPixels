extends SceneTree

const GENERATED := preload("res://scripts/plano_procedural.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)

func verify_seed(value: int, chart: Control) -> String:
	var plan := GENERATED.new(value,1)
	var replay := GENERATED.new(value,1)
	var prefix := "Semilla %d: " % value
	check(plan.rooms == replay.rooms and plan.neighbors == replay.neighbors and plan.corridors == replay.corridors
		and plan.cells == replay.cells and plan.columns == replay.columns and plan.reserved == replay.reserved
		and plan.damp_rooms == replay.damp_rooms,prefix+"reproducibilidad")
	check(plan.rooms.size() >= 8 and plan.rooms.size() <= 10,prefix+"presupuesto de salas")
	check(plan.neighbors[0].has(1) and plan.direction_to(0,1) == Vector2i.UP,prefix+"pasillo inicial")
	check(plan.walkable(Vector2(plan.centers[0])),prefix+"inicio despejado")
	var reached := {0:true}
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var room: int = queue.pop_back()
		for neighbor in plan.neighbors[room]:
			if not reached.has(neighbor):
				reached[neighbor] = true
				queue.append(neighbor)
	check(reached.size() == plan.rooms.size(),prefix+"todas las salas accesibles desde el inicio")
	var cell_reach := {plan.centers[0]:true}
	var tile_queue: Array[Vector2i] = [plan.centers[0]]
	while not tile_queue.is_empty():
		var tile: Vector2i = tile_queue.pop_back()
		for direction: Vector2i in GENERATED.CARDINALS:
			var other := tile+direction
			if plan.cells.has(other) and not cell_reach.has(other):
				cell_reach[other] = true
				tile_queue.append(other)
	check(cell_reach.size() == plan.cells.size(),prefix+"sin suelo ni corredores aislados")
	for room in plan.rooms.size():
		var neighbors := plan.neighbors[room]
		check(neighbors.size() in [1,2,3],prefix+"sala con salida alcanzable")
		for neighbor in neighbors:
			check(plan.neighbors[neighbor].has(room),prefix+"regreso por la misma conexión")
			if room >= neighbor:
				continue
			var path := plan.path(room,neighbor)
			var length := path[0].distance_to(path[1])
			var clear := true
			for sample in range(ceili(length*8)+1):
				var at := path[0].move_toward(path[1],sample*.125)
				clear = clear and plan.walkable(Vector2(at.x,at.z))
			var gate := plan.doorway(room,neighbor).get_center()
			check(clear and plan.walkable(Vector2(gate.x,gate.z)),prefix+"pasillo y umbral con holgura")
	for column in plan.columns:
		check(not plan.walkable(column),prefix+"pilar sólido en el plano de colisión")
	check(not plan.walkable(Vector2(-100,-100)),prefix+"exterior bloqueado")
	var marks := {}
	for marker in plan.reserved.values():
		var at := Vector2(marker.x,marker.z)
		marks[plan.room_at(at)] = true
		check(plan.walkable(at) and plan.room_at(at) > 0,prefix+"marcador reservado seguro y fuera del inicio")
	check(marks.size()==3,prefix+"reservas en módulos distintos")
	chart.procedural = plan
	chart.visited = {0:true}
	chart.traversed.clear()
	var view: Dictionary = chart.procedural_footprints()
	check(view.size() == 1 and view[plan.rooms[0]],prefix+"mapa inicial según vecindad real")
	for room in reached:
		chart.discover(room)
	for edge in plan.corridors:
		chart.traversed[edge] = true
	view = chart.procedural_footprints()
	var matches := view.size() == plan.footprints().size()
	for footprint in plan.footprints():
		matches = matches and view.get(footprint,false)
	check(matches,prefix+"minimapa completo comparte geometría y pasillos")
	return str([plan.rooms,plan.corridors])

func verify_scene() -> void:
	var level: Node = load("res://scenes/nivel_0.tscn").instantiate()
	root.add_child(level)
	await process_frame
	var before: Vector3 = level.camera.position
	level.resume()
	if level.procedural == null:
		check(level.choices_here() == {KEY_LEFT:2,KEY_UP:3,KEY_RIGHT:4},"mapa original al arrancar sin semilla")
		check(level.get_node("Salas").photograph != null and before == Vector3(0,1.5,4.5),"inicio y objetos del mapa original")
	else:
		check(level.procedural.seed_value==42 and before==Vector3(0,1.5,0),"arranque habitual con --semilla=42")
		check(level.get_node("Salas").cells==level.procedural.cells,"la escena usa las casillas verificadas")
		check(not level.joystick_clear(Vector2.ZERO,Vector2(80,0)),"joystick acotado por el módulo")
		var settings := root.get_node("Ajustes")
		settings.double_press = true
		settings.picture = 2
		var center: Vector3 = level.route_target(KEY_UP,1).get_center()
		level.camera.look_at(center)
		var screen: Vector2 = level.camera.unproject_position(center)
		check(level.scene_action(screen)==KEY_UP,"doble toque apunta a la abertura dibujada")
		level.handle_key(KEY_UP)
		check(level.moving and level.travel_target==1,"trayecto guiado por el pasillo")
		for tick in 100:
			if not level.moving:
				break
			level.advance_route(.1)
		check(not level.moving and level.place==1 and level.chart.visited.has(1),"llegada y descubrimiento")
		level.handle_key(KEY_DOWN)
		for tick in 100:
			if not level.moving:
				break
			level.advance_route(.1)
		check(level.place==0 and level.history.is_empty(),"regreso funcional")
	level.queue_free()
	await process_frame

func run() -> void:
	if "--solo-escena" in OS.get_cmdline_user_args():
		await verify_scene()
		print("%d/%d comprobaciones de entrada" % [checks-failures,checks])
		quit(int(failures>0))
		return
	var chart: Control = load("res://scripts/mapa.gd").new()
	var distinct := {}
	for value in range(-64,64):
		distinct[verify_seed(value,chart)] = true
	chart.free()
	check(distinct.size()>=100,"al menos 100 planos distintos")
	await verify_scene()
	print("%d/%d comprobaciones, %d semillas, %d planos distintos" % [checks-failures,checks,128,distinct.size()])
	quit(int(failures>0))
