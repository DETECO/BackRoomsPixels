extends RefCounted

enum Place { CROSSING, CASE, LEFT, CENTER, RIGHT, PILLARS, WET, GALLERY, FAR, REPEATED, INVERTED, ARCHIVE, ECHO }

const ROOMS := {
	Place.CROSSING: Rect2i(-8,0,16,8),
	Place.LEFT: Rect2i(-8,-13,4,13),
	Place.CENTER: Rect2i(-2,-16,4,16),
	Place.RIGHT: Rect2i(4,-11,4,11),
	Place.PILLARS: Rect2i(-15,-22,11,9),
	Place.WET: Rect2i(-2,-24,10,8),
	Place.GALLERY: Rect2i(8,-14,10,8),
	Place.FAR: Rect2i(-2,-32,10,8),
	Place.REPEATED: Rect2i(-2,-43,4,11),
	Place.INVERTED: Rect2i(-11,-46,9,8),
	Place.ARCHIVE: Rect2i(2,-47,11,9),
	Place.ECHO: Rect2i(-8,-54,20,7),
}
const PASSAGE := Rect2i(-4,-21,2,3)
const DAMP_CARPET := Rect2(-2,-24,10,9)
const PHOTO := Vector3(6.27,1.04,-41.05)
const NAMES := {
	Place.CROSSING: "Cruce", Place.LEFT: "Marcas", Place.CENTER: "Frente",
	Place.RIGHT: "Zumbido", Place.PILLARS: "Pilares", Place.WET: "Sala húmeda",
	Place.GALLERY: "Galería", Place.FAR: "Fondo",
	Place.REPEATED: "Repetición", Place.INVERTED: "Invertida", Place.ARCHIVE: "Archivo", Place.ECHO: "Otro cruce",
}
const STOPS := {
	Place.CROSSING: Vector3(0,1.5,4.5), Place.CASE: Vector3(1.36,1.25,2.35),
	Place.LEFT: Vector3(-6,1.5,-6), Place.CENTER: Vector3(0,1.5,-7),
	Place.RIGHT: Vector3(6,1.5,-6), Place.PILLARS: Vector3(-9,1.5,-16.7),
	Place.WET: Vector3(0,1.5,-19.5), Place.GALLERY: Vector3(13,1.5,-8.1),
	Place.FAR: Vector3(0,1.5,-27.8), Place.REPEATED: Vector3(0,1.5,-39),
	Place.INVERTED: Vector3(-6.0,1.5,-40), Place.ARCHIVE: Vector3(6,1.5,-39.3),
	Place.ECHO: Vector3(6,1.5,-50.4),
}
# Intermediate corners, in order from the first stop to the second.
const PATHS := {
	Vector2i(Place.CROSSING,Place.CASE): [],
	Vector2i(Place.CROSSING,Place.LEFT): [Vector2(0,1.9),Vector2(-6,1.9)],
	Vector2i(Place.CROSSING,Place.CENTER): [],
	Vector2i(Place.CROSSING,Place.RIGHT): [Vector2(0,2),Vector2(6,2)],
	Vector2i(Place.LEFT,Place.PILLARS): [Vector2(-6,-16.7)],
	Vector2i(Place.CENTER,Place.WET): [],
	Vector2i(Place.RIGHT,Place.GALLERY): [Vector2(6,-8.1)],
	Vector2i(Place.PILLARS,Place.WET): [Vector2(-6,-16.7),Vector2(-6,-19.5)],
	Vector2i(Place.WET,Place.FAR): [],
	Vector2i(Place.FAR,Place.REPEATED): [],
	Vector2i(Place.REPEATED,Place.INVERTED): [Vector2(0,-40)],
	Vector2i(Place.REPEATED,Place.ARCHIVE): [Vector2(0,-39.3)],
	Vector2i(Place.ARCHIVE,Place.ECHO): [Vector2(4.4,-40),Vector2(4.4,-48.7),Vector2(6,-49.8)],
}

static func path_between(from: int, to: int) -> PackedVector3Array:
	var edge := Vector2i(from,to)
	var forward := PATHS.has(edge)
	var corners: Array = PATHS.get(edge if forward else Vector2i(to,from),[])
	var points := PackedVector3Array([STOPS[from]])
	for i in corners.size():
		var p: Vector2 = corners[i if forward else corners.size()-1-i]
		points.append(Vector3(p.x,1.5,p.y))
	points.append(STOPS[to])
	return points
