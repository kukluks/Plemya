class_name LeafPeek extends RefCounted
# Просвет в листве над человеком, на которого смотрит камера:
# иначе человек теряется под деревьями. Только показывает, мир не меняет.

const RADIUS := 4.0                # метров, просвет в листве над человеком
const MAX_TALL := 80.0             # ближе этого камера — листва расступается

var spot := Vector3.ZERO           # человек, над которым листва стала сквозной
var radius := 0.0

func update(control: CameraControl, people_views: Node3D, delta: float) -> void:
	var near := control.tall * 0.45
	var found := false
	for view: HumanView in people_views.get_children():
		var far := Vector2(view.position.x, view.position.z).distance_to(control.focus)
		if far < near:
			near = far
			spot = view.position + Vector3.UP
			found = true
	radius = move_toward(radius, RADIUS if found and control.tall < MAX_TALL else 0.0, delta * 8.0)
	RenderingServer.global_shader_parameter_set("peek", Vector4(spot.x, spot.y, spot.z, radius))
