extends Control

signal chosen(code: Key)
signal look_dragged(change: Vector2)
signal safe_layout_changed(bounds: Rect2)

enum Gesture { NONE, SCENE, STICK, DECISION, BUTTON, WHEEL }

const FONT := preload("res://ui/VT323.ttf")
const CHART := preload("res://scripts/mapa.gd")
const IVORY := Color("fff1cd")
const AMBER := Color("ffc042")
const DARK := Color("160f06")
const WHEEL_RADIUS := 108.0
const WHEEL_CANCEL_SIZE := Vector2(44,44)
const MARGIN := 14.0
const GAP := 6.0
const DOCK_BUTTON := Vector2(58,48)
const SWIPE_DISTANCE := 14.0
const SCENE_DRAG_DISTANCE := 8.0
const DOUBLE_WINDOW := .76
const MOUSE_POINTER := -1
const NO_POINTER := -2
const TOOLS := [KEY_F, KEY_M, KEY_TAB]
const DOCK := [KEY_Q, KEY_TAB, KEY_E]
const DIRECT_DOCK := [KEY_Q, KEY_TAB, KEY_I]
const NAMES := {
	KEY_LEFT:"Izquierda", KEY_UP:"Frente", KEY_RIGHT:"Derecha",
	KEY_1:"Escuchar", KEY_2:"Abrir", KEY_DOWN:"Alejarse",
	KEY_E:"Caja", KEY_I:"Acciones", KEY_Q:"Equipo", KEY_TAB:"Mapa", KEY_F:"Linterna", KEY_M:"Sonido", KEY_G:"Foto", KEY_Z:"Avanzar"
}

var chart: CHART
var scene_action := Callable()
var scene_identity := Callable()
var scene_sheet := false
var pending_point: Variant
var in_travel := false
var stopped := false
var gait := 0
var pending_identity: Variant
var at_crossing := false
var options: Array = []
var option_names := {}
var prompt := ""
var radial := false
var left_handed := false
var light_on := true
var stick := preload("res://scripts/palanca.gd").new()
var safe_bounds := Rect2()
var focus := KEY_NONE
var pressed := KEY_NONE
var pointer := NO_POINTER
var gesture := Gesture.NONE
var origin := Vector2.ZERO
var previous_point := Vector2.ZERO
var moved := false
var decision_swipe := false
var pending := KEY_NONE
var pending_mouse := false
var confirmation_timer := Timer.new()
var idle_button := make_button(Color("1e1a11de"),Color("b19a67ad"))
var active_button := make_button(Color("edc36b"),Color("ffe3a8"))
var web_canvas: JavaScriptObject
var web_cancel_callback: JavaScriptObject
var web_canceled: Dictionary[int,bool] = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stick)
	confirmation_timer.one_shot = true
	confirmation_timer.ignore_time_scale = true
	confirmation_timer.timeout.connect(clear_confirmation)
	add_child(confirmation_timer)
	left_handed = Ajustes.left_handed
	Ajustes.hand_changed.connect(update_hand)
	get_window().focus_exited.connect(close_wheel)
	get_window().focus_entered.connect(layout)
	visibility_changed.connect(close_wheel)
	resized.connect(layout)
	if OS.has_feature("web"):
		web_canvas = JavaScriptBridge.get_interface("document").getElementById("canvas")
		if web_canvas:
			web_cancel_callback = JavaScriptBridge.create_callback(record_web_cancellations)
			web_canvas.addEventListener("touchcancel",web_cancel_callback,true)
	layout()

func _exit_tree() -> void:
	if web_canvas:
		web_canvas.removeEventListener("touchcancel",web_cancel_callback,true)

func record_web_cancellations(arguments: Array) -> void:
	# Godot Web converts DOM touchcancel to an ordinary release.
	var touches: JavaScriptObject = arguments[0].changedTouches
	for i in int(touches.length):
		web_canceled[int(touches.item(i).identifier)] = true

func layout() -> void:
	close_wheel()
	safe_bounds = visible_safe_bounds()
	var x := safe_bounds.position.x + MARGIN if left_handed else safe_bounds.end.x - MARGIN - stick.size.x
	stick.position = Vector2(x,dock_bottom() - stick.size.y)
	chart.layout_map(safe_bounds,left_handed)
	safe_layout_changed.emit(safe_bounds)
	queue_redraw()

func visible_safe_bounds() -> Rect2:
	var bounds := Rect2(Vector2.ZERO,size)
	if OS.has_feature("web"):
		var insets := str(JavaScriptBridge.eval("""
			(() => {
				const canvas = document.getElementById('canvas');
				if (!canvas || !canvas.clientWidth || !canvas.clientHeight) return '';
				const css = getComputedStyle(canvas);
				const inset = side => parseFloat(css.getPropertyValue('--safe-' + side)) || 0;
				return [inset('left') / canvas.clientWidth, inset('top') / canvas.clientHeight,
					inset('right') / canvas.clientWidth, inset('bottom') / canvas.clientHeight].join(',');
			})()
		""")).split(",")
		if insets.size() == 4:
			var from := Vector2(insets[0].to_float(),insets[1].to_float()) * size
			var to := size - Vector2(insets[2].to_float(),insets[3].to_float()) * size
			return Rect2(from,to-from)
	elif OS.has_feature("mobile"):
		var window := get_window()
		var frame := Rect2(Vector2(window.position),Vector2(window.size))
		var area := Rect2(DisplayServer.get_display_safe_area()).intersection(frame)
		if area.has_area():
			var scale := size / frame.size
			return Rect2((area.position-frame.position)*scale,area.size*scale)
	return bounds

func update_hand(value: bool) -> void:
	left_handed = value
	layout()

func configure(text: String, choices: Array, returning: bool, names := {}) -> void:
	prompt = text
	options = choices
	option_names = names
	at_crossing = not returning
	close_wheel()
	show()

func close_wheel() -> void:
	radial = false
	scene_sheet = false
	focus = KEY_NONE
	clear_confirmation()
	reset_pointer()
	sync_stick()

func set_travel(active: bool) -> void:
	in_travel = active
	stopped = false
	close_wheel()

func movement_bounds(index: int) -> Rect2:
	var edge := safe_bounds.position.x+MARGIN if left_handed else safe_bounds.end.x-MARGIN-70
	var inward := 1 if left_handed else -1
	if Ajustes.double_press:
		if not in_travel:
			return Rect2(edge+inward*DIRECT_DOCK.size()*(DOCK_BUTTON.x+GAP),dock_bottom()-DOCK_BUTTON.y,70,48)
		return Rect2(edge+inward*index*75,dock_bottom()-98,70,44)
	return Rect2(edge+inward*index*75,dock_bottom()-212,70,44)

func clear_confirmation() -> void:
	pending = KEY_NONE
	pending_point = null
	confirmation_timer.stop()
	queue_redraw()

func sync_stick() -> void:
	stick.visible = not Ajustes.double_press and not radial and not chart.expanded
	queue_redraw()

func reset_pointer() -> void:
	pointer = NO_POINTER
	gesture = Gesture.NONE
	pressed = KEY_NONE
	moved = false
	decision_swipe = false
	stick.reset()

func dock_bottom() -> float:
	return safe_bounds.end.y - MARGIN

func decisions_area() -> Rect2:
	return Rect2(safe_bounds.position.x + MARGIN,dock_bottom() - stick.size.y - 64,
		safe_bounds.size.x - 2 * MARGIN,54)

func button_bounds(i: int) -> Rect2:
	var area := decisions_area()
	var count := decision_codes().size()
	var width := (area.size.x - GAP * (count-1)) / count
	return Rect2(area.position + Vector2(i * (width+GAP),0),Vector2(width,area.size.y))

func decision_codes() -> Array:
	if scene_sheet and at_crossing:
		return options + [KEY_E]
	return options

func dock_codes() -> Array:
	if Ajustes.double_press:
		return DIRECT_DOCK if not in_travel else [KEY_Q, KEY_TAB]
	return DOCK if at_crossing and not in_travel else [KEY_Q, KEY_TAB]

func bottom_bounds(code: Key) -> Rect2:
	if Ajustes.double_press:
		var distance := DIRECT_DOCK.find(code) * (DOCK_BUTTON.x + GAP)
		var x := safe_bounds.position.x + MARGIN + distance if left_handed else safe_bounds.end.x - MARGIN - DOCK_BUTTON.x - distance
		return Rect2(Vector2(x,dock_bottom()-DOCK_BUTTON.y),DOCK_BUTTON)
	var distance := GAP + DOCK.find(code) * (DOCK_BUTTON.x + GAP)
	var x := stick.position.x + stick.size.x + distance if left_handed else stick.position.x - distance - DOCK_BUTTON.x
	return Rect2(Vector2(x,dock_bottom()-(stick.size.y+DOCK_BUTTON.y)/2),DOCK_BUTTON)

func menu_bounds() -> Rect2:
	return Rect2(safe_bounds.position+Vector2(90,MARGIN),Vector2(60,44))

func wheel_center() -> Vector2:
	var edge := safe_bounds.position.x + MARGIN + WHEEL_RADIUS if left_handed else safe_bounds.end.x - MARGIN - WHEEL_RADIUS
	return Vector2(edge,dock_bottom() - WHEEL_RADIUS - 6)

func decision_at(point: Vector2) -> Key:
	var codes := decision_codes()
	for i in codes.size():
		if button_bounds(i).has_point(point):
			return codes[i]
	return KEY_NONE

func button_at(point: Vector2) -> Key:
	if not chart.expanded:
		if menu_bounds().has_point(point):
			return KEY_P
		if movement_bounds(0).has_point(point):
			return KEY_R
		if in_travel:
			if movement_bounds(1).has_point(point):
				return KEY_SPACE
			if movement_bounds(2).has_point(point):
				return KEY_DOWN
		for code in dock_codes():
			if bottom_bounds(code).has_point(point):
				return code
	return chart.action_at(point)

func wheel_choice(point: Vector2) -> Key:
	var delta := point - wheel_center()
	if delta.length() > WHEEL_RADIUS or Rect2(-WHEEL_CANCEL_SIZE/2,WHEEL_CANCEL_SIZE).has_point(delta):
		return KEY_NONE
	var offset := roundi(delta.angle_to(Vector2.UP)/(TAU/TOOLS.size()))
	return TOOLS[posmod(-offset if left_handed else offset,TOOLS.size())]

func _input(event: InputEvent) -> void:
	var web_touch_canceled := false
	if event is InputEventScreenTouch and not event.pressed:
		web_touch_canceled = web_canceled.erase(event.index)
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			start_pointer(event.index,event.position)
		elif pointer == event.index:
			if event.canceled or web_touch_canceled:
				close_wheel()
			else:
				finish_pointer(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if pointer == event.index:
			move_pointer(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			start_pointer(MOUSE_POINTER,event.position)
		elif pointer == MOUSE_POINTER:
			finish_pointer(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and pointer == MOUSE_POINTER:
		move_pointer(event.position)
		get_viewport().set_input_as_handled()

func start_pointer(id: int, point: Vector2) -> void:
	if pointer != NO_POINTER:
		return
	pointer = id
	origin = point
	previous_point = point
	focus = KEY_NONE
	if chart.expanded:
		pressed = button_at(point)
		gesture = Gesture.BUTTON
	elif radial:
		gesture = Gesture.WHEEL
		focus = wheel_choice(point)
	elif stick.visible and stick.get_rect().has_point(point):
		gesture = Gesture.STICK
		clear_confirmation()
		stick.aim(point)
	elif not in_travel and (not Ajustes.double_press or scene_sheet) and decisions_area().has_point(point):
		gesture = Gesture.DECISION
		pressed = decision_at(point)
		focus = pressed
	else:
		pressed = button_at(point)
		gesture = Gesture.BUTTON if pressed != KEY_NONE else Gesture.SCENE
		focus = pressed
	queue_redraw()

func move_pointer(point: Vector2) -> void:
	var displacement := point - origin
	var delta := point - previous_point
	previous_point = point
	var threshold := SCENE_DRAG_DISTANCE if gesture == Gesture.SCENE else SWIPE_DISTANCE
	if not moved and displacement.length() >= threshold:
		moved = true
		delta = displacement
		clear_confirmation()
	match gesture:
		Gesture.SCENE:
			if moved:
				look_dragged.emit(delta * 0.005)
		Gesture.STICK:
			stick.aim(point)
		Gesture.DECISION:
			decision_swipe = decision_swipe or (
				absf(displacement.x) >= SWIPE_DISTANCE and absf(displacement.x) >= absf(displacement.y))
			focus = decision_at(point) if decision_swipe or not moved else KEY_NONE
		Gesture.BUTTON:
			if pressed == KEY_Q and moved and not bottom_bounds(KEY_Q).grow(8).has_point(point):
				radial = true
				gesture = Gesture.WHEEL
				focus = wheel_choice(point)
				sync_stick()
			elif moved:
				focus = KEY_NONE
		Gesture.WHEEL:
			focus = wheel_choice(point)
	queue_redraw()

func finish_pointer(point: Vector2) -> void:
	var threshold := SCENE_DRAG_DISTANCE if gesture == Gesture.SCENE else SWIPE_DISTANCE
	if not moved and point.distance_to(origin) >= threshold:
		move_pointer(point)
	var mouse := pointer == MOUSE_POINTER
	var code := KEY_NONE
	var selection := KEY_NONE
	var open_wheel := false
	var target_point: Variant
	match gesture:
		Gesture.SCENE:
			if not moved and Ajustes.double_press and not scene_sheet and scene_action.is_valid():
				code = scene_action.call(point)
				target_point = point
		Gesture.DECISION:
			var decision := decision_at(point)
			if decision_swipe:
				selection = decision
			elif not moved and pressed == decision:
				code = decision
		Gesture.BUTTON:
			if not moved and button_at(point) == pressed:
				open_wheel = pressed == KEY_Q
				code = KEY_NONE if open_wheel else pressed
		Gesture.WHEEL:
			if origin.distance_to(wheel_center()) <= WHEEL_RADIUS:
				code = wheel_choice(point)
	if radial:
		close_wheel()
	else:
		reset_pointer()
	radial = open_wheel
	focus = selection
	sync_stick()
	if code == KEY_H:
		clear_confirmation()
		Ajustes.set_hand(not left_handed)
	else:
		if code == KEY_I:
			toggle_scene_sheet()
		else:
			if open_wheel or (code == KEY_NONE and not decisions_area().has_point(point)):
				scene_sheet = false
			activate(code,mouse,target_point)

func toggle_scene_sheet() -> void:
	if Ajustes.double_press and not in_travel:
		scene_sheet = not scene_sheet
		clear_confirmation()

func activate(code: Key, mouse: bool, target_point: Variant = null) -> void:
	if Ajustes.double_press and code != KEY_NONE and ((not in_travel and options.has(code)) or code in [KEY_E,KEY_Z]):
		var identity: Variant = scene_identity.call(code) if scene_identity.is_valid() else code
		if pending != code or pending_identity != identity or pending_mouse != mouse or confirmation_timer.is_stopped():
			pending_identity = identity
			pending = code
			pending_point = target_point
			pending_mouse = mouse
			confirmation_timer.start(DOUBLE_WINDOW)
			queue_redraw()
			return
	clear_confirmation()
	if code != KEY_NONE:
		chosen.emit(code)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		close_wheel()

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
		KEY_E, KEY_G:
			draw_rect(Rect2(-12,-7,24,16),ink,false,2)
			draw_line(Vector2(-12,-1),Vector2(12,-1),ink,2)
			for x in [-8,5]:
				draw_rect(Rect2(x,-3,3,6),ink)
		KEY_I:
			for x in [-7,0,7]:
				draw_circle(Vector2(x,0),2,ink)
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

func make_button(paper: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = paper
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style

func draw_wheel() -> void:
	var center := wheel_center()
	draw_circle(center,WHEEL_RADIUS,Color("16130fba"))
	draw_arc(center,WHEEL_RADIUS,0,TAU,96,Color("d5b874ba"),1)
	for i in TOOLS.size():
		var code: Key = TOOLS[i]
		var angle := -PI/2 + (i if left_handed else -i) * TAU/3.0
		var points := PackedVector2Array([center])
		for step in range(-12,13):
			points.append(center + Vector2.RIGHT.rotated(angle+step*PI/36.0)*WHEEL_RADIUS)
		var selected := focus == code
		if selected:
			draw_colored_polygon(points,Color("ffc042df"))
		draw_line(center,points[1],Color("d5b87488"),1)
		var pos := center + Vector2.RIGHT.rotated(angle)*67
		var ink := DARK if selected else IVORY
		icon(code,pos-Vector2(0,10),ink)
		caption(pos+Vector2(0,13),NAMES[code],18,ink)
		if code == KEY_F:
			caption(pos+Vector2(0,26),"Encendida" if light_on else "Apagada",14,ink)
		elif code == KEY_M:
			caption(pos+Vector2(0,26),"Silenciado" if AudioServer.is_bus_mute(0) else "Activo",14,ink)
	draw_circle(center,WHEEL_CANCEL_SIZE.x/2,Color("211b12ed"))
	draw_arc(center,WHEEL_CANCEL_SIZE.x/2,0,TAU,40,Color("d5b874ba"),1)
	for x in [-6,6]:
		draw_line(center+Vector2(x,-6),center+Vector2(-x,6),AMBER,2)

func draw_button(code: Key, rect: Rect2) -> void:
	var selected := focus == code or (focus == KEY_NONE and pending == code)
	var ink := DARK if selected else IVORY
	draw_style_box(active_button if selected else idle_button,rect)
	icon(code,rect.get_center()-Vector2(0,8),DARK if selected else Color("edcc86"))
	caption(rect.get_center()+Vector2(0,13),option_names.get(code,NAMES[code]),18,ink)

func _draw() -> void:
	if chart.expanded:
		return
	if not radial and not Ajustes.double_press:
		for i in 64:
			draw_rect(Rect2(0,safe_bounds.end.y-192+i*3,size.x,3),
				Color(0.05,0.04,0.025,smoothstep(0,56,i)*0.78))
		if safe_bounds.end.y < size.y:
			draw_rect(Rect2(0,safe_bounds.end.y,size.x,size.y-safe_bounds.end.y),Color(0.05,0.04,0.025,0.78))
	var rec := safe_bounds.position + Vector2(MARGIN,MARGIN)
	draw_rect(Rect2(rec,Vector2(66,23)),Color("18130dcc"))
	draw_circle(rec+Vector2(11,11),4,Color("ff7658"))
	caption(rec+Vector2(39,11),"REC",20,IVORY)
	if radial:
		draw_wheel()
		return
	draw_style_box(active_button if focus == KEY_P else idle_button,menu_bounds())
	caption(menu_bounds().get_center(),"Menú",18,DARK if focus == KEY_P else IVORY)
	if pending_point != null:
		var at: Vector2 = pending_point
		var ink := Color("ffe4aa")
		for x in [-1,1]:
			for y in [-1,1]:
				var corner := at + Vector2(x,y)*13
				draw_polyline(PackedVector2Array([corner-Vector2(x*6,0),corner,corner-Vector2(0,y*6)]),ink,1.5,true)
	var motion_labels := [["Caminar","Correr","Sigilo"][gait],"Seguir" if stopped else "Parar","Regresar"]
	for index in (3 if in_travel else 1):
		var box := movement_bounds(index)
		draw_style_box(idle_button,box)
		caption(box.get_center(),motion_labels[index],17,IVORY)
	if scene_sheet or not Ajustes.double_press:
		var area := decisions_area()
		var message := "" if in_travel or (scene_sheet and at_crossing) else prompt
		if pending != KEY_NONE and pending_point == null:
			message = "Repite para confirmar  /  " + str(option_names.get(pending,NAMES.get(pending,"")))
		var baseline := area.position.y - 9
		if FONT.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x > area.size.x:
			baseline -= 19
		if scene_sheet and not message.is_empty():
			draw_style_box(idle_button,Rect2(area.position.x,baseline-20,area.size.x,area.position.y-baseline+15))
		draw_multiline_string(FONT,Vector2(area.position.x+4,baseline),message,HORIZONTAL_ALIGNMENT_LEFT,area.size.x-8,20,2,IVORY)
		if not in_travel:
			var codes := decision_codes()
			for i in codes.size():
				draw_button(codes[i],button_bounds(i))
	for code in dock_codes():
		draw_button(code,bottom_bounds(code))
