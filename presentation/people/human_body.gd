class_name HumanBody extends Node3D
# Тело человека. Модель и движения лежат в models/human.glb (исходник в Blender).
# Ничего не знает о симуляции: ему говорят «иди», «сядь», «неси», и он это делает.
# Лицом смотрит вдоль +Z.

enum Move { STAND, WALK, RUN, BEND, CARRY, SIT, WAVE, LIE, DRINK, EAT }

# Так называются анимации (Actions) в Blender. Порядок как в Move.
const ANIMATIONS := ["stand", "walk", "run", "bend", "carry", "sit", "wave", "lie", "drink", "eat"]
const STRIDE := {Move.WALK: 1.65, Move.RUN: 2.9, Move.CARRY: 1.45}   # метров за один цикл шага
const HAIRSTYLES := ["hair_short", "hair_long", "hair_bun"]

# Игра перекрашивает материалы модели по именам, поэтому люди разные.
const SKIN := [Color(0.80, 0.56, 0.40), Color(0.72, 0.48, 0.33), Color(0.56, 0.37, 0.26)]
const CLOTH := [Color(0.86, 0.74, 0.54), Color(0.80, 0.42, 0.24), Color(0.88, 0.80, 0.68), Color(0.70, 0.60, 0.34)]
const HAIR := [Color(0.30, 0.19, 0.11), Color(0.44, 0.28, 0.15), Color(0.58, 0.42, 0.24)]

var move := Move.STAND
var player: AnimationPlayer
var bundle: Node3D               # охапка хвороста, видна только когда несёт
@onready var model: Node3D = $Model   # human.glb, стоит в human_view.tscn

# look выбирает кожу, волосы и одежду, tall — рост, 1.0 = взрослый.
func build(look: int, tall := 1.0, bearded := false) -> void:
	model.scale = Vector3.ONE * 1.1 * tall       # чуть крупнее жизни, чтобы было видно издалека
	@warning_ignore("integer_division")
	var paints := {
		skin = SKIN[look % SKIN.size()], cloth = CLOTH[look % CLOTH.size()],
		cloth_dark = (CLOTH[look % CLOTH.size()] as Color).darkened(0.32), hair = HAIR[look / 2 % HAIR.size()]}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var paint: ModelPaint = part.mesh.surface_get_material(i).duplicate()
			paint.grain = 0.0
			paint.gets_snow = false
			# С картинкой цвет не трогаем: выглядит как нарисовано в Blender.
			if paints.has(paint.resource_name) and paint.picture == null:
				paint.color = paints[paint.resource_name]
			part.set_surface_override_material(i, paint)
		if part.name == "beard":
			part.visible = bearded
		else:
			for style in HAIRSTYLES:    # часть причёски живёт, только если выбрана она
				if part.name.begins_with(style):
					part.visible = part.name.begins_with(HAIRSTYLES[look % HAIRSTYLES.size()])
					break
	bundle = model.find_child("bundle", true, false)
	player = model.find_child("AnimationPlayer", true, false)
	if player:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for problem in ModelShelf.human_problems():
		push_error(problem)
	animate(0.0, 0.0)

# Проигрывает движение. walked — сколько метров прошёл за этот кадр:
# шаги идут от пути, а не от времени, поэтому ноги не скользят и на паузе стоят.
func animate(delta: float, walked: float) -> void:
	if bundle:
		bundle.visible = move == Move.CARRY
	var title: String = ANIMATIONS[move]
	if player == null or not player.has_animation(title):
		return
	if player.current_animation != title:
		player.play(title, 0.25)
	var part := delta
	if STRIDE.has(move):
		part = minf(walked / STRIDE[move], 0.2) * player.current_animation_length   # на большой скорости ноги не мельтешат
	player.advance(part)
