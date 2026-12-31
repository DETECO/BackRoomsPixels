extends Node3D

const GENERATED := preload("res://scripts/plano_procedural.gd")
const PLAN := preload("res://scripts/plano.gd")
const SURFACE := preload("res://shaders/sala.gdshader")
const HEIGHT := 3.0
const WALL_DEPTH := .12
const LIGHTS := [
	Vector3(-5,2.96,3.5), Vector3(4,2.96,4.1), Vector3(0,2.96,5.9),
	Vector3(-6,2.96,-3), Vector3(-6,2.96,-10), Vector3(0,2.96,-10),
	Vector3(6,2.96,-1.9), Vector3(6,2.96,-8.6),
	Vector3(-11,2.96,-16.8), Vector3(-6,2.96,-17.5), Vector3(-12,2.96,-20),
	Vector3(0,2.96,-16.7), Vector3(4.9,2.96,-18), Vector3(1.5,2.96,-23),
	Vector3(11,2.96,-8), Vector3(15,2.96,-10.6), Vector3(16.2,2.96,-6.9),
	Vector3(0,2.96,-26), Vector3(5,2.96,-29.3),
	Vector3(0,2.96,-34), Vector3(0,2.96,-38.5), Vector3(0,2.96,-42),
	Vector3(-6.5,2.96,-42), Vector3(-9,2.96,-44), Vector3(6.4,2.96,-41),
	Vector3(10,2.96,-44), Vector3(-3,2.96,-49), Vector3(6,2.96,-48.7),
]
const COLUMNS := [
	Vector2(-3.1,.6), Vector2(3.1,.6), Vector2(-11.5,-15.2), Vector2(-12.6,-18.8),
	Vector2(-8.4,-21), Vector2(4.7,-20.8), Vector2(10.1,-11.6),
	Vector2(14.3,-11.3), Vector2(15.6,-7), Vector2(4,-27.6),
]

var procedural: GENERATED
var cells := {}
var wallpaper: ShaderMaterial
var carpet: ShaderMaterial
var ceiling: ShaderMaterial
var panel_mesh: BoxMesh
var photograph: Node3D

func _ready() -> void:
	wallpaper = surface(0)
	carpet = surface(1)
	ceiling = surface(2)
	var panels := StandardMaterial3D.new()
	panels.albedo_color = Color(.74,.71,.53)
	panels.emission_enabled = true
	panels.emission = Color(1,.93,.73)
	panels.emission_energy_multiplier = 1.35
	panel_mesh = BoxMesh.new()
	panel_mesh.material = panels
	panel_mesh.size = Vector3(1.48,.06,.74)

	if procedural != null:
		cells = procedural.cells
		var dry_carpet := surface(1)
		dry_carpet.set_shader_parameter("damp_mode",1)
		var wet_carpet := surface(1)
		wet_carpet.set_shader_parameter("damp_mode",2)
		for room in procedural.rooms.size():
			build_room(procedural.rooms[room],wet_carpet if procedural.damp_rooms.has(room) else dry_carpet)
		for rect in procedural.corridors.values():
			build_room(rect,dry_carpet)
		for point in procedural.columns:
			add_column(point)
		for rect in procedural.footprints():
			var center := Vector2(rect.get_center())
			var room := procedural.room_at(center)
			var energy := .85 if room >= 0 and procedural.tags[room]["luz"] == "tenue" else 1.5
			fixture(Vector3(center.x,2.96,center.y),energy)
			if rect.size.length() >= 14:
				var offset := Vector2(2.5,0) if rect.size.x > rect.size.y else Vector2(0,2.5)
				fixture(Vector3(center.x+offset.x,2.96,center.y+offset.y),energy)
		var gate := procedural.exit_target()
		block(gate.get_center(),gate.size,finish(Color("ddd6bd")))
		return
	var footprints := PLAN.ROOMS.values()
	footprints.append(PLAN.PASSAGE)
	for rect: Rect2i in footprints:
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				cells[Vector2i(x,z)] = true
	for rect: Rect2i in footprints:
		build_room(rect)
	for p in COLUMNS:
		add_column(p)
	for p in LIGHTS:
		fixture(p)
	build_anomalies()

func add_column(point: Vector2) -> void:
	block(Vector3(point.x,HEIGHT/2,point.y),Vector3(.78,HEIGHT,.82),wallpaper)

func surface(kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("surface_kind",kind)
	return material

func build_room(rect: Rect2i, floor_material: Material = null) -> void:
	var middle := Vector2(rect.get_center()) + Vector2(rect.size.x % 2,rect.size.y % 2) * .5
	var dimensions := Vector3(rect.size.x,.10,rect.size.y)
	block(Vector3(middle.x,-.05,middle.y),dimensions,carpet if floor_material == null else floor_material)
	block(Vector3(middle.x,HEIGHT+.05,middle.y),dimensions,ceiling)
	wall_edge(rect.position.x,rect.end.x,rect.position.y,-1,true)
	wall_edge(rect.position.x,rect.end.x,rect.end.y,1,true)
	wall_edge(rect.position.y,rect.end.y,rect.position.x,-1,false)
	wall_edge(rect.position.y,rect.end.y,rect.end.x,1,false)

func wall_edge(first: int, last: int, edge: int, outward: int, along_x: bool) -> void:
	var start := first
	for unit in range(first,last+1):
		var across := edge-1 if outward < 0 else edge
		var adjacent := Vector2i(unit,across) if along_x else Vector2i(across,unit)
		if unit < last and not cells.has(adjacent):
			continue
		if unit > start:
			var length := float(unit-start)
			var middle := (unit+start)*.5
			var side := edge + outward * WALL_DEPTH*.5
			var at := Vector3(middle,HEIGHT/2,side) if along_x else Vector3(side,HEIGHT/2,middle)
			var dimensions := Vector3(length+WALL_DEPTH,HEIGHT,WALL_DEPTH) if along_x else Vector3(WALL_DEPTH,HEIGHT,length+WALL_DEPTH)
			block(at,dimensions,wallpaper)
		start = unit+1

func block(at: Vector3, dimensions: Vector3, material: Material, parent: Node3D = null) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = material
	box.size = dimensions
	node.mesh = box
	node.position = at
	(self if parent == null else parent).add_child(node)

func fixture(at: Vector3, energy := 1.5) -> void:
	var panel := MeshInstance3D.new()
	panel.mesh = panel_mesh
	panel.position = at
	add_child(panel)
	var light := OmniLight3D.new()
	light.position = at - Vector3(0,.32,0)
	light.light_color = Color(.91,.95,.80) if at.x > 8 else Color(1,.90,.63)
	light.light_energy = energy
	light.omni_range = 6.8
	add_child(light)

func build_anomalies() -> void:
	var dark_wood := finish(Color("363020"))
	var door := finish(Color("493c24"))
	var brass := finish(Color("997843"))
	for depth in [-32.8,-35.1,-37.4]:
		for side in [-1,1]:
			# The same closed door repeats along both sides.
			if cells.has(Vector2i(-3 if side < 0 else 2,floori(depth))):
				continue
			block(Vector3(side*1.97,1.08,depth),Vector3(.09,2.16,.98),dark_wood)
			block(Vector3(side*1.91,1.03,depth),Vector3(.05,2.03,.82),door)
			block(Vector3(side*1.85,1.04,depth+.27),Vector3(.09,.07,.11),brass)
	var chair := Vector3(-8.7,2.21,-40.3)
	block(chair,Vector3(.64,.10,.60),dark_wood)
	for x in [-.25,.25]:
		for z in [-.23,.23]:
			block(chair+Vector3(x,.40,z),Vector3(.073,.74,.073),dark_wood)
	block(chair+Vector3(0,-.34,-.25),Vector3(.60,.65,.072),dark_wood)

	var plinth := finish(Color("54503a"))
	block(PLAN.PHOTO-Vector3(0,.61,.045),Vector3(.52,.86,.46),plinth)
	photograph = Node3D.new()
	add_child(photograph)
	block(PLAN.PHOTO,Vector3(.44,.31,.06),brass,photograph)
	block(PLAN.PHOTO+Vector3(0,0,.035),Vector3(.375,.244,.021),finish(Color("ded0a9")),photograph)
	block(PLAN.PHOTO+Vector3(0,-.006,.052),Vector3(.15,.174,.014),finish(Color("514936")),photograph)
	block(PLAN.PHOTO+Vector3(.017,.016,.062),Vector3(.072,.143,.013),finish(Color("211d15")),photograph)

	var chalk := finish(Color("dad5ba"))
	var shadow := finish(Color("1d1c16"))
	for door_x in [2.9,6.0,9.1]:
		block(Vector3(door_x,1.5,-53.90),Vector3(1.5,2.0,.08),chalk)
		block(Vector3(door_x,1.5,-53.83),Vector3(1.24,1.76,.09),shadow)

func finish(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .88
	return material
