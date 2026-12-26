class_name AnimalView extends Node3D
# Показывает одно животное. Только читает данные из Animal, ничего не меняет.
# Модель лежит в models/<вид>.glb, а движения (idle/walk/run/eat/drink/sleep/dead)
# накейфричены в Blender — позы тут кодом не крутятся. Код только выбирает клип
# под состояние зверя и двигает его от пройденных метров, как у человека,
# чтобы ноги не скользили. Исходники поз: blender_build/build_animals.py,
# готовые сцены — models/blender/<вид>.blend.

const MODELS := {
	deer = "res://models/deer.glb",
	rabbit = "res://models/rabbit.glb",
	boar = "res://models/boar.glb",
	wolf = "res://models/wolf.glb",
}
const STRIDE := {deer = 2.3, rabbit = 0.85, boar = 1.7, wolf = 2.1}   # метров за цикл шага
const RUN_FACTOR := 1.9   # бег: цикл длиннее, чем шаг
const BIG := {deer = 1.12, boar = 1.12, wolf = 1.12, rabbit = 1.3}   # чуть крупнее жизни, видно издалека

var animal: Animal
var model: Node3D
var player: AnimationPlayer
var clip := ""
var last_spot := Vector2.INF

func _ready() -> void:
	var scene: PackedScene = load(MODELS.get(animal.species, MODELS.deer))
	model = scene.instantiate()
	add_child(model)
	player = model.find_child("AnimationPlayer", true, false)
	if player:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

# Какое движение показать под состояние зверя: поза живёт в Blender.
func clip_for_state() -> String:
	if animal.dead:
		return "dead"
	match animal.state:
		"sleep":
			return "sleep"
		"drink":
			return "drink"
		"graze", "eat":
			return "eat"
		"flee", "hunt":
			return "run"
		"walk":
			return "walk"
	return "idle"

# blend от 0 до 1: какая часть пути между прошлым и нынешним тиком пройдена.
func refresh(land: Land, blend: float, delta: float) -> void:
	if animal == null or model == null:
		return
	if animal.removed:
		visible = false
		return
	visible = true
	var spot := animal.prev_pos.lerp(animal.pos, blend)
	var walked := 0.0 if last_spot == Vector2.INF else spot.distance_to(last_spot)
	last_spot = spot
	position = Vector3(spot.x, land.height(spot), spot.y)
	var grown := animal.growth() * float(BIG.get(animal.species, 1.1))
	model.scale = Vector3.ONE * grown

	var way := animal.pos - animal.prev_pos
	var look_angle := atan2(way.x, way.y) if way.length() > 0.01 else animal.facing
	rotation.y = lerp_angle(rotation.y, look_angle, 1.0 - exp(-delta * 10.0))

	if player == null:
		return
	var title := clip_for_state()
	if title != clip and player.has_animation(title):
		clip = title
		player.play(clip, 0.25)
	if not player.is_playing():
		return
	# Шаг и бег идут от пройденных метров, остальные позы — от времени.
	if clip == "walk" or clip == "run":
		var stride := float(STRIDE.get(animal.species, 2.0)) * grown
		if clip == "run":
			stride *= RUN_FACTOR
		var part := minf(walked / stride, 0.2) * player.current_animation_length
		player.advance(part)
	else:
		player.advance(delta)
