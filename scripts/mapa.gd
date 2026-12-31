extends Control

const HUD := preload("res://scripts/hud_tema.gd")
const MINI_SIZES := [Vector2(92,124),Vector2(114,136),Vector2(88,117)]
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
const GENERATED := preload("res://scripts/plano_procedural.gd")
const PLAN := preload("res://scripts/plano.gd")

var procedural: GENERATED
var traversed: Dictionary[Vector2i,bool] = {}
var expanded := false
var visited := {PLAN.Place.CROSSING: true}
var sanity := 100
var distortion := -1
var player := Vector2.ZERO
var heading := 0.0
var opened := false
var safe_bounds := Rect2()
var left_handed := false
var bpm := 66.0
var pulse_phase := 0.0
var noise := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func layout_map(bounds: Rect2, use_left_hand: bool) -> void:
	safe_bounds = bounds
	left_handed = use_left_hand
	resize_map()

func resize_map() -> void:
	var mini_size: Vector2 = MINI_SIZES[Ajustes.picture]
	var mini := Rect2(Vector2(safe_bounds.end.x-MARGIN-mini_size.x,safe_bounds.position.y+MARGIN),mini_size)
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
	if procedural == null and sanity < 50 and distortion == -1:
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

func discover(room: int) -> void:
	if procedural != null or PLAN.ROOMS.has(room):
		visited[room] = true
		queue_redraw()

func draw_plan(frame: Rect2) -> void:
	if procedural != null:
		draw_procedural_plan(frame)
		return
	var visible_rooms: Dictionary = {}
	for room: int in visited:
		visible_rooms[room] = true
	for edge: Vector2i in PLAN.PATHS:
		if visited.has(edge.x) and PLAN.ROOMS.has(edge.y):
			visible_rooms[edge.y] = true
		if visited.has(edge.y) and PLAN.ROOMS.has(edge.x):
			visible_rooms[edge.x] = true
	var world_bounds := Rect2(PLAN.ROOMS[PLAN.Place.CROSSING])
	for room: int in visible_rooms:
		world_bounds = world_bounds.merge(Rect2(PLAN.ROOMS[room]))
	var scale_factor := minf(frame.size.x/world_bounds.size.x,frame.size.y/world_bounds.size.y)
	var origin := frame.get_center()-world_bounds.get_center()*scale_factor
	var known := Color("495442")
	var unknown := Color("222e25")
	var outline := Color("576451")
	for room: int in visible_rooms:
		var footprint := Rect2(PLAN.ROOMS[room])
		var rect := Rect2(origin+footprint.position*scale_factor,footprint.size*scale_factor)
		var reached := visited.has(room)
		draw_rect(rect,known if reached else unknown)
		draw_rect(rect,INK if reached else outline,false,1)
		if expanded:
			var name: String = PLAN.NAMES[room] if reached else "?"
			var font_size := 12 if reached and footprint.size.x > 5 else 9
			var font := ThemeDB.fallback_font
			if font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > rect.size.x-2:
				font_size = 8
			var width := font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
			label(Vector2(rect.get_center().x-width/2,rect.get_center().y+font_size*.32),name,font_size,INK if reached else FADED)
	var connector_known := visited.has(PLAN.Place.PILLARS) and visited.has(PLAN.Place.WET)
	if connector_known:
		var passage := Rect2(PLAN.PASSAGE)
		draw_rect(Rect2(origin+passage.position*scale_factor,passage.size*scale_factor),known)
	var phantom_room := PLAN.Place.LEFT if distortion == 0 else PLAN.Place.RIGHT
	if distortion >= 0 and visible_rooms.has(PLAN.Place.CENTER) and visible_rooms.has(phantom_room):
		var from := PLAN.STOPS[PLAN.Place.CENTER] as Vector3
		var to := PLAN.STOPS[phantom_room] as Vector3
		draw_dashed_line(origin+Vector2(from.x,from.z)*scale_factor,
			origin+Vector2(to.x,to.z)*scale_factor,WARNING,1.5,4.0)
	var crate := origin+Vector2(1.97,.6)*scale_factor
	var crate_size := 5.0 if expanded else 3.0
	draw_rect(Rect2(crate-Vector2.ONE*crate_size/2,Vector2.ONE*crate_size),GOLD,not opened)
	draw_player(origin+player*scale_factor)

func procedural_footprints() -> Dictionary[Rect2i,bool]:
	var footprints: Dictionary[Rect2i,bool] = {}
	for room: int in visited:
		footprints[procedural.rooms[room]] = true
		for neighbor in procedural.neighbors[room]:
			var explored := visited.has(neighbor)
			var edge := GENERATED.edge(room,neighbor)
			if traversed.has(edge):
				footprints[procedural.corridors[edge]] = explored
	return footprints

func draw_procedural_plan(frame: Rect2) -> void:
	var footprints := procedural_footprints()
	var world_bounds := Rect2(procedural.rooms[GENERATED.START])
	for footprint in footprints:
		world_bounds = world_bounds.merge(Rect2(footprint))
	var scale_factor := minf(frame.size.x/world_bounds.size.x,frame.size.y/world_bounds.size.y)
	var origin := frame.get_center()-world_bounds.get_center()*scale_factor
	for footprint in footprints:
		var known := footprints[footprint]
		var rect := Rect2(origin+Vector2(footprint.position)*scale_factor,Vector2(footprint.size)*scale_factor)
		draw_rect(rect,Color("495442") if known else Color("222e25"))
		draw_rect(rect,INK if known else Color("576451"),false,1)
	draw_player(origin+player*scale_factor)

func draw_player(at: Vector2) -> void:
	var radius := 24.0 if expanded else 15.0
	var cone := PackedVector2Array([at])
	for i in range(9):
		cone.append(at+view_direction(heading+lerpf(-.49,.49,i/8.0))*radius)
	draw_colored_polygon(cone,Color(.96,.79,.45,.22))
	var arrow := PackedVector2Array()
	for vertex in [Vector2(0,-1),Vector2(.70,.76),Vector2(0,.46),Vector2(-.70,.76)]:
		arrow.append(at+vertex.rotated(-heading)*(8.5 if expanded else 6.3))
	draw_circle(at,7.5 if expanded else 6.0,PAPER)
	draw_colored_polygon(arrow,GOLD)

static func view_direction(yaw: float) -> Vector2:
	return Vector2.UP.rotated(-yaw)

func set_pulse(value: float, phase: float) -> void:
	bpm = value
	pulse_phase = phase
	queue_redraw()

func draw_pulse(at: Vector2, width: int, accent: Color) -> void:
	var trace := PackedVector2Array()
	for x in width:
		var phase := fposmod(x/float(width)+(0.0 if Ajustes.reduced_motion else pulse_phase),1.0)
		var peak := exp(-pow((phase-.56)*17.0,2.0))*7.0
		var dip := exp(-pow((phase-.65)*20.0,2.0))*3.4
		trace.append(at+Vector2(x,-peak+dip))
	draw_polyline(trace,accent if bpm < 95 else WARNING,1.2,true)

func grid_rect(bounds: Rect2, gap: int) -> void:
	for x in range(0,int(bounds.size.x),gap):
		draw_line(bounds.position+Vector2(x,0),Vector2(bounds.position.x+x,bounds.end.y),Color("344038"))
	for y in range(0,int(bounds.size.y),gap):
		draw_line(bounds.position+Vector2(0,y),Vector2(bounds.end.x,bounds.position.y+y),Color("344038"))

func draw_mini() -> void:
	var style := Ajustes.picture
	var accent: Color = HUD.ACCENT[style]
	var ink: Color = HUD.INK[style]
	var modern := style == HUD.MODERN
	var field := Rect2(0,0,size.x,76 if modern else 72)
	if modern:
		var frame := HUD.chamfer(Rect2(Vector2.ZERO,size),7)
		draw_colored_polygon(frame.slice(0,8),HUD.PAPER[style])
		draw_polyline(frame,accent,1.5,true)
		var degrees := posmod(roundi(rad_to_deg(-heading)),360)
		var cardinal: String = ["N","E","S","O"][posmod(roundi(degrees/90.0),4)]
		label(Vector2(size.x*.5-18,13),"%s %03d°" % [cardinal,degrees],10,ink)
	else:
		draw_rect(field,Color("131c14de"))
		draw_rect(field,HUD.EDGE[style],false,1.2)
	var grid := Rect2(4,16 if modern else 4,size.x-8,field.size.y-(17 if modern else 8))
	grid_rect(grid,7)
	draw_plan(grid.grow(-4))
	var pulse_area := Rect2(0,field.end.y+3,size.x,21)
	var noise_area := Rect2(0,pulse_area.end.y+3,size.x,size.y-pulse_area.end.y-3)
	if not modern:
		draw_rect(pulse_area,HUD.PAPER[style])
		draw_rect(noise_area,HUD.PAPER[style])
		if style == HUD.CLEAN:
			draw_line(Vector2(1,size.y-1),Vector2(size.x-1,size.y-1),HUD.EDGE[style])
	var trace_y := pulse_area.position.y+13
	draw_pulse(Vector2(5,trace_y),29,accent)
	var sanity_text := ("CORDURA " if modern else "")+"%d%%" % sanity
	label(Vector2(38 if modern else size.x-34,trace_y+3),sanity_text,10,WARNING if distortion >= 0 else ink)
	if modern:
		draw_line(Vector2(7,noise_area.position.y),Vector2(size.x-7,noise_area.position.y),HUD.EDGE[style])
	var meter_y := noise_area.get_center().y+5
	label(Vector2(5,meter_y), "RUIDO",10,ink)
	var lit := ceili(clampf(noise,0,1)*8.0)
	for i in 8:
		var bar_height := 4.0+i*.9
		draw_rect(Rect2(size.x-44+i*5,meter_y-bar_height,3.5,bar_height),accent if i<lit else Color("77736a89"))

func _draw() -> void:
	if not expanded:
		draw_mini()
		return
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	grid_rect(Rect2(Vector2.ZERO,size),12)
	var accent := WARNING if distortion >= 0 else GOLD
	var header := safe_bounds.position+Vector2(MARGIN,31)
	label(header,"NIVEL 0  /  MAPA",19,GOLD)
	draw_line(header+Vector2(0,11),Vector2(safe_bounds.end.x-MARGIN,header.y+11),FADED)
	var map_top := header.y+23
	var map_bottom := minf(close_bounds().position.y-106,map_top+safe_bounds.size.x*1.21)
	draw_plan(Rect2(Vector2(header.x,map_top),Vector2(safe_bounds.size.x-2*MARGIN,maxf(50,map_bottom-map_top))))
	var stats := Vector2(header.x,map_bottom+19)
	var total_rooms := procedural.rooms.size() if procedural != null else PLAN.ROOMS.size()
	label(stats,"%d de %d zonas exploradas" % [visited.size(),total_rooms],14,INK)
	label(stats+Vector2(0,21),"CORDURA   %d %%" % sanity,14,accent)
	var width := safe_bounds.size.x-2*MARGIN
	draw_rect(Rect2(stats+Vector2(0,29),Vector2(width,4)),Color("475340"))
	draw_rect(Rect2(stats+Vector2(0,29),Vector2(width*sanity/100.0,4)),accent)
	var note := "Recuerdos inestables" if distortion >= 0 else ("Caja abierta" if opened else "Caja cerrada")
	if procedural != null:
		note = "Semilla %d" % procedural.seed_value
	label(stats+Vector2(0,52),note,12,FADED if distortion < 0 else WARNING)
	footer_button(hand_bounds(),"Usar la derecha" if left_handed else "Usar la izquierda",false)
	footer_button(close_bounds(),"Cerrar mapa",true)
