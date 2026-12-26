extends Control
# Проверки симуляции. Открой tests.tscn в Godot и нажми F6.
# Без окна: godot --headless --path . res://tests/tests.tscn

var lines: Array[String] = []
var failed := 0

func _ready() -> void:
	WorldView.load_land()
	test_same_seed()
	test_save_and_continue()
	test_bad_save()
	test_calendar()
	test_nobody_in_water()
	test_simulation_is_clean()
	test_models()
	test_placed_things()
	test_object_properties()
	test_pathfinding_around()
	test_stage2_needs_and_actions()
	test_player_intention()
	test_causes_and_habits()
	test_stage3()
	lines.append("")
	lines.append("ВСЁ РАБОТАЕТ" if failed == 0 else "СЛОМАНО ПРОВЕРОК: %d" % failed)
	$Text.text = "\n".join(lines)
	print($Text.text)
	if DisplayServer.get_name() == "headless":
		if failed == 0:
			print("PLEMYA_STANDARD_TESTS_PASSED")
		get_tree().quit(1 if failed > 0 else 0)

func check(title: String, ok: bool) -> void:
	lines.append(("[ок]   " if ok else "[СБОЙ] ") + title)
	if not ok:
		failed += 1

func world_after(seed_value: int, days: int) -> Simulation:
	var sim := Simulation.create(seed_value)
	sim.run_days(days)
	return sim

func test_same_seed() -> void:
	var first := world_after(1, 48).fingerprint()
	check("Один seed даёт один и тот же мир", first == world_after(1, 48).fingerprint())
	check("Другой seed даёт другой мир", first != world_after(2, 48).fingerprint())

func test_save_and_continue() -> void:
	var same := true
	for seed_value in range(1, 21):
		var saved := Simulation.from_json(world_after(seed_value, 10).to_json())
		saved.run_days(20)
		same = same and saved.fingerprint() == world_after(seed_value, 30).fingerprint()
	check("Сохранение на 10-й день не меняет историю (20 миров)", same)

func test_bad_save() -> void:
	var refused := Simulation.from_json("это не сохранение") == null
	refused = refused and Simulation.from_json("{\"version\": 999}") == null
	check("Сломанное сохранение не роняет игру", refused)

func test_calendar() -> void:
	var time := WorldTime.new()
	time.tick = WorldTime.START_TICK
	check("Мир начинается весенним утром", time.text() == "Год 1, весна, день 1, 07:00")
	time.tick = WorldTime.TICKS_PER_YEAR - 1
	check("Год кончается зимой", time.text() == "Год 1, зима, день 90, 23:54")
	time.tick += 1
	check("После зимы идёт весна второго года", time.text() == "Год 2, весна, день 1, 00:00")

func test_nobody_in_water() -> void:
	var dry := true
	for seed_value in range(1, 6):
		var sim := Simulation.create(seed_value)
		for i in 2000:
			sim.step()
			for human in sim.world.people:
				dry = dry and not sim.land.is_blocked(human.pos)
	check("Люди не ходят по воде и сквозь деревья", dry)

func test_models() -> void:
	var problems := ModelShelf.human_problems()
	var scene := (load(WorldView.SCENE) as PackedScene).instantiate()
	for list: String in ["oaks", "birches", "pines", "bushes", "rocks", "reeds", "grass"]:
		var models: Array = scene.get_node("Plants").get(list)
		if models.is_empty() or models.has(null):
			problems.append("В world.tscn у Plants пустой список " + list)
	var fires := WorldView.read_things(scene).filter(func(thing: Dictionary) -> bool: return thing.kind == "campfire")
	if fires.is_empty():
		problems.append("В world.tscn нет костра")
	for species: String in ["deer", "rabbit", "boar", "wolf"]:
		if load("res://models/" + species + ".glb") == null:
			problems.append("Нет модели зверя " + species)
	scene.free()
	check("Модели и сцена мира на месте " + ", ".join(problems), problems.is_empty())

func test_placed_things() -> void:
	var spot := Vector2(-6, 2)
	var land := Land.new([{kind = "hut", pos = spot, size = 1.0, turn = 0.0, radius = 3.0}])
	var ok := land.is_blocked(spot) and land.is_blocked(spot + Vector2(1.5, 0)) and not land.is_blocked(spot + Vector2(6, 0))
	check("Предмет, поставленный в сцену, люди обходят", ok)

func test_object_properties() -> void:
	var land := Land.new([
		{kind = "spring", pos = Vector2(-20, 18), size = 1.0, turn = 0.0, radius = 0.0},
		{kind = "bush", pos = Vector2(-18, 20), size = 1.0, turn = 0.0, radius = 0.0},
		{kind = "campfire", pos = Vector2(-16, 22), size = 1.0, turn = 0.0, radius = 1.3},
	])
	var props := {}
	for thing in land.things:
		if thing.by_hand:
			props[thing.kind] = thing.props
	var ok := float(props.get("spring", {}).get("water", 0.0)) > 0.0
	ok = ok and float(props.get("bush", {}).get("food", 0.0)) > 0.0
	ok = ok and float(props.get("campfire", {}).get("heat", 0.0)) > 0.0
	check("Предметы работают через свойства: вода поит, куст кормит, костёр греет", ok)

func test_pathfinding_around() -> void:
	var land := Land.get_shared()
	var from := Vector2(-2, -3)
	var to := Vector2(6, -3)
	var cell := land.cell_index(land.cell_of(to))
	var reach := land.reachable_from(from, [], [], cell)
	var found: Dictionary = reach.get("found", {})
	var path: Array[Vector2] = land.build_path(reach, cell, from) if found.has("goto") else []
	var clear := not path.is_empty()
	var at := from
	for point in path:
		clear = clear and not land.is_blocked(point) and land.is_clear_line(at, point)
		at = point
	check("Путь обходит костёр, а не идёт сквозь него", found.has("goto") and clear and land.is_blocked(Vector2(4, -3)))

func test_stage2_needs_and_actions() -> void:
	var sim := Simulation.create(7)
	var seen := {}
	var ok := true
	for i in 3000:
		sim.step()
		var human := sim.world.people[0]
		if human.phase == "do":
			seen[human.verb] = true
		ok = ok and not sim.land.is_blocked(human.pos)
		ok = ok and human.food >= 0.0 and human.food <= 100.0 and human.thirst >= 0.0 and human.energy >= 0.0 and human.warmth >= 0.0
	# Греется он теперь делом: сидит у огня (warm) или подкладывает дрова (fuel).
	check("Человек сам пьёт, ест, греется и отдыхает", seen.has("drink") and seen.has("eat") and (seen.has("warm") or seen.has("fuel")) and seen.has("rest"))
	check("Потребности человека остаются в разумных пределах", ok and sim.world.people[0].health > 0.0)

func test_player_intention() -> void:
	var sim := Simulation.create(3)
	var sent := sim.command_human(0, "drink")
	var seen := false
	for i in 300:
		sim.step()
		var human := sim.world.people[0]
		if human.phase == "do" and human.verb == "drink" and human.source == "player":
			seen = true
			break
	check("Приказ игрока исполняется как обычное действие", sent and seen)

# Главный принцип: у дела есть причина. Успешное дело становится привычкой,
# а замёрзший и уставший человек сам идёт греться и объясняет, зачем.
func test_causes_and_habits() -> void:
	var themed := Human.new(1, "Тестовый")
	themed.verb = "drink"
	themed.finish_action(true)
	check("Успешное дело становится привычкой", themed.habit_count >= 1)
	var sim := Simulation.create(1)
	var cold := Human.new(2, "Мёрзнущий")
	cold.pos = Vector2(14, 6)
	cold.energy = 30.0
	cold.warmth = 5.0
	cold.food = 70.0
	cold.thirst = 70.0
	cold.health = 100.0
	sim.world.people.clear()
	sim.world.people.append(cold)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 12:
		cold.update(sim.land, sim.world, rng, 12.0)
	check("Замёрзший человек идёт к костру и объясняет причину", cold.verb == "warm" and cold.why != "")
	var lazy_one := Human.new(1, "Ленивец")
	lazy_one.personality.conscientiousness = -0.9
	lazy_one.habit_verb = "drink"
	lazy_one.habit_count = 8
	lazy_one.energy = 30.0
	var busy_one := Human.new(2, "Обычный")
	busy_one.personality.conscientiousness = 0.9
	busy_one.habit_verb = "drink"
	busy_one.habit_count = 8
	busy_one.energy = 30.0
	check("Ленивец привычку слушается сильнее обычного", Habits.loyalty(lazy_one) > Habits.loyalty(busy_one))

# Ступень 3: карта 2000x2000, звери живут и убегают, человек охотится сам,
# разделанная туша становится запасом, зимой ягоды мёрзнут, волк ловит кролика.
func test_stage3() -> void:
	var land := Land.get_shared()
	check("Карта выросла до 2000x2000", Land.SIZE == 2000.0 and land.things.size() > 20000)
	var sim := Simulation.create(1)
	var counts := {}
	var deer_near := false
	for a in sim.world.animals:
		counts[a.species] = int(counts.get(a.species, 0)) + 1
		if a.species == "deer" and a.pos.length() < 150.0:
			deer_near = true
	check("Звери четырёх видов посеяны, олени — у стоянки", counts.has("deer") and counts.has("rabbit") and counts.has("boar") and counts.has("wolf") and deer_near)
	var dry := true
	for i in 600:
		sim.step()
		for a in sim.world.animals:
			if not a.removed:
				dry = dry and not land.is_blocked(a.pos)
	check("Звери не ходят по воде и сквозь деревья", dry)

	# Охота приказом, потом разделка уже по собственной причине.
	var hunt_sim := Simulation.create(1)
	var hunter: Human = hunt_sim.world.people[0]
	var rabbit: Animal = null
	var best := INF
	for a in hunt_sim.world.animals:
		if a.species == "rabbit" and a.pos.length() < best:
			best = a.pos.length()
			rabbit = a
	hunter.pos = land.free_spot_near(rabbit.pos + Vector2(9, 0))
	hunter.prev_pos = hunter.pos
	hunter.food = 5.0
	hunt_sim.command_human(hunter.id, "hunt")
	var hunted := false
	for i in 900:
		hunt_sim.step()
		if rabbit.dead and rabbit.death_cause == "human":
			hunted = true
			break
	check("Человек догоняет кролика и забивает его", hunted and rabbit.carcass > 0.5)
	hunter.food = 5.0
	var got_meat := false
	for i in 900:
		hunt_sim.step()
		if hunter.meat > 0.05:
			got_meat = true
			break
	check("Тушу человек разделывает сам и несёт мясо", got_meat)

	# Зимой ягоды у кустов мёрзнут, весной снова отрастают.
	var winter_sim := Simulation.create(1)
	var bush_i: int = winter_sim.land.bush_indices[0]
	winter_sim.world.thing_amounts[bush_i] = 2.0
	winter_sim.time.tick = 275 * WorldTime.TICKS_PER_DAY
	winter_sim.regrow_food()
	winter_sim.regrow_food()
	var winter_amount: float = winter_sim.world.thing_amounts[bush_i]
	winter_sim.time.tick = 30 * WorldTime.TICKS_PER_DAY
	winter_sim.world.thing_amounts[bush_i] = 0.1
	winter_sim.regrow_food()
	check("Зимой ягоды мёрзнут, весной отрастают", winter_amount < 2.0 and winter_sim.world.thing_amounts[bush_i] > 0.1)

	# Олень убегает от подходящего человека.
	var flee_sim := Simulation.create(1)
	var deer: Animal = null
	best = INF
	for a in flee_sim.world.animals:
		if a.species == "deer" and a.pos.length() < best:
			best = a.pos.length()
			deer = a
	var h4: Human = flee_sim.world.people[0]
	h4.pos = land.free_spot_near(deer.pos + Vector2(10, 0))
	h4.prev_pos = h4.pos
	var saw_flee := false
	var deer_before := deer.pos
	for i in 60:
		h4.pos = land.free_spot_near(deer.pos + Vector2(6, 0))
		flee_sim.step()
		if deer.state == "flee":
			saw_flee = true
	check("Олень убегает от человека", saw_flee and deer.pos.distance_to(deer_before) > 20.0)

	# Волк ловит кролика: тот устаёт от долгого бегства.
	var wolf_sim := Simulation.create(1)
	var wolf: Animal = null
	var hare: Animal = null
	for a in wolf_sim.world.animals:
		if wolf == null and a.species == "wolf":
			wolf = a
		if hare == null and a.species == "rabbit":
			hare = a
	wolf_sim.world.animals.clear()
	wolf_sim.world.animals.append(wolf)
	wolf_sim.world.animals.append(hare)
	hare.pos = Vector2(14, 6)
	hare.prev_pos = hare.pos
	hare.anchor = hare.pos
	wolf.pos = Vector2(2, 16)   # сухая поляна: в реке у z=6 волк бы просто стоял
	wolf.prev_pos = wolf.pos
	wolf.hunger = 5.0
	var wolf_got := false
	for i in 1500:
		wolf_sim.step()
		if hare.dead and hare.death_cause == "wolf":
			wolf_got = true
			break
	check("Волк ловит кролика", wolf_got)

	# Сохранение со зверями не меняет историю.
	var save_sim := world_after(3, 2)
	var loaded := Simulation.from_json(save_sim.to_json())
	check("Сохранение хранит зверей и не меняет мир", loaded != null and loaded.world.animals.size() == save_sim.world.animals.size() and loaded.fingerprint() == save_sim.fingerprint())

# Правила из плана: симуляция не знает о картинке и не берёт случайность со стороны.
func test_simulation_is_clean() -> void:
	var banned := RegEx.create_from_string(
		"extends Node|res://presentation|_process\\(|(?<![\\w.])(randf|randi|randfn|randf_range|randi_range|randomize)\\(|\\.(shuffle|pick_random)\\(")
	var dirty: Array[String] = []
	for path in find_scripts("res://simulation"):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if banned.search(line.get_slice("#", 0)):
				dirty.append(path + ": " + line.strip_edges())
	check("В simulation/ нет картинки и чужой случайности " + ", ".join(dirty), dirty.is_empty())

func find_scripts(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		found.append_array(find_scripts(folder.path_join(inner)))
	return found
