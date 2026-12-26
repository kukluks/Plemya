@tool
class_name PlantsView extends Node3D
# Деревья, кусты, камни, камыш, трава. Одинаковые предметы рисуются пачками
# (MultiMesh), карта разбита на участки, чтобы не рисовать то, что за экраном.

const PARTS := 8                 # участков в стороне карты

## Из каких моделей складывается лес. Перетащи сюда .glb, и он начнёт расти на карте.
@export var oaks: Array[PackedScene]
@export var birches: Array[PackedScene]
@export var pines: Array[PackedScene]
@export var bushes: Array[PackedScene]
@export var rocks: Array[PackedScene]
@export var reeds: Array[PackedScene]
@export var grass: Array[PackedScene]
## Сколько пучков травы на всей карте. Меньше = быстрее.
@export var grass_count := 80000

var land: Land
var grass_parts: Array[Node3D] = []

func build(new_land: Land) -> void:
	for old in get_children():
		old.free()
	grass_parts.clear()
	land = new_land
	var models := {oak = oaks, birch = birches, pine = pines, bush = bushes, rock = rocks, reed = reeds}
	var meshes := {}
	for kind: String in models:
		meshes[kind] = merge_all(models[kind])
	var groups := {}             # «участок + модель» -> список предметов
	for thing in land.things:
		if thing.by_hand or meshes[thing.kind].is_empty():
			continue             # поставленное руками уже стоит в сцене
		var variants: Array = meshes[thing.kind]
		var mesh: Mesh = variants[int(thing.look * 97.0) % variants.size()]
		var y := land.height(thing.pos) - (0.15 if thing.kind == "rock" else 0.05)
		var spot := Transform3D(Basis(Vector3.UP, thing.turn).scaled(Vector3.ONE * thing.size), Vector3(thing.pos.x, y, thing.pos.y))
		put(groups, mesh, spot, thing.look)
	for key: Array in groups:
		add_group(key[1], groups[key], 1)
	add_grass()

func merge_all(models: Array[PackedScene]) -> Array[ArrayMesh]:
	var meshes: Array[ArrayMesh] = []
	for model in models:
		if model:
			meshes.append(ModelShelf.merge(model))
	return meshes

func put(groups: Dictionary, mesh: Mesh, spot: Transform3D, look: float) -> void:
	var part := Vector2i(((Vector2(spot.origin.x, spot.origin.z) / Land.SIZE + Vector2(0.5, 0.5)) * PARTS).floor())
	var key := [part, mesh]
	if not groups.has(key):
		groups[key] = []
	groups[key].append([spot, look])

func add_group(mesh: Mesh, items: Array, layer: int) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = items.size()
	var box := AABB(items[0][0].origin, Vector3.ZERO)
	for i in items.size():
		multi.set_instance_transform(i, items[i][0])
		multi.set_instance_color(i, Color.WHITE)
		multi.set_instance_custom_data(i, Color(items[i][1], 0, 0, 0))
		box = box.expand(items[i][0].origin)
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.layers = layer
	node.custom_aabb = AABB(box.position - Vector3(10, 2, 10), box.size + Vector3(20, 34, 20))
	add_child(node)
	return node

func add_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var groups := {}
	var meshes := merge_all(grass)
	if meshes.is_empty():
		return
	for i in grass_count:
		var near := i % 3 == 0       # у стоянки трава гуще, там чаще смотрят
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (75.0 if near else Land.HALF - 1.0)
		if land.from_river(p) < 3.2 or land.from_fire(p) < rng.randf_range(3.5, 7.0):
			continue
		if land.groves.get_noise_2dv(p * 3.0) < rng.randf_range(-0.5, 0.25):
			continue
		var size := rng.randf_range(0.30, 0.68)
		if land.is_taken(p, 0.0):
			continue
		put(groups, meshes[i % meshes.size()], Transform3D(Basis().scaled(Vector3.ONE * size), Vector3(p.x, land.height(p) - 0.03, p.y)), rng.randf())
	for key: Array in groups:
		var node := add_group(key[1], groups[key], 2)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grass_parts.append(node)

# Издалека травинки меньше пикселя и только рябят.
func show_grass(on: bool) -> void:
	for part in grass_parts:
		part.visible = on
