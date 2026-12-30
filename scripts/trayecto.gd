extends RefCounted

var points := PackedVector3Array()
var offsets := PackedFloat32Array()
var length := 0.0

func setup(route: PackedVector3Array) -> void:
	points = route
	offsets = PackedFloat32Array([0.0])
	length = 0.0
	for i in range(1,points.size()):
		length += points[i-1].distance_to(points[i])
		offsets.append(length)

func at(distance: float) -> Vector3:
	var cursor := clampf(distance,0,length)
	for i in range(1,points.size()):
		if cursor <= offsets[i] or i == points.size()-1:
			return points[i-1].move_toward(points[i],cursor-offsets[i-1])
	return points[0]

func yaw(distance: float, direction: int) -> float:
	var a := at(distance-.35*direction)
	var b := at(distance+1.35*direction)
	var tangent := b-a
	return atan2(-tangent.x,-tangent.z)
