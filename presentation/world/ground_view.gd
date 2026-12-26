@tool
class_name GroundView extends Node3D
# Земля и река. Высоты берутся из Land, здесь только сетка и краски.

const GRID := 500                # клеток в стороне, по 4 м: вся карта 2000 м — целиком мельче не надо
const BOTTOM := -14.0            # докуда видно срез земли по краям

var land: Land

func build(new_land: Land) -> void:
	for old in get_children():
		old.free()
	land = new_land
	add_part(ground_mesh())
	add_part(water_mesh())

func add_part(mesh: Mesh) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.layers = 2              # слой 2 не попадает в отражение
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(part)

# Невидимый пол для редактора: на него встаёт модель, которую перетащили в сцену.
func add_floor() -> void:
	(get_child(0) as MeshInstance3D).create_trimesh_collision()

func ground_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var step := Land.SIZE / GRID
	var heights := PackedFloat32Array()
	for z in range(-1, GRID + 2):
		for x in range(-1, GRID + 2):
			heights.append(land.height(Vector2(x, z) * step - Vector2(Land.HALF, Land.HALF)))
	var wide := GRID + 3
	for z in GRID + 1:
		for x in GRID + 1:
			var i := (z + 1) * wide + x + 1
			var p := Vector2(x, z) * step - Vector2(Land.HALF, Land.HALF)
			var normal := Vector3(heights[i - 1] - heights[i + 1], step * 2.0, heights[i - wide] - heights[i + wide]).normalized()
			var shore := land.from_river(p)
			var sand := smoothstep(4.6, 3.0, shore)
			var dirt := smoothstep(6.5, 2.0, land.from_fire(p))
			kit.add_vertex(Vector3(p.x, heights[i], p.y), normal, Color(sand, dirt, 0))
	for z in GRID:
		for x in GRID:
			var a := z * (GRID + 1) + x
			kit.indices.append_array([a, a + 1, a + GRID + 2, a, a + GRID + 2, a + GRID + 1])
	# Срез земли по краям карты.
	for side in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, side * PI / 2.0)
		var along := Vector3.RIGHT.rotated(Vector3.UP, side * PI / 2.0)
		for i in GRID:
			var a := (along * (i * step - Land.HALF) + out * Land.HALF)
			var b := a + along * step
			a.y = land.height(Vector2(a.x, a.z))
			b.y = land.height(Vector2(b.x, b.z))
			var first := kit.verts.size()
			for v: Vector3 in [a, b, Vector3(b.x, BOTTOM, b.z), Vector3(a.x, BOTTOM, a.z)]:
				kit.add_vertex(v, out, Color(0, 0, 1))
			kit.add_quad(first, 0, 1, 2, 3)
	return kit.commit(ArrayMesh.new(), Look.material("ground"))

func water_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var across := 16
	var rows := GRID
	for row in rows + 1:
		var z := row * Land.SIZE / rows - Land.HALF
		var half := land.river_half_width(z) + 9.0
		for i in across + 1:
			var side := lerpf(-1.0, 1.0, float(i) / across)
			var p := Vector2(land.river_x(z) + side * half, z)
			var deep := clampf((Land.WATER_LEVEL - land.height(p)) / 1.3, 0.0, 1.0)
			kit.add_vertex(Vector3(p.x, Land.WATER_LEVEL, z), Vector3.UP, Color(deep, 0, 0), Vector2(z, side * half))
	for row in rows:
		for i in across:
			var a := row * (across + 1) + i
			kit.indices.append_array([a, a + 1, a + across + 2, a, a + across + 2, a + across + 1])
	# Срез воды на краях карты.
	for end: int in [0, rows]:
		var out := Vector3.FORWARD if end == 0 else Vector3.BACK
		for i in across:
			var a := kit.verts[end * (across + 1) + i]
			var b := kit.verts[end * (across + 1) + i + 1]
			if land.height(Vector2(a.x, a.z)) > Land.WATER_LEVEL and land.height(Vector2(b.x, b.z)) > Land.WATER_LEVEL:
				continue
			var first := kit.verts.size()
			for v: Vector3 in [a, b, Vector3(b.x, -1.9, b.z), Vector3(a.x, -1.9, a.z)]:
				kit.add_vertex(v + out * 0.05, Vector3.UP, Color(1, 0, 0), Vector2(v.z, v.x))
			if end == 0:
				kit.add_quad(first, 1, 0, 3, 2)
			else:
				kit.add_quad(first, 0, 1, 2, 3)
	return kit.commit(ArrayMesh.new(), Look.material("water"))
