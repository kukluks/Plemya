@tool
class_name Look extends RefCounted
# Общие материалы и две картинки, которые нужны сразу всем шейдерам:
# шум для пятнышек и пучок листьев (из models/leaf.glb).

const SHADERS := "res://presentation/shaders/%s.gdshader"

static var noise: ImageTexture
static var materials := {}

# Раздаёт шейдерам общие картинки. Достаточно одного раза за запуск.
static func prepare() -> void:
	if noise != null:
		return
	var source := FastNoiseLite.new()
	source.seed = 3
	source.frequency = 0.03
	source.fractal_octaves = 4
	noise = ImageTexture.create_from_image(source.get_seamless_image(256, 256))
	for name: String in ["ground", "water", "solid", "solid_cut", "leaves", "grass", "flame"]:
		var shader := material(name).shader
		shader.set_default_texture_parameter("noise", noise)
		shader.set_default_texture_parameter("noise_soft", noise)
	material("leaves").shader.set_default_texture_parameter("picture", ModelShelf.picture_of("res://models/leaf.glb"))

# Один материал на весь мир для каждого шейдера.
static func material(shader: String) -> ShaderMaterial:
	if not materials.has(shader):
		var made := ShaderMaterial.new()
		made.shader = load(SHADERS % shader)
		materials[shader] = made
	return materials[shader]
