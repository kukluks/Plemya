@tool
class_name ModelShelf extends RefCounted
# Игровая часть работы с моделями: склеить модель в одну сетку для быстрых
# пачек, достать картинку, найти место части в сцене, проверить модель человека.
# Подготовка моделей при импорте — в model_dresser.gd.

# Склеивает модель в одну сетку, чтобы лес из тысяч деревьев рисовался быстро.
static func merge(model: PackedScene) -> ArrayMesh:
	var scene := model.instantiate()
	var tools := {}                      # материал -> сборщик сетки
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var paint := part.get_active_material(i)
			if not tools.has(paint):
				tools[paint] = SurfaceTool.new()
			(tools[paint] as SurfaceTool).append_from(part.mesh, i, place_in(scene, part))
	scene.free()
	var ready := ArrayMesh.new()
	for paint: Material in tools:
		(tools[paint] as SurfaceTool).commit(ready)
		ready.surface_set_material(ready.get_surface_count() - 1, paint)
	return ready

# Картинка из первого материала модели.
static func picture_of(file: String) -> Texture2D:
	var scene := (load(file) as PackedScene).instantiate()
	var part: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var picture: Texture2D = (part.mesh.surface_get_material(0) as ModelPaint).picture
	scene.free()
	return picture

static func place_in(scene: Node, part: Node3D) -> Transform3D:
	var place := part.transform
	var up := part.get_parent()
	while up != null and up != scene and up is Node3D:
		place = (up as Node3D).transform * place
		up = up.get_parent()
	return place

# Чего не хватает в модели человека. Пустой список = всё на месте.
static func human_problems() -> Array[String]:
	var problems: Array[String] = []
	var scene := (load("res://models/human.glb") as PackedScene).instantiate()
	var player: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)
	for title: String in HumanBody.ANIMATIONS:
		if player == null or not player.has_animation(title):
			problems.append("В human.glb нет движения «%s». Проверь имя Action в Blender" % title)
	for part: String in HumanBody.HAIRSTYLES + ["beard", "bundle"]:
		if scene.find_child(part, true, false) == null:
			problems.append("В human.glb нет объекта «%s». Проверь имя в Blender" % part)
	scene.free()
	return problems
