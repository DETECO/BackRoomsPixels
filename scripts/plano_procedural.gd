extends RefCounted

const SPACING := 20
const PASSAGE_HALF_WIDTH := 2
const CLEARANCE := .23
const CARDINALS := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const BOARD := Rect2i(-2,-3,5,6)
const START := 0
const VERSION := 2

var seed_value: int
var version: int
var tags: Array[Dictionary] = []
var exit_room: int
var exit_wall: Vector2i
var rooms: Array[Rect2i] = []
var centers: Array[Vector2i] = []
var neighbors: Array[PackedInt32Array] = []
var corridors: Dictionary[Vector2i,Rect2i] = {}
var cells: Dictionary[Vector2i,bool] = {}
var room_cells: Dictionary[Vector2i,int] = {}
var passage_cells: Dictionary[Vector2i,Vector2i] = {}
var pillar_cells: Dictionary[Vector2i,Rect2] = {}
var columns: Array[Vector2] = []
var damp_rooms: Array[int] = []
var reserved: Dictionary[String,Vector3] = {}

func _init(value: int, revision := 0) -> void:
	seed_value = value
	version = revision if revision != 0 else (1 if value in [42,117] else VERSION)
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	var slots: Dictionary[Vector2i,int] = {}
	add_room(Vector2i.ZERO,slots,rng)
	add_room(Vector2i.UP,slots,rng)
	connect_rooms(0,1)
	var count := rng.randi_range(8,10) if version == 1 else rng.randi_range(11,13)
	if version >= 2:
		var side := Vector2i.RIGHT if rng.randi_range(0,1) == 0 else Vector2i.LEFT
		var near := add_room(side,slots,rng)
		var far := add_room(side+Vector2i.UP,slots,rng)
		connect_rooms(0,near)
		connect_rooms(near,far)
		connect_rooms(far,1)
	while rooms.size() < count:
		var frontier: Array[Vector2i] = []
		for slot in slots:
			if neighbors[slots[slot]].size() >= 3:
				continue
			for index in CARDINALS.size():
				var next := slot+Vector2i(CARDINALS[index])
				if BOARD.has_point(next) and not slots.has(next):
					frontier.append(Vector2i(slots[slot],index))
		if frontier.is_empty():
			break
		var choice := frontier[rng.randi_range(0,frontier.size()-1)]
		var slot := centers[choice.x]/SPACING + Vector2i(CARDINALS[choice.y])
		connect_rooms(choice.x,add_room(slot,slots,rng))
	var shortcuts: Array[Vector2i] = []
	for slot in slots:
		var room := slots[slot]
		for direction: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
			var other := slots.get(slot+direction,-1) as int
			if other >= 0 and not neighbors[room].has(other) and neighbors[room].size() < 3 and neighbors[other].size() < 3:
				shortcuts.append(Vector2i(room,other))
	if not shortcuts.is_empty():
		var shortcut := shortcuts[rng.randi_range(0,shortcuts.size()-1)]
		connect_rooms(shortcut.x,shortcut.y)
	for id in rooms.size():
		var rect := rooms[id]
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				room_cells[Vector2i(x,y)] = id
				cells[Vector2i(x,y)] = true
	for column in columns:
		var box := Rect2(column-Vector2(.39,.41),Vector2(.78,.82)).grow(CLEARANCE)
		for y in range(floori(box.position.y),ceili(box.end.y)):
			for x in range(floori(box.position.x),ceili(box.end.x)):
				pillar_cells[Vector2i(x,y)] = box
	for connection in corridors:
		var rect := corridors[connection]
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				cells[Vector2i(x,y)] = true
				passage_cells[Vector2i(x,y)] = connection
	var marker_rooms := range(1,rooms.size())
	for kind in ["companero","anomalia","escondite"]:
		var choice := rng.randi_range(0,marker_rooms.size()-1)
		reserved[kind] = stop(marker_rooms[choice])+Vector3(2,0,-2)
		marker_rooms.remove_at(choice)

	build_tags()
	find_exit()

func build_tags() -> void:
	for room in rooms.size():
		var size := rooms[room].size
		var module := "sala"
		if neighbors[room].size() == 3:
			module = "interseccion"
		elif neighbors[room].size() == 1:
			module = "callejon"
		elif mini(size.x,size.y) <= 6:
			module = "estrecha"
		elif size.x*size.y >= 140:
			module = "ancha"
		var stop_at := stop(room)
		if reserved["anomalia"].distance_to(stop_at) < 3.0:
			module = "rara"
		var damp := damp_rooms.has(room)
		tags.append({
			"modulo": module,
			"luz": "tenue" if module == "rara" else "fluorescente",
			"humedad": "humeda" if damp else "seca",
			"superficie": "moqueta",
			"acustica": "amplia" if size.x*size.y >= 120 else "contenida",
		})

func find_exit() -> void:
	var distances := {START:0}
	var queue: Array[int] = [START]
	var index := 0
	while index < queue.size():
		var room := queue[index]
		index += 1
		for other in neighbors[room]:
			if not distances.has(other):
				distances[other] = distances[room]+1
				queue.append(other)
	exit_room = queue.back()
	for direction: Vector2i in CARDINALS:
		var occupied := false
		for other in neighbors[exit_room]:
			occupied = occupied or direction_to(exit_room,other) == direction
		if not occupied:
			exit_wall = direction
			break

func exit_target() -> AABB:
	# Place the threshold against an unused wall, inside the walkable side.
	var point := Vector2(centers[exit_room]+exit_wall*rooms[exit_room].size/2)-Vector2(exit_wall)*.16
	var size := Vector2(.12,1.18) if exit_wall.x else Vector2(1.18,.12)
	return AABB(Vector3(point.x-size.x/2,.10,point.y-size.y/2),Vector3(size.x,2.0,size.y))

func add_room(slot: Vector2i, slots: Dictionary[Vector2i,int], rng: RandomNumberGenerator) -> int:
	var id := rooms.size()
	var center := slot*SPACING
	var shape := Vector2i(rng.randi_range(4,7),rng.randi_range(4,7))*2
	if version >= 2 and id != START:
		var kind := rng.randi_range(0,3)
		match kind:
			0: shape = Vector2i(6,14)
			1: shape = Vector2i(14,6)
			2: shape = Vector2i(14,14)
	rooms.append(Rect2i(center-shape/2,shape))
	centers.append(center)
	neighbors.append(PackedInt32Array())
	slots[slot] = id
	if id != START:
		if rng.randi_range(0,2) == 0:
			damp_rooms.append(id)
		if rng.randi_range(0,1) == 0 and mini(shape.x,shape.y) >= 8:
			columns.append(Vector2(center)+Vector2(-2.8,2.8))
	return id

func connect_rooms(a: int, b: int) -> void:
	neighbors[a].append(b)
	neighbors[b].append(a)
	var from := centers[a]
	var to := centers[b]
	var first := rooms[a]
	var second := rooms[b]
	if from.x != to.x:
		var left_end := first.end.x if from.x < to.x else second.end.x
		var right_start := second.position.x if from.x < to.x else first.position.x
		corridors[edge(a,b)] = Rect2i(left_end,from.y-PASSAGE_HALF_WIDTH,right_start-left_end,PASSAGE_HALF_WIDTH*2)
	else:
		var north_end := first.end.y if from.y < to.y else second.end.y
		var south_start := second.position.y if from.y < to.y else first.position.y
		corridors[edge(a,b)] = Rect2i(from.x-PASSAGE_HALF_WIDTH,north_end,PASSAGE_HALF_WIDTH*2,south_start-north_end)

func footprints() -> Array[Rect2i]:
	var result := rooms.duplicate()
	result.append_array(corridors.values())
	return result

static func edge(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a,b),maxi(a,b))

func stop(room: int) -> Vector3:
	return Vector3(centers[room].x,1.5,centers[room].y)

func path(a: int, b: int) -> PackedVector3Array:
	return PackedVector3Array([stop(a),stop(b)])

func direction_to(a: int, b: int) -> Vector2i:
	return (centers[b]-centers[a])/SPACING

func doorway(a: int, b: int) -> AABB:
	var direction := direction_to(a,b)
	var room := rooms[a]
	var point := Vector2(centers[a]+direction*room.size/2)
	var size := Vector2(.4,3.6) if direction.x else Vector2(3.6,.4)
	return AABB(Vector3(point.x-size.x/2,.20,point.y-size.y/2),Vector3(size.x,2.60,size.y))

func room_at(point: Vector2) -> int:
	return room_cells.get(Vector2i(point.floor()),-1)

func passage_at(point: Vector2) -> Vector2i:
	return passage_cells.get(Vector2i(point.floor()),Vector2i(-1,-1))

func anchored(room: int, point: Vector2) -> bool:
	var passage := passage_at(point)
	return room_at(point) == room or room == passage.x or room == passage.y

func walkable(point: Vector2) -> bool:
	for offset in [Vector2(-CLEARANCE,-CLEARANCE),Vector2(CLEARANCE,-CLEARANCE),
			Vector2(-CLEARANCE,CLEARANCE),Vector2(CLEARANCE,CLEARANCE)]:
		if not cells.has(Vector2i((point+offset).floor())):
			return false
	var cell := Vector2i(point.floor())
	return not pillar_cells.has(cell) or not pillar_cells[cell].has_point(point)

func segment_clear(a: Vector2, b: Vector2) -> bool:
	var count := maxi(1,ceili(a.distance_to(b)/.08))
	for i in range(1,count+1):
		if not walkable(a.lerp(b,float(i)/count)):
			return false
	return true
