@tool
class_name ModelDresser extends RefCounted
# Импортная часть: готовит модели из Blender для игры один раз, когда .glb
# попадает в проект (см. import_model.gd): заменяет материалы на наши,
# со ступенчатым светом, и сажает листья на крону.
# Игровая часть (склеить модель в сетку и т.п.) — в model_shelf.gd.
#
# Правила для объектов в Blender:
#   crown…       крона. Самих шаров в игре не видно, на них растут листья;
#   grass_card…  трава, reed_card… камыш: карточка, повёрнутая к зрителю;
#   всё остальное — обычная форма с цветом или картинкой из материала.

const LEAVES_PER_METER := 1.75   # гуще или реже крона. После правки нажми Reimport на модели
const BIGGEST_LEAF := 1.45       # метров, самый большой пучок листьев
const GRAIN := 0.15              # пятнышки на одноцветных материалах
const BIGGEST_PICTURE := 1024    # картинки крупнее ужимаем, в пикселях разницы не видно

static func dress(scene: Node) -> void:
	var crowns: Array[MeshInstance3D] = []
	var made := {}                       # старый материал -> наш, чтобы не плодить копии
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if part.name.begins_with("crown"):
			crowns.append(part)
			continue
		var shader := "solid"
		if part.name.begins_with("grass_card") or part.name.begins_with("reed_card"):
			shader = "grass"
		for i in part.mesh.get_surface_count():
			var old := part.mesh.surface_get_material(i)
			if not made.has(old):
				made[old] = repaint(old, shader)
				made[old].reed = part.name.begins_with("reed_card")
			part.mesh.surface_set_material(i, made[old])
	if not crowns.is_empty():
		add_leaves(scene, crowns)
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		for title in player.get_animation_list():
			player.get_animation(title).loop_mode = Animation.LOOP_LINEAR

static func repaint(old: Material, shader: String) -> ModelPaint:
	var base := old as BaseMaterial3D
	if shader == "solid" and base and base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		shader = "solid_cut"
	var made := ModelPaint.new()
	made.shader = load(Look.SHADERS % shader)
	made.grain = GRAIN
	if base == null:
		return made                      # материал забыли: будет серым
	made.resource_name = base.resource_name
	made.color = base.albedo_color
	if base.albedo_texture:
		made.picture = shrink(base.albedo_texture)
		made.grain = 0.0
	if base.emission_enabled:
		made.glow = base.emission * base.emission_energy_multiplier
	return made

static func shrink(picture: Texture2D) -> ImageTexture:
	var image := picture.get_image()
	if image.is_compressed():
		image.decompress()
	var side := maxi(image.get_width(), image.get_height())
	if side > BIGGEST_PICTURE:
		var part := float(BIGGEST_PICTURE) / side
		image.resize(maxi(1, int(image.get_width() * part)), maxi(1, int(image.get_height() * part)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# Заменяет шары кроны одной сеткой из листьев. Материал с именем needles…
# означает хвою: она не желтеет и не опадает.
static func add_leaves(scene: Node, crowns: Array[MeshInstance3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = String(scene.name).hash()
	var radius := 0.0
	for part in crowns:
		var size := (ModelShelf.place_in(scene, part) * part.mesh.get_aabb()).size
		radius += (size.x + size.y + size.z) / 6.0 / crowns.size()
	# Чем крупнее крона, тем крупнее пучок листьев, но не больше предела:
	# крупные комки сразу делают дерево игрушечным.
	var leaf := minf(0.35 + radius * 0.85, BIGGEST_LEAF)
	var kits := {}                       # материал -> листья этого цвета
	for part in crowns:
		var old := part.mesh.surface_get_material(0)
		if not kits.has(old):
			kits[old] = MeshKit.new()
		var others: Array[AABB] = []
		for other in crowns:
			if other != part:
				others.append(ModelShelf.place_in(scene, other) * other.mesh.get_aabb())
		grow_leaves(kits[old], part.mesh, ModelShelf.place_in(scene, part), leaf, others, rng)
	var mesh := ArrayMesh.new()
	for old: Material in kits:
		var made := repaint(old, "leaves")
		made.evergreen = made.resource_name.begins_with("needles")
		(kits[old] as MeshKit).commit(mesh, made)
	var leaves := MeshInstance3D.new()
	leaves.name = "leaves"
	leaves.mesh = mesh
	leaves.extra_cull_margin = leaf
	scene.add_child(leaves)
	leaves.owner = scene
	for part in crowns:
		part.get_parent().remove_child(part)
		part.free()

# Рассыпает пучки листьев по поверхности формы, чуть вглубь, чтобы крона была объёмной.
static func grow_leaves(kit: MeshKit, mesh: Mesh, place: Transform3D, leaf: float, others: Array[AABB], rng: RandomNumberGenerator) -> void:
	var faces := mesh.get_faces()
	var areas := PackedFloat32Array()
	var total := 0.0
	for i in range(0, faces.size(), 3):
		for j in 3:
			faces[i + j] = place * faces[i + j]
		total += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() / 2.0
		areas.append(total)
	var middle := place * mesh.get_aabb().get_center()
	var count := roundi(total * LEAVES_PER_METER / (leaf * leaf))
	for n in count:
		# Равномерно по площади: каждому пучку свой участок поверхности.
		var i := mini(areas.bsearch((n + rng.randf()) / count * total), areas.size() - 1) * 3
		var a := sqrt(rng.randf())
		var b := rng.randf()
		var spot := faces[i] * (1.0 - a) + faces[i + 1] * a * (1.0 - b) + faces[i + 2] * a * b
		var out := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		spot = middle + (spot - middle) * rng.randf_range(0.76, 1.0)
		if others.any(func(box: AABB) -> bool: return ((spot - box.get_center()) / (box.size / 2.0)).length() < 0.72):
			continue                         # глубоко внутри соседнего куска кроны, никто не увидит
		kit.card(spot, (out + Vector3.UP * 0.35).normalized(), leaf * rng.randf_range(0.8, 1.2), rng.randf())

# Сколько метров предмет занимает у земли: крону над головой не считаем.
static func footprint(scene: Node) -> float:
	var far := 0.0
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if part.name == "leaves":
			continue
		var place := ModelShelf.place_in(scene, part)
		for v in part.mesh.get_faces():
			v = place * v
			if v.y > -0.1 and v.y < 1.2:
				far = maxf(far, Vector2(v.x, v.z).length())
	return snappedf(far, 0.05)
