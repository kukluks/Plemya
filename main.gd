extends Node
# Точка входа — только склейка: симуляция, видимый мир, люди, панель.
# Сохранение живёт в presentation/game_save.gd, просвет в листве — в leaf_peek.gd.

const HUMAN_VIEW := preload("res://presentation/human_view.tscn")
const TICKS_PER_SECOND := 2.0    # на скорости x1
const MAX_TICKS_PER_FRAME := 32  # чтобы слабый компьютер замедлял время, а не зависал

@export var seed_value := 1      # поменяй в инспекторе, и мир будет другим

var sim: Simulation
var speed := 1.0                 # 0 = пауза, меньше 1 = медленнее обычного
var debt := 0.0                  # какая часть следующего тика уже прошла

var world: WorldView = preload("res://world.tscn").instantiate()   # видимый мир: земля, лес, свет
var people_views := Node3D.new()
var animals_views := Node3D.new()
var animal_views_by_id := {}
var leaf_peek := LeafPeek.new()

@onready var picture: PixelView = $PixelView
@onready var control: CameraControl = $CameraControl
@onready var panel: SpeedPanel = $UI/SpeedPanel

func _ready() -> void:
	picture.view.add_child(world)
	picture.view.add_child(people_views)
	picture.view.add_child(animals_views)
	panel.speed_chosen.connect(set_speed)
	panel.save_pressed.connect(save_game)
	panel.load_pressed.connect(load_game)
	show_simulation(Simulation.create(seed_value))
	set_speed(1)

# --- Время и картинка ---

func _process(delta: float) -> void:
	debt = minf(debt + delta * TICKS_PER_SECOND * speed, MAX_TICKS_PER_FRAME)
	while debt >= 1.0:
		sim.step()
		debt -= 1.0
	for view: HumanView in people_views.get_children():
		view.refresh(sim.land, debt, delta)
	sync_animal_views()
	for view: AnimalView in animals_views.get_children():
		view.refresh(sim.land, debt, delta)
	leaf_peek.update(control, people_views, delta)
	world.refresh(sim.time, debt, speed >= 64, delta)
	world.set_fire(sim.world.fire_at(sim.land.fire_indices[0]) if not sim.land.fire_indices.is_empty() else 1.0)
	world.fit_to_zoom(picture.drawn_tall, picture.camera.far)
	panel.show_time(sim.time.text())

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_P:
		for view: HumanView in people_views.get_children():
			view.show_next_pose()

func set_speed(value: float) -> void:
	speed = value
	panel.show_speed(value)

# --- Люди на экране ---

func show_simulation(new_sim: Simulation) -> void:
	sim = new_sim
	debt = 0.0
	for view in people_views.get_children():
		view.free()
	for human in sim.world.people:
		var view: HumanView = HUMAN_VIEW.instantiate()
		view.human = human
		people_views.add_child(view)
	for view in animals_views.get_children():
		view.free()
	animal_views_by_id.clear()
	sync_animal_views()

# Животные рождаются и пропадают прямо в игре: показ догоняет список мира.
func sync_animal_views() -> void:
	for animal in sim.world.animals:
		if not animal_views_by_id.has(animal.id):
			var view := AnimalView.new()
			view.animal = animal
			animals_views.add_child(view)
			animal_views_by_id[animal.id] = view
	for animal_id in animal_views_by_id.keys():
		var view: AnimalView = animal_views_by_id[animal_id]
		if view.animal.removed:
			animal_views_by_id.erase(animal_id)
			view.queue_free()

# --- Сохранение (файл — в game_save.gd) ---

func save_game() -> void:
	if not GameSave.save(sim):
		panel.show_message("Не удалось сохранить")
		return
	panel.show_message("Сохранено. Отпечаток мира: " + sim.fingerprint())

func load_game() -> void:
	if not GameSave.exists():
		panel.show_message("Сохранения ещё нет")
		return
	var loaded := GameSave.load_sim()
	if loaded == null:
		panel.show_message("Сохранение повреждено или от другой версии")
		return
	show_simulation(loaded)
	set_speed(0)
	panel.show_message("Загружено. Отпечаток мира: " + sim.fingerprint())
