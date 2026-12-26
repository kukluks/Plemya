@tool
class_name WorldView extends Node3D
# Видимый мир. Открой world.tscn: карта видна прямо в редакторе.
# Свои модели перетаскивай мышкой на карту. Things — просто папка для порядка.

const SCENE := "res://world.tscn"

## Нажми, если передвинул предметы: лес и трава расступятся вокруг них.
@export_tool_button("Перерисовать карту") var redraw := rebuild
## Который час показывать в редакторе. На игру не влияет.
@export_range(0.0, 24.0, 0.25) var preview_hour := 10.0: set = set_preview_hour
## Какое время года показывать в редакторе. На игру не влияет.
@export_enum("Весна", "Лето", "Осень", "Зима") var preview_season := 1: set = set_preview_season

@onready var ground: GroundView = $Ground
@onready var plants: PlantsView = $Plants
@onready var light: DayLight = $DayLight

var fire_flame: MeshInstance3D
var fire_sparks: CPUParticles3D
var fire_smoke: CPUParticles3D

func _ready() -> void:
	Look.prepare()
	rebuild()

func rebuild() -> void:
	Land.setup(read_things(self))
	ground.build(Land.get_shared())
	plants.build(Land.get_shared())
	stand_on_ground()
	if Engine.is_editor_hint():
		ground.add_floor()               # чтобы перетащенная модель вставала на землю
		show_preview()

func refresh(time: WorldTime, blend: float, fast: bool, delta: float) -> void:
	show_time(time.hour(blend), time.year_part(blend), fast, delta)

func show_time(hour: float, year: float, fast: bool, delta: float) -> void:
	var darkness := light.refresh(hour, year, fast, delta)
	if Engine.is_editor_hint():
		return
	for lamp: FireLight in find_children("*", "FireLight", true, false):
		lamp.darkness = darkness

# Насколько горит костёр (0 погас, 1 пылает) — картинка следует за симуляцией:
# пламя меньше, искр и дыма меньше, свет тише. Показ следит за костром стоянки.
func set_fire(level: float) -> void:
	if fire_flame == null:
		var camp := find_child("Campfire", true, false)
		if camp == null:
			return
		fire_flame = camp.find_child("Flame", true, false)
		fire_sparks = camp.find_child("Sparks", true, false)
		fire_smoke = camp.find_child("Smoke", true, false)
	if fire_flame:
		fire_flame.visible = level > 0.03
		fire_flame.scale = Vector3.ONE * maxf(level, 0.001)
	if fire_sparks:
		fire_sparks.emitting = level > 0.15
	if fire_smoke:
		fire_smoke.emitting = level > 0.05
	for lamp: FireLight in find_children("*", "FireLight", true, false):
		lamp.amount = level

# Подстраивает мелочи под приближение камеры. tall — метров по высоте экрана.
func fit_to_zoom(tall: float, camera_far: float) -> void:
	plants.show_grass(tall < 110.0)
	light.sun.directional_shadow_max_distance = camera_far

# --- Предметы, поставленные руками ---

# Карта для симуляции. Нужна и без окна, поэтому сцену можно прочитать, не показывая.
static func load_land() -> void:
	var scene := (load(SCENE) as PackedScene).instantiate()
	Land.setup(read_things(scene))
	scene.free()

static func find_things(folder: Node) -> Array[MapThing]:
	var found: Array[MapThing] = []
	for node in folder.get_children():
		if node is MapThing:
			found.append(node)
		else:
			found.append_array(find_things(node))
	return found

# Переводит узлы сцены в простые данные: симуляция про узлы не знает.
static func read_things(folder: Node) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for thing in find_things(folder):
		var place := ModelShelf.place_in(folder, thing)
		var size := place.basis.get_scale().x
		list.append({kind = thing.kind_name(), pos = Vector2(place.origin.x, place.origin.z),
			size = size, turn = place.basis.get_euler().y, radius = thing.radius * size})
	return list

func stand_on_ground() -> void:
	for thing in find_things(self):
		if thing.on_ground:
			var p := thing.global_position
			var y := Land.get_shared().height(Vector2(p.x, p.z)) - 0.05
			if absf(p.y - y) > 0.001:
				thing.global_position.y = y

# --- Только в редакторе ---

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		stand_on_ground()

func set_preview_hour(value: float) -> void:
	preview_hour = value
	show_preview()

func set_preview_season(value: int) -> void:
	preview_season = value
	show_preview()

func show_preview() -> void:
	if Engine.is_editor_hint() and is_node_ready():
		show_time(preview_hour, preview_season + 0.5, false, 0.0)
		light.sun.directional_shadow_max_distance = 200.0
