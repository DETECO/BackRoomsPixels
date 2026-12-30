extends Control

signal chosen(code: Key)
const FONT := preload("res://ui/VT323.ttf")
const IVORY := Color("fff1cd")
const AMBER := Color("ffc042")
const DARK := Color("160f06")
const TOOLS := [KEY_F, KEY_M, KEY_TAB]
const NAMES := {
	KEY_LEFT:"Izquierda", KEY_UP:"Frente", KEY_RIGHT:"Derecha",
	KEY_1:"Escuchar", KEY_2:"Abrir", KEY_DOWN:"Alejarse",
	KEY_E:"Caja", KEY_Q:"Equipo", KEY_TAB:"Mapa", KEY_F:"Linterna", KEY_M:"Sonido"
}
var options: Array = []
var prompt := ""
var radial := false
var pressed := KEY_NONE
var focus := KEY_NONE
var light_on := true
var stick := preload("res://scripts/palanca.gd").new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stick)
	stick.chosen.connect(func(code): chosen.emit(code))
	resized.connect(layout)
	layout()

func layout() -> void:
	stick.position = Vector2(12,size.y-104)
	queue_redraw()

func configure(text: String, choices: Array, returning: bool) -> void:
	prompt = text
	options = choices
	stick.returning = returning
	close_wheel()
	show()

func close_wheel() -> void:
	radial = false
	pressed = KEY_NONE
	focus = KEY_NONE
	stick.reset()
	stick.show()
	queue_redraw()

func wheel_center() -> Vector2:
	return Vector2(180,size.y-170)

func button_bounds(i: int) -> Rect2:
	var width := (340.0 / options.size()) - 7
	return Rect2(13 + i*(width+7),size.y-181,width,65)

func bottom_bounds(code: Key) -> Rect2:
	if code == KEY_E:
		return Rect2(110,size.y-87,140,53)
	return Rect2(263,size.y-92,82,64)

func hit(point: Vector2) -> Key:
	if radial:
		var delta := point - wheel_center()
		if delta.length() < 26 or delta.length() > 145:
			return KEY_NONE
		return TOOLS[roundi(delta.angle_to(Vector2.UP)/(TAU/3.0)) % 3]
	for i in options.size():
		if button_bounds(i).has_point(point):
			return options[i]
	if not stick.returning and bottom_bounds(KEY_E).has_point(point):
		return KEY_E
	if bottom_bounds(KEY_Q).has_point(point):
		return KEY_Q
	return KEY_NONE

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		focus = KEY_NONE
		queue_redraw()

func _has_point(point: Vector2) -> bool:
	return radial or point.y >= size.y-188

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if pressed == KEY_Q and not radial and not bottom_bounds(KEY_Q).grow(12).has_point(event.position):
			radial = true
			stick.hide()
		focus = hit(event.position)
		queue_redraw()
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var code := hit(event.position)
	accept_event()
	if event.pressed:
		pressed = code
		focus = code
	elif radial:
		close_wheel()
		if code != KEY_NONE:
			chosen.emit(code)
	elif pressed == code and code != KEY_NONE:
		pressed = KEY_NONE
		focus = KEY_NONE
		if code == KEY_Q:
			radial = true
			stick.hide()
		else:
			chosen.emit(code)
	queue_redraw()

func caption(center: Vector2, text: String, height: int, color: Color) -> void:
	var width := FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	draw_string(FONT,(center+Vector2(-width/2,height*0.29)).round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)

func icon(code: Key, at: Vector2, ink: Color) -> void:
	draw_set_transform(at.round())
	match code:
		KEY_LEFT, KEY_UP, KEY_RIGHT:
			var angle := 0.0
			if code == KEY_LEFT:
				angle = -PI/2
			elif code == KEY_RIGHT:
				angle = PI/2
			draw_set_transform(at.round(),angle)
			draw_line(Vector2(0,9),Vector2(0,-8),ink,3)
			draw_polyline(PackedVector2Array([Vector2(-8,0), Vector2(0,-8), Vector2(8,0)]),ink,3)
		KEY_1:
			draw_arc(Vector2(0,-1),8,PI,TAU+0.7,14,ink,2)
			draw_polyline(PackedVector2Array([Vector2(6,4), Vector2(3,6), Vector2(1,10), Vector2(-4,10), Vector2(-6,7)]),ink,2)
			draw_arc(Vector2(0,-1),4,PI,TAU+1.4,10,ink,2)
		KEY_2:
			draw_rect(Rect2(-8,-1,15,11),ink)
			draw_arc(Vector2(3,-2),6,PI,TAU,12,ink,2)
			draw_line(Vector2(-3,-2),Vector2(-3,0),ink,2)
			draw_rect(Rect2(-2,2,3,5),DARK if ink == IVORY else AMBER)
		KEY_DOWN:
			draw_polyline(PackedVector2Array([Vector2(-4,-9), Vector2(-10,-3), Vector2(-4,3)]),ink,3)
			draw_polyline(PackedVector2Array([Vector2(-10,-3), Vector2(5,-3), Vector2(9,1), Vector2(9,5), Vector2(5,9), Vector2(-2,9)]),ink,3)
		KEY_E:
			draw_rect(Rect2(-12,-7,24,16),ink,false,2)
			draw_line(Vector2(-12,-1),Vector2(12,-1),ink,2)
			for x in [-8,5]:
				draw_rect(Rect2(x,-3,3,6),ink)
		KEY_Q:
			draw_arc(Vector2.ZERO,12,0,TAU,32,ink,2)
			for i in 3:
				draw_line(Vector2.ZERO,Vector2.DOWN.rotated(i*TAU/3)*12,ink,2)
			draw_circle(Vector2.ZERO,3,ink)
		KEY_TAB:
			draw_polyline(PackedVector2Array([Vector2(-12,-8), Vector2(-4,-11), Vector2(4,-7), Vector2(12,-10), Vector2(12,8), Vector2(4,11), Vector2(-4,7), Vector2(-12,10), Vector2(-12,-8)]),ink,2)
			for x in [-4,4]:
				draw_line(Vector2(x,-9),Vector2(x,9),ink,2)
		KEY_F:
			draw_set_transform(at.round(),PI/4)
			draw_polyline(PackedVector2Array([Vector2(-8,-8), Vector2(8,-8), Vector2(8,-3), Vector2(4,1), Vector2(4,13), Vector2(-4,13), Vector2(-4,1), Vector2(-8,-3), Vector2(-8,-8)]),ink,2)
			if light_on:
				for i in [-1,0,1]:
					draw_line(Vector2(i*5,-11),Vector2(i*8,-16),ink,2)
		KEY_M:
			draw_colored_polygon(PackedVector2Array([Vector2(-12,-4), Vector2(-7,-4), Vector2(0,-10), Vector2(0,10), Vector2(-7,4), Vector2(-12,4)]),ink)
			if AudioServer.is_bus_mute(0):
				draw_line(Vector2(4,-4),Vector2(12,4),ink,2)
				draw_line(Vector2(4,4),Vector2(12,-4),ink,2)
			else:
				for r in [6,11]:
					draw_arc(Vector2.ZERO,r,-0.85,0.85,10,ink,2)
	draw_set_transform(Vector2.ZERO)

func frame(rect: Rect2, selected: bool) -> void:
	var w := rect.size.x
	var h := rect.size.y
	var points := PackedVector2Array([Vector2(5,0), Vector2(w-5,0), Vector2(w,5), Vector2(w,h-5), Vector2(w-5,h), Vector2(5,h), Vector2(0,h-5), Vector2(0,5), Vector2(5,0)])
	draw_set_transform(rect.position.round())
	draw_colored_polygon(points,AMBER if selected else Color("100e09ed"))
	draw_polyline(points,Color("ffda78") if selected else IVORY,2)
	draw_set_transform(Vector2.ZERO)

func draw_wheel() -> void:
	var center := wheel_center()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0504009a"))
	draw_circle(center,144,Color("100e09f7"))
	draw_arc(center,144,0,TAU,120,IVORY,1)
	for i in 60:
		var tick := Vector2.UP.rotated(i*TAU/60)
		draw_line(center+tick*137,center+tick*(143 if i%5==0 else 140),IVORY)
	for i in 3:
		var code: Key = TOOLS[i]
		var angle := -PI/2 - i*TAU/3
		var points := PackedVector2Array([center])
		for step in range(-20,21):
			points.append(center + Vector2.RIGHT.rotated(angle+step*PI/60)*132)
		var selected := focus == code
		if selected:
			draw_colored_polygon(points,AMBER)
		draw_line(center,points[1],IVORY,2)
		var pos := center + Vector2.RIGHT.rotated(angle)*81
		var ink := DARK if selected else IVORY
		icon(code,pos-Vector2(0,11),ink)
		var title: String = NAMES[code]
		if code == KEY_F:
			title = "Apagar" if light_on else "Encender"
		if code == KEY_M:
			title = "Activar" if AudioServer.is_bus_mute(0) else "Silenciar"
		caption(pos+Vector2(0,15),title,20,ink)
	draw_arc(center,132,0,TAU,120,IVORY,2)
	draw_circle(center,26,DARK)
	draw_arc(center,26,0,TAU,40,IVORY,2)
	for x in [-7,7]:
		draw_line(center+Vector2(x,-7),center+Vector2(-x,7),IVORY,2)

func _draw() -> void:
	for i in 90:
		draw_rect(Rect2(0,size.y-270+i*3,size.x,3),Color(0.035,0.024,0.01,smoothstep(0,55,i)*0.97))
	draw_rect(Rect2(12,14,75,27),Color("0d0907ce"))
	draw_circle(Vector2(26,27),5,Color("ff4936"))
	caption(Vector2(58,27),"REC",22,IVORY)
	if radial:
		draw_wheel()
		return
	var baseline := size.y - 203
	if FONT.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x > 332:
		baseline -= 23
	draw_multiline_string(FONT,Vector2(14,baseline),prompt,HORIZONTAL_ALIGNMENT_LEFT,332,22,2,IVORY)
	for i in options.size():
		var rect := button_bounds(i)
		var code: Key = options[i]
		var selected := focus == code or (focus == KEY_NONE and i == 0)
		var ink := DARK if selected else IVORY
		frame(rect,selected)
		icon(code,rect.get_center()-Vector2(0,11),ink)
		caption(rect.get_center()+Vector2(0,14),NAMES[code],21,ink)
	if not stick.returning:
		var box := bottom_bounds(KEY_E)
		frame(box,focus == KEY_E)
		var ink := DARK if focus == KEY_E else IVORY
		icon(KEY_E,box.get_center()-Vector2(35,0),ink)
		caption(box.get_center()+Vector2(17,0),"Caja",23,ink)
	var dial := bottom_bounds(KEY_Q).get_center()
	icon(KEY_Q,dial-Vector2(0,10),AMBER)
	caption(dial+Vector2(0,16),"Equipo",19,IVORY)
