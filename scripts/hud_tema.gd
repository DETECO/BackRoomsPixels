extends RefCounted

const VHS := 0
const MODERN := 1
const CLEAN := 2
const PAPER := [Color("19150edd"), Color("111110ef"), Color("211a0ab8")]
const EDGE := [Color("bca276"), Color("a9a499"), Color("c3a467")]
const INK := [Color("fff0cc"), Color("f7f1e5"), Color("fff1cc")]
const ACCENT := [Color("ffc447"), Color("ff9619"), Color("f0cb73")]

static func chamfer(rect: Rect2, cut: float) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([
		Vector2(a.x+cut,a.y), Vector2(b.x-cut,a.y), Vector2(b.x,a.y+cut),
		Vector2(b.x,b.y-cut), Vector2(b.x-cut,b.y), Vector2(a.x+cut,b.y),
		Vector2(a.x,b.y-cut), Vector2(a.x,a.y+cut), Vector2(a.x+cut,a.y),
	])
