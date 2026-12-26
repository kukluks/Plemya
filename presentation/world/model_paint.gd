@tool
class_name ModelPaint extends ShaderMaterial
# Материал модели. Создаётся из материала Blender сам, при импорте.

@export var color := Color(0.6, 0.6, 0.6): set = set_color
@export var picture: Texture2D: set = set_picture
@export var glow := Color.BLACK: set = set_glow          # светится само
@export var grain := 0.0: set = set_grain                # пятнышки на одноцветном
@export var gets_snow := true: set = set_gets_snow
@export var evergreen := false: set = set_evergreen      # хвоя: не желтеет и не опадает
@export var reed := false: set = set_reed

func set_color(value: Color) -> void:
	color = value
	set_shader_parameter("paint", value)
	set_shader_parameter("dark", Color(value.r * 0.62, value.g * 0.74, value.b * 0.80))
	set_shader_parameter("bright", Color(value.r * 1.36, value.g * 1.24, value.b * 1.20))

func set_picture(value: Texture2D) -> void:
	picture = value
	set_shader_parameter("picture", value)

func set_glow(value: Color) -> void:
	glow = value
	set_shader_parameter("glow", value)

func set_grain(value: float) -> void:
	grain = value
	set_shader_parameter("grain", value)

func set_gets_snow(value: bool) -> void:
	gets_snow = value
	set_shader_parameter("gets_snow", 1.0 if value else 0.0)

func set_evergreen(value: bool) -> void:
	evergreen = value
	set_shader_parameter("falls", 0.0 if value else 1.0)

func set_reed(value: bool) -> void:
	reed = value
	set_shader_parameter("is_reed", 1.0 if value else 0.0)
