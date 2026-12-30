extends Node3D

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
]
const COLUMNS := [
	Vector2(-3.1,.6), Vector2(3.1,.6), Vector2(-11.5,-15.2), Vector2(-12.6,-18.8),
	Vector2(-8.4,-21), Vector2(4.7,-20.8), Vector2(10.1,-11.6),
	Vector2(14.3,-11.3), Vector2(15.6,-7), Vector2(4,-27.6),
]

var cells := {}
var wallpaper: ShaderMaterial
var carpet: ShaderMaterial
var ceiling: ShaderMaterial
var panel_mesh: BoxMesh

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

	var footprints := PLAN.ROOMS.values()
	footprints.append(PLAN.PASSAGE)
	for rect: Rect2i in footprints:
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				cells[Vector2i(x,z)] = true
	for rect: Rect2i in footprints:
		build_room(rect)
	for p in COLUMNS:
		block(Vector3(p.x,HEIGHT/2,p.y),Vector3(.78,HEIGHT,.82),wallpaper)
	for p in LIGHTS:
		fixture(p)

func surface(kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("surface_kind",kind)
	return material

func build_room(rect: Rect2i) -> void:
	var middle := Vector2(rect.get_center()) + Vector2(rect.size.x % 2,rect.size.y % 2) * .5
	var dimensions := Vector3(rect.size.x,.10,rect.size.y)
	block(Vector3(middle.x,-.05,middle.y),dimensions,carpet)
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

func block(at: Vector3, dimensions: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = material
	box.size = dimensions
	node.mesh = box
	node.position = at
	add_child(node)

func fixture(at: Vector3) -> void:
	var panel := MeshInstance3D.new()
	panel.mesh = panel_mesh
	panel.position = at
	add_child(panel)
	var light := OmniLight3D.new()
	light.position = at - Vector3(0,.32,0)
	light.light_color = Color(.91,.95,.80) if at.x > 8 else Color(1,.90,.63)
	light.light_energy = 1.5
	light.omni_range = 6.8
	add_child(light)
