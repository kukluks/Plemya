extends RefCounted

var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO     # где был тик назад, нужно только для плавного движения на экране
var facing := 0.0                # куда смотрит: 0 = на юг (+Y), дальше как atan2(x, y)
var stand_pos := Vector2.ZERO    # где встать, чтобы пользоваться целью
var path: Array[Vector2] = []
var path_step := 0
var hurried := false             # бежать ли к цели

func clear_route() -> void:
	path.clear()
	path_step = 0
	hurried = false

func is_moving() -> bool:
	return path_step >= 0 and path_step < path.size()

func at_destination(tolerance: float) -> bool:
	return pos.distance_squared_to(stand_pos) <= tolerance * tolerance

func face_point(point: Vector2) -> void:
	var delta := point - pos
	if delta.length_squared() > 0.0001:
		facing = atan2(delta.x, delta.y)
