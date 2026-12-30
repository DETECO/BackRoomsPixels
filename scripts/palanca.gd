extends Control

signal chosen(direction: Key)
const CENTER := Vector2(44,44)
const DIRECTIONS := [KEY_RIGHT,KEY_DOWN,KEY_LEFT,KEY_UP]
var offset := Vector2.ZERO
var dragging := false
var returning := false

func _ready() -> void:
	position = Vector2(6,176)
	size = CENTER * 2

func direction() -> Key:
	if offset.length() < 12:
		return KEY_NONE
	var code: Key = DIRECTIONS[roundi(offset.angle() / (PI/2)) % 4]
	if returning != (code == KEY_DOWN):
		return KEY_NONE
	return code

func reset() -> void:
	offset = Vector2.ZERO
	dragging = false
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			dragging = true
			offset = (event.position - CENTER).limit_length(27)
		elif dragging:
			var code := direction()
			reset()
			if code != KEY_NONE:
				chosen.emit(code)
	elif event is InputEventMouseMotion and dragging:
		offset = (event.position - CENTER).limit_length(27)
		accept_event()
	queue_redraw()

func _draw() -> void:
	draw_circle(CENTER,42,Color("11120cba"))
	draw_arc(CENTER,42,0,TAU,64,Color("dac792"),1)
	for i in 4:
		var code: Key = DIRECTIONS[i]
		if returning != (code == KEY_DOWN):
			continue
		var axis := Vector2.RIGHT.rotated(i*PI/2)
		var tip := CENTER + axis * 37
		var base := CENTER + axis * 29
		var side := axis.orthogonal()*6
		var color := Color("ffb738") if direction() == code else Color("fff0c7")
		draw_colored_polygon(PackedVector2Array([tip,base+side,base-side]),color)
	draw_circle(CENTER+offset,14,Color("e3c377"))
	draw_circle(CENTER+offset,11,Color("54442e"))
