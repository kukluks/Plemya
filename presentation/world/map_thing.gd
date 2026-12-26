@tool
class_name MapThing extends Node3D
# Предмет, который стоит на карте. Этот скрипт сам появляется у каждой модели из
# Blender, а его настройки видны справа, в инспекторе.

## Чем этот предмет будет для людей: campfire, oak, hut… Пусто = имя файла без номера.
@export var kind := ""
## Сколько метров вокруг занято. Туда не ступают люди, там не растут деревья и трава. 0 = можно ходить.
@export_range(0.0, 20.0, 0.05) var radius := 0.0
## Сам встаёт на землю. Выключи, если предмет должен висеть или лежать на другом.
@export var on_ground := true
## Какое движение из Blender повторять. Пусто = первое. Слово none = стоять неподвижно.
@export var animation := ""
## Ложится ли зимой снег сверху.
@export var gets_snow := true

func _ready() -> void:
	Look.prepare()
	if not gets_snow:
		stay_warm()
	if not Engine.is_editor_hint():
		start_moving()

func kind_name() -> String:
	if not kind.is_empty():
		return kind
	var file := scene_file_path.get_file().get_basename()
	return file.rstrip("0123456789").trim_suffix("_")

func start_moving() -> void:
	var player: AnimationPlayer = find_child("AnimationPlayer", true, false)
	if player == null or animation == "none":
		return
	var title := animation
	if title.is_empty() and not player.get_animation_list().is_empty():
		title = player.get_animation_list()[0]
	if player.has_animation(title):
		player.play(title)
	else:
		push_error("У модели «%s» нет движения «%s». Проверь имя Action в Blender" % [name, title])

func stay_warm() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var paint := part.get_active_material(i) as ModelPaint
			if paint:
				paint = paint.duplicate()
				paint.gets_snow = false
				part.set_surface_override_material(i, paint)
