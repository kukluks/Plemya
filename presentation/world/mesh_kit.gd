@tool
class_name MeshKit extends RefCounted
# Собирает сетку из вершин: землю, воду, карточки листьев и травы.
# Деревья, камни и люди теперь лежат в models/ и делаются в Blender.

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var indices := PackedInt32Array()

func add_vertex(v: Vector3, n: Vector3, c := Color.WHITE, uv := Vector2.ZERO, uv2 := Vector2.ZERO) -> void:
	verts.append(v)
	normals.append(n)
	colors.append(c)
	uvs.append(uv)
	uv2s.append(uv2)

func add_quad(first: int, a: int, b: int, c: int, d: int) -> void:
	for i: int in [a, b, c, a, c, d]:
		indices.append(first + i)

# Карточка с листьями: четыре вершины в одной точке, углы раздвигает шейдер.
func card(center: Vector3, normal: Vector3, size: float, chance: float) -> void:
	var first := verts.size()
	for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		add_vertex(center, normal, Color.WHITE, uv, Vector2(chance, size))
	add_quad(first, 0, 1, 2, 3)

func commit(mesh: ArrayMesh, material: Material) -> ArrayMesh:
	# Каждый треугольник поворачиваем лицом наружу, иначе его не видно.
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		if (verts[c] - verts[a]).cross(verts[b] - verts[a]).dot(normals[a] + normals[b] + normals[c]) < 0.0:
			indices[i + 1] = c
			indices[i + 2] = b
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_TEX_UV2] = uv2s
	data[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh
