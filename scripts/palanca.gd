extends Control

const HUD := preload("res://scripts/hud_tema.gd")
const CENTER := Vector2(46,46)
const RANGE := 29.0
const DEAD_ZONE := 6.0

var offset := Vector2.ZERO
var dragging := false

func _ready() -> void:
	size = CENTER * 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ajustes.picture_changed.connect(func(_style: int) -> void: queue_redraw())

func axis() -> Vector2:
	var distance := offset.length()
	if distance <= DEAD_ZONE:
		return Vector2.ZERO
	return offset.normalized() * (distance-DEAD_ZONE)/(RANGE-DEAD_ZONE)

func reset() -> void:
	offset = Vector2.ZERO
	dragging = false
	queue_redraw()

func aim(point: Vector2) -> void:
	dragging = true
	offset = (point-position-CENTER).limit_length(RANGE)
	queue_redraw()

func _draw() -> void:
	var style := Ajustes.picture
	var accent: Color = HUD.ACCENT[style]
	var knob := CENTER+offset
	match style:
		HUD.CLEAN:
			for i in 4:
				var angle := i*PI/2+.16
				draw_arc(CENTER,39,angle,angle+PI/2-.32,22,accent,1.5,true)
			draw_circle(knob,12,Color("c9bb99"),true,-1,true)
			draw_circle(knob,12,HUD.INK[style],false,1.4,true)
		HUD.MODERN, HUD.VHS:
			var industrial := style == HUD.MODERN
			draw_circle(CENTER,43,Color("12120ee0") if industrial else Color("24190865"),true,-1,true)
			draw_circle(CENTER,43,HUD.EDGE[style] if industrial else Color("cb963d"),false,1.2,true)
			for i in 4:
				var direction := Vector2.RIGHT.rotated(i*PI/2)
				draw_line(CENTER+direction*(34 if industrial else 35),CENTER+direction*41,accent,3 if industrial else 1.4,true)
			draw_circle(knob,17 if industrial else 15,Color("39372c") if industrial else Color("987443ae"),true,-1,true)
			draw_circle(knob,17 if industrial else 15,HUD.EDGE[style],false,1,true)
