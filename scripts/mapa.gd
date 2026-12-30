extends Control

const MINI := Rect2(256, 14, 92, 77)
const PAPER := Color("101915")
const INK := Color("d6d5ae")
const GOLD := Color("ffca55")
const FADED := Color("91a792")
const WARNING := Color("ff825e")
const ROUTE_X := [-3.65, 0.0, 3.65]

var expanded := false
var visited := [false, false, false]
var sanity := 100
var distortion := -1
var player := Vector2.ZERO
var heading := 0.0
var opened := false

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	get_viewport().size_changed.connect(resize_map)
	resize_map()

func resize_map() -> void:
	var bounds := get_viewport_rect() if expanded else MINI
	position = bounds.position
	size = bounds.size
	queue_redraw()

func toggle() -> void:
	expanded = not expanded
	resize_map()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not event.pressed:
			toggle()

func track(camera: Camera3D) -> void:
	var point := Vector2(camera.position.x, camera.position.z)
	if point != player or heading != camera.rotation.y:
		player = point
		heading = camera.rotation.y
		queue_redraw()

func lose_sanity(amount: int) -> void:
	sanity = maxi(0, sanity - amount)
	if sanity < 50 and distortion == -1:
		distortion = randi_range(0, 1)
	queue_redraw()

func label(point: Vector2, message: String, font_size: int, color := INK) -> void:
	draw_string(ThemeDB.fallback_font, point, message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER if expanded else Color("101915ed"))
	var grid := 12 if expanded else 6
	for x in range(0, int(size.x), grid):
		draw_line(Vector2(x,0), Vector2(x,size.y), Color("253129"))
	for y in range(0, int(size.y), grid):
		draw_line(Vector2(0,y), Vector2(size.x,y), Color("253129"))

	var scale_factor := 25.0 if expanded else 5.0
	var origin := Vector2(180, 225) if expanded else Vector2(46, 27)
	var width := 35.0 if expanded else 10.0
	var junction := origin + Vector2(0, 2.4) * scale_factor
	var hall := Rect2(junction - Vector2(5.2, 1.7)*scale_factor, Vector2(10.4, 4.6)*scale_factor)
	var fill := Color("425347")
	draw_rect(hall, fill)
	draw_rect(hall, INK, false, 1)
	for i in 3:
		var x: float = origin.x + ROUTE_X[i]*scale_factor
		var end := origin.y - 4.8*scale_factor
		if not visited[i]:
			if distortion >= 0 and i in [distortion, distortion + 1]:
				end = origin.y - 3.4 * scale_factor
			else:
				end = hall.position.y - scale_factor
		var lane := Rect2(x - width/2, end, width, hall.position.y - end + 1)
		draw_rect(lane, fill)
		draw_rect(lane, INK, false, 1)
		draw_line(Vector2(x-width/2+1,hall.position.y), Vector2(x+width/2-1,hall.position.y),fill,3)
		if not visited[i]:
			label(Vector2(x-3,end-3), "?", 11, GOLD)
		elif expanded:
			draw_string(ThemeDB.fallback_font, Vector2(x-28,end-6), ["Marcas","Agua","Luz fría"][i], HORIZONTAL_ALIGNMENT_CENTER, 56, 10, INK)

	if distortion >= 0:
		var start := origin + Vector2(ROUTE_X[distortion],-2.8)*scale_factor
		var finish := start + Vector2(3.65,0)*scale_factor
		draw_line(start, finish, INK, width*0.6)
		draw_line(start, finish, fill, width*0.6-2)

	var box := origin + Vector2(1.97,0.8)*scale_factor
	var radius := 5 if expanded else 2
	draw_rect(Rect2(box-Vector2.ONE*radius, Vector2.ONE*radius*2), GOLD, not opened)
	var here := origin + player*scale_factor
	var arrow := PackedVector2Array()
	for vertex in [Vector2(0,-1),Vector2(0.8,0.85),Vector2(0,0.55),Vector2(-0.8,0.85)]:
		arrow.append(here + vertex.rotated(-heading)*(9 if expanded else 4))
	draw_circle(here, 11 if expanded else 5, PAPER)
	draw_colored_polygon(arrow, GOLD)
	var accent := WARNING if distortion >= 0 else GOLD
	if expanded:
		draw_line(Vector2(18,52),Vector2(342,52),FADED)
		label(Vector2(18,36),"NIVEL 0   /   MAPA",18,GOLD)
		label(Vector2(262,36),"Cerrar  [X]",14)
		label(Vector2(50,410),"EXPLORACIÓN",14,FADED)
		label(Vector2(195,410),"%d de 3 pasillos" % visited.count(true),16)
		label(Vector2(50,454),"CORDURA   %d %%" % sanity,15,accent)
		draw_rect(Rect2(50,466,260,6),fill)
		draw_rect(Rect2(50,466,2.6*sanity,6),accent)
		if distortion >= 0:
			label(Vector2(50,496),"Recuerdos inestables",14,WARNING)
		label(Vector2(71,539),"Posición",15)
		draw_colored_polygon(PackedVector2Array([Vector2(56,528),Vector2(50,539),Vector2(62,539)]),GOLD)
		draw_rect(Rect2(185,528,11,11), GOLD, not opened)
		label(Vector2(205,539),"Caja abierta" if opened else "Caja",15)
		label(Vector2(50,size.y-45),"Toca el mapa para volver",15,FADED)
	else:
		draw_rect(Rect2(0,60,92,17),PAPER)
		label(Vector2(6,72),"Mapa  +",10,INK)
		label(Vector2(60,72),"%d%%" % sanity,9,accent)
		draw_rect(Rect2(Vector2.ZERO,size), FADED, false, 1)
