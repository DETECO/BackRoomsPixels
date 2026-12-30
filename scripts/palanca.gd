extends Control

const CENTER := Vector2(36,36)
const RANGE := 28.0
const DEAD_ZONE := 5.0
var offset := Vector2.ZERO
var dragging := false

func _ready() -> void:
	size = CENTER * 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func look_input() -> Vector2:
	var distance := offset.length()
	if distance <= DEAD_ZONE:
		return Vector2.ZERO
	var strength := (distance - DEAD_ZONE) / (RANGE - DEAD_ZONE)
	return offset.normalized() * strength

func reset() -> void:
	offset = Vector2.ZERO
	dragging = false
	queue_redraw()

func aim(point: Vector2) -> void:
	dragging = true
	offset = (point - position - CENTER).limit_length(RANGE)
	queue_redraw()

func _draw() -> void:
	draw_circle(CENTER,35,Color("201b13da"))
	draw_arc(CENTER,35,0,TAU,64,Color("dac792"),1)
	var axis := look_input()
	for i in 4:
		var direction := Vector2.RIGHT.rotated(i*PI/2)
		var tip := CENTER + direction * 31
		var base := CENTER + direction * 24
		var side := direction.orthogonal()*5
		var color := Color("ffb738") if axis.dot(direction) > 0.2 else Color("fff0c7")
		draw_colored_polygon(PackedVector2Array([tip,base+side,base-side]),color)
	var knob := CENTER+offset
	draw_circle(knob,11,Color("e3c377"))
	draw_circle(knob,9,Color("382917"))
	draw_set_transform(knob)
	draw_arc(Vector2(0,5),9,PI*1.2,PI*1.8,12,Color("fff0c7"),1)
	draw_arc(Vector2(0,-5),9,PI*0.2,PI*0.8,12,Color("fff0c7"),1)
	draw_set_transform(Vector2.ZERO)
	draw_circle(knob,3,Color("fff0c7"))
