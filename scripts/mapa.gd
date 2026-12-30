extends Control

const MINI_SIZE := Vector2(72,63)
const MARGIN := 14.0
const FOOTER_HEIGHT := 48.0
const CLOSE_WIDTH := 112.0
const HAND_WIDTH := 134.0
const GAP := 6.0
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
var safe_bounds := Rect2()
var left_handed := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func layout_map(bounds: Rect2, use_left_hand: bool) -> void:
	safe_bounds = bounds
	left_handed = use_left_hand
	resize_map()

func resize_map() -> void:
	var mini := Rect2(Vector2(safe_bounds.end.x-MARGIN-MINI_SIZE.x,safe_bounds.position.y+MARGIN),MINI_SIZE)
	var bounds := get_viewport_rect() if expanded else mini
	position = bounds.position
	size = bounds.size
	queue_redraw()

func toggle() -> void:
	expanded = not expanded
	resize_map()

func close_bounds() -> Rect2:
	var x := safe_bounds.position.x+MARGIN if left_handed else safe_bounds.end.x-MARGIN-CLOSE_WIDTH
	return Rect2(x,safe_bounds.end.y-MARGIN-FOOTER_HEIGHT,CLOSE_WIDTH,FOOTER_HEIGHT)

func hand_bounds() -> Rect2:
	var close_button := close_bounds()
	var x := close_button.end.x+GAP if left_handed else close_button.position.x-GAP-HAND_WIDTH
	return Rect2(x,close_button.position.y,HAND_WIDTH,FOOTER_HEIGHT)

func action_at(point: Vector2) -> Key:
	if expanded:
		if close_bounds().has_point(point):
			return KEY_TAB
		if hand_bounds().has_point(point):
			return KEY_H
	elif get_rect().has_point(point):
		return KEY_TAB
	return KEY_NONE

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

func footer_button(bounds: Rect2, title: String, emphasized: bool) -> void:
	draw_rect(bounds,Color("29362a") if emphasized else Color("1c271f"))
	draw_rect(bounds,GOLD if emphasized else FADED,false,1)
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	label(Vector2(bounds.get_center().x-text_width/2,bounds.get_center().y+5),title,15)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER if expanded else Color("101915ed"))
	var grid := 12 if expanded else 6
	for x in range(0, int(size.x), grid):
		draw_line(Vector2(x,0), Vector2(x,size.y), Color("253129"))
	for y in range(0, int(size.y), grid):
		draw_line(Vector2(0,y), Vector2(size.x,y), Color("253129"))

	var scale_factor := clampf(minf((safe_bounds.size.y-236)/11.4,(safe_bounds.size.x-40)/10.4),10,25) if expanded else 4.3
	var chart_top := safe_bounds.position.y + 62 + clampf((safe_bounds.size.y-640)*0.20,0,68)
	var origin := Vector2(safe_bounds.get_center().x,chart_top+5.25*scale_factor) if expanded else Vector2(MINI_SIZE.x/2,23)
	var width := scale_factor*1.4 if expanded else 8.0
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
			label(Vector2(x-3,end-3), "?", 11 if expanded else 9, GOLD)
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
		var header := safe_bounds.position+Vector2(MARGIN,36)
		draw_line(header+Vector2(0,16),Vector2(safe_bounds.end.x-MARGIN,header.y+16),FADED)
		label(header,"NIVEL 0   /   MAPA",18,GOLD)
		var stats_width := minf(260.0,safe_bounds.size.x-2*MARGIN)
		var stats := Vector2(safe_bounds.get_center().x-stats_width/2,hall.end.y+29)
		label(stats,"EXPLORACIÓN",14,FADED)
		label(stats+Vector2(stats_width/2+6,0),"%d de 3 pasillos" % visited.count(true),16)
		label(stats+Vector2(0,37),"CORDURA   %d %%" % sanity,15,accent)
		draw_rect(Rect2(stats+Vector2(0,48),Vector2(stats_width,6)),fill)
		draw_rect(Rect2(stats+Vector2(0,48),Vector2(stats_width*sanity/100.0,6)),accent)
		if distortion >= 0:
			label(stats+Vector2(0,77),"Recuerdos inestables",14,WARNING)
		var legend := stats+Vector2(0,104)
		label(legend+Vector2(21,0),"Posición",15)
		draw_colored_polygon(PackedVector2Array([legend+Vector2(6,-11),legend,legend+Vector2(12,0)]),GOLD)
		var case_legend := legend+Vector2(stats_width/2+6,-11)
		draw_rect(Rect2(case_legend,Vector2(11,11)),GOLD,not opened)
		label(case_legend+Vector2(20,11),"Caja abierta" if opened else "Caja",15)
		footer_button(hand_bounds(),"Usar la derecha" if left_handed else "Usar la izquierda",false)
		footer_button(close_bounds(),"Cerrar mapa",true)
	else:
		draw_rect(Rect2(0,size.y-14,size.x,14),PAPER)
		label(Vector2(5,size.y-4),"Mapa +",9,INK)
		label(Vector2(size.x-28,size.y-4),"%d%%" % sanity,9,accent)
		draw_rect(Rect2(Vector2.ZERO,size), FADED, false, 1)
