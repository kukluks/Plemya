class_name AnimalWorld extends RefCounted
# Жизнь животных вместе: кто где родился, кто кого боится и ест.
# Одно животное — animal.gd, тут только общие правила: стаи, побег,
# жажда, охота волков, потомство весной и порча туш к концу дня.

# Повороты, которыми обходят воду и деревья, когда прямо стоять нельзя.
const TURNS := [0.0, 0.55, -0.55, 1.05, -1.05, 1.7, -1.7, 2.4, -2.4]

# Сколько живности каждого вида держит земля (с поправкой среды на сезон).
static func spawn(land: Land, world: WorldState, rng: RandomNumberGenerator, game_factor: float) -> void:
	# Олени — три стада у реки. Первое — на виду у стоянки, чтобы было на кого смотреть.
	var herd_anchors := [
		Vector2(land.river_x(24.0) - 17.0, 24.0),
		bank_point(land, -190.0, 1) + Vector2(34, 12),
		bank_point(land, 300.0, -1) + Vector2(-38, -14),
	]
	for h in herd_anchors.size():
		var count := maxi(3, roundi(7.0 * game_factor))
		for i in count:
			add_animal(world, "deer", free_point(land, rng, herd_anchors[h], 26.0), herd_anchors[h], h)
	# Кролики парами по лугам.
	var pairs := maxi(4, roundi(11.0 * game_factor))
	for i in pairs:
		var z := rng.randf_range(-650.0, 650.0)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var home := Vector2(land.river_x(z) + side * rng.randf_range(14.0, 130.0), z)
		var n := maxi(1, roundi(2.0 * game_factor))
		for j in n:
			add_animal(world, "rabbit", free_point(land, rng, home, 18.0), home, -1)
	# Кабаны — двумя группами в лесу, подальше от реки.
	var boar_groups := maxi(1, roundi(2.0 * game_factor))
	for g in boar_groups:
		var home := forest_point(land, rng, 600.0)
		var n := maxi(2, roundi(4.0 * game_factor))
		for i in n:
			add_animal(world, "boar", free_point(land, rng, home, 30.0), home, 10 + g)
	# Волки:стая и одиночка.
	var pack_home := forest_point(land, rng, 450.0)
	for i in maxi(2, roundi(3.0 * game_factor)):
		add_animal(world, "wolf", free_point(land, rng, pack_home, 45.0), pack_home, 20)
	lonely_wolf(land, world, rng)

static func lonely_wolf(land: Land, world: WorldState, rng: RandomNumberGenerator) -> void:
	var home := forest_point(land, rng, 700.0)
	add_animal(world, "wolf", free_point(land, rng, home, 20.0), home, -1)

static func add_animal(world: WorldState, species: String, pos: Vector2, anchor: Vector2, herd: int) -> Animal:
	var a := Animal.new()
	a.id = world.next_animal_id
	world.next_animal_id += 1
	a.species = species
	a.pos = pos
	a.prev_pos = pos
	a.anchor = anchor
	a.target_pos = pos
	a.herd = herd
	a.health = a.stat("hp")
	a.age_days = 220 + (a.id * 37) % 500
	a.hunger = 70.0 + float(a.id * 13 % 30)
	a.state = "graze"
	a.state_left = 20 + a.id * 7 % 50
	a.cache_stats()
	world.animals.append(a)
	return a

# Точка на берегу реки у высоты z: сторону задаёт знак.
static func bank_point(land: Land, z: float, side: float) -> Vector2:
	return Vector2(land.river_x(z) + side * (land.river_half_width(z) + 1.4), z)

# Случайное сухое место в лесу не ближе чем from_river_m от воды.
static func forest_point(land: Land, rng: RandomNumberGenerator, radius: float) -> Vector2:
	for attempt in 40:
		var p := Vector2(rng.randf_range(-radius, radius), rng.randf_range(-radius, radius))
		if p.length() < 120.0:
			continue
		if not land.is_blocked(p) and land.from_river(p) > 14.0:
			return p
	return Vector2(120, -160)

static func free_point(land: Land, rng: RandomNumberGenerator, around: Vector2, radius: float) -> Vector2:
	for attempt in 24:
		var p := around + Vector2(rng.randf_range(-radius, radius), rng.randf_range(-radius, radius)) if radius > 0.0 else around
		if not land.is_blocked(p) and not land.is_water(p):
			return p
	return land.free_spot_near(around)

# Один тик всех животных. Порядок как у людей: природа, потом дела.
static func update_all(sim: Simulation) -> void:
	var world := sim.world
	var hour := sim.time.hour()
	var night := hour < 6.0 or hour >= 19.0
	var season := sim.time.season()
	var spatial := world.animal_index
	spatial.begin_update(world.animals)

	for animal_index in world.animals.size():
		var a := world.animals[animal_index]

		if a.removed:
			continue

		a.prev_pos = a.pos
		step_animal(a, sim, night, season)

		if spatial.active and a.prev_pos != a.pos:
			spatial.update_position(animal_index, a.prev_pos)

	spatial.finish_update()
	if sim.time.tick % WorldTime.TICKS_PER_DAY == 0:
		daily(sim, season)   # уборка испорченных туш — в daily(), раз в день

static func step_animal(a: Animal, sim: Simulation, night: bool, season: int) -> void:
	if a.dead:
		return
	var stats := Animal.species_of(a.species)
	a.thirst_ticks += 1
	a.hurt_left = maxi(0, a.hurt_left - 1)
	a.zigzag_left = maxi(0, a.zigzag_left - 1)
	var winter := season == 3
	a.hunger = clampf(a.hunger - 0.045 * (1.6 if winter else 1.0) * (1.3 if a.state == "flee" or a.state == "hunt" else 1.0), 0.0, 100.0)
	if a.hunger <= 0.0:
		a.health -= 0.008
		if a.health <= 0.0:
			a.die("winter")
			return
	if a.state == "flee" or a.state == "hunt":
		a.stamina = maxf(0.0, a.stamina - a.drain_sp * (1.3 if winter else 1.0))
	else:
		a.stamina = minf(100.0, a.stamina + 0.3)
	var tired := 0.45 + 0.55 * a.stamina / 100.0
	if a.is_predator():
		wolf_step(a, sim, stats, night, tired)
	else:
		prey_step(a, sim, stats, night, season, tired)

static func prey_step(a: Animal, sim: Simulation, stats: Dictionary, night: bool, season: int, tired: float) -> void:
	var land := sim.land
	var rng := sim.rng
	# Опасность проверяем не каждый тик, а раз в шесть: зверь всё равно
	# замечает бегущего человека задолго до удара, а работы в разы меньше.
	a.threat_left = maxi(0, a.threat_left - 1)
	if a.threat_left <= 0:
		a.threat_pos = nearest_threat(a, sim, a.eye_r * (0.65 if night else 1.0))
		a.threat_left = 6
	var threat := a.threat_pos
	if threat != Vector2.INF:
		a.state = "flee"
		var away := (a.pos - threat)
		if away.length() < 0.01:
			away = Vector2.RIGHT
		var dir := away.normalized()
		if a.species == "rabbit":
			if a.zigzag_left <= 0:
				a.zigzag_dir = rng.randf_range(-0.9, 0.9)
				a.zigzag_left = 6
			dir = dir.rotated(a.zigzag_dir)
		walk_to(a, a.pos + dir * 30.0, a.flee_sp * tired, land)
		if a.pos.distance_squared_to(threat) > a.eye_r * a.eye_r * 4.0:
			calm_down(a, sim, season)
		return
	if a.state == "flee":
		calm_down(a, sim, season)
	if night and a.hunger > 15.0:
		a.state = "sleep"
		return
	if a.state == "sleep":
		a.state = "walk"
		pick_new_target(a, sim, season)
		return
	if a.state != "drink" and thirsty(a, stats):
		if a.state != "drink":
			a.state = "walk"
			a.target_pos = bank_point(land, a.pos.y, 1.0 if a.pos.x >= land.river_x(a.pos.y) else -1.0)
		if walk_to(a, a.target_pos, a.walk_sp, land):
			a.state = "drink"
			a.state_left = 8
		return
	match a.state:
		"drink":
			a.state_left -= 1
			if a.state_left <= 0:
				a.thirst_ticks = 0
				a.state = "graze"
				a.state_left = rng.randi_range(25, 70)
		"graze":
			a.hunger = minf(100.0, a.hunger + (0.25 if season == 3 else 0.9))
			a.state_left -= 1
			if a.state_left <= 0:
				a.state = "walk"
				pick_new_target(a, sim, season)
		_:
			if walk_to(a, a.target_pos, a.walk_sp, land):
				a.state = "graze"
				a.state_left = rng.randi_range(25, 70)

static func wolf_step(a: Animal, sim: Simulation, stats: Dictionary, night: bool, tired: float) -> void:
	var land := sim.land
	var rng := sim.rng
	var world := sim.world
	var season := sim.time.season()
	if a.state == "eat":
		var meal := nearest_carcass(world, a.pos, 3.0)
		if meal != null:
			meal.carcass = maxf(0.0, meal.carcass - 0.05)
			a.hunger = minf(100.0, a.hunger + 0.5)
			if meal.carcass <= 0.05 or a.hunger >= 99.0:
				calm_down(a, sim, season)
			return
		calm_down(a, sim, season)
	# Голодный волк ищет добычу. Зимой отчаявшийся может напасть и на человека.
	# Добычу ищет раз в восемь тиков и помнит, кого гонит.
	a.scan_left = maxi(0, a.scan_left - 1)
	if a.scan_left <= 0:
		var found := nearest_prey(world, a.pos, a.eye_r + (30.0 if night else 0.0))
		a.prey_id = found.id if found != null else -1
		a.scan_left = 8
	var prey := animal_by_id(world, a.prey_id)
	if prey != null and (prey.dead or prey.removed):
		prey = null
		a.prey_id = -1
	if prey != null and a.hunger < 60.0:
		a.state = "hunt"
		walk_to(a, prey.pos, a.run_sp * tired, land)
		if a.pos.distance_to(prey.pos) < 1.9 and a.hurt_left <= 0:
			a.hurt_left = 9
			if rng.randf() < 0.7:
				prey.health -= 1.0
				if prey.species == "boar" and rng.randf() < 0.3:
					a.health -= 1.0   # кабан не сдаётся просто так
					if a.health <= 0.0:
						a.die("boar")
						return
				if prey.health <= 0.0:
					prey.die("wolf")
					a.state = "eat"
					a.prey_id = -1
					a.target_pos = prey.pos
				else:
					prey.state = "flee"
		return
	if a.state == "hunt":
		calm_down(a, sim, season)
	# Человека волк обычно боится и уходит; зимой, голодный, может и укусить.
	var human := nearest_human(world, a.pos, 18.0)
	if human != null:
		var winter_desperate := season == 3 and a.hunger < 20.0 and human.health < 60.0
		if winter_desperate and a.pos.distance_to(human.pos) < 2.0 and a.hurt_left <= 0:
			a.hurt_left = 14
			human.health = maxf(1.0, human.health - 3.0)
			sim.journal.add(sim.time.tick, &"wolf_bites_human", {species = a.species, human_id = float(human.id)}, a.id)
			return
		walk_to(a, a.pos + (a.pos - human.pos).normalized() * 30.0, a.flee_sp, land)
		return
	if a.state != "drink" and thirsty(a, stats):
		if a.state != "drink":
			a.state = "walk"
			a.target_pos = bank_point(land, a.pos.y, 1.0 if a.pos.x >= land.river_x(a.pos.y) else -1.0)
		if walk_to(a, a.target_pos, a.walk_sp, land):
			a.state = "drink"
			a.state_left = 8
		return
	match a.state:
		"drink":
			a.state_left -= 1
			if a.state_left <= 0:
				a.thirst_ticks = 0
				a.state = "walk"
				pick_new_target(a, sim, season)
		"graze", "sleep":
			if night:
				a.state = "walk"
				pick_new_target(a, sim, season)
			else:
				a.state = "sleep"
		_:
			if walk_to(a, a.target_pos, a.walk_sp, land):
				a.state = "graze"
				a.state_left = rng.randi_range(15, 45)

static func calm_down(a: Animal, sim: Simulation, season: int) -> void:
	a.state = "walk"
	pick_new_target(a, sim, season)

# Куда побрести: вокруг дома, а зимой ближе к реке и лесу.
static func pick_new_target(a: Animal, sim: Simulation, season: int) -> void:
	var rng := sim.rng
	var land := sim.land
	var home := a.anchor
	if season == 3:
		var bank := bank_point(land, a.anchor.y, 1.0 if a.anchor.x >= land.river_x(a.anchor.y) else -1.0)
		home = a.anchor.lerp(bank + Vector2(25.0 * signf(a.anchor.x - bank.x), 0.0), 0.4)
	var reach := float(Animal.species_of(a.species).get("range", 60.0))
	var spot := home + Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach))
	a.target_pos = land.free_spot_near(spot) if land.is_blocked(spot) else spot

static func thirsty(a: Animal, _stats: Dictionary) -> bool:
	return a.thirst_ticks > a.thirst_limit

# Идти к точке, обходя воду и занятые клетки поворотом «на месте». true = дошёл.
static func walk_to(a: Animal, target: Vector2, speed: float, land: Land) -> bool:
	var to := target - a.pos
	var dist := to.length()
	if dist <= maxf(speed * 0.9, 0.6):
		return true
	var dir := to / dist
	for ang: float in TURNS:
		var step_dir := dir.rotated(ang)
		var next := a.pos + step_dir * speed
		if not land.is_blocked(next):
			a.pos = next
			a.facing = atan2(step_dir.x, step_dir.y)
			return dist - speed * cos(ang) <= maxf(speed * 0.9, 0.6)
	return false

static func nearest_threat(a: Animal, sim: Simulation, eye: float) -> Vector2:
	var best := Vector2.INF
	var best_d2 := eye * eye
	for human in sim.world.people:
		var d2 := a.pos.distance_squared_to(human.pos)
		var moving := human.prev_pos.distance_squared_to(human.pos) > 0.0001
		if d2 < best_d2 and (moving or d2 < eye * eye * 0.2):
			best_d2 = d2
			best = human.pos
	if a.is_prey():
		for other in sim.world.nearby_animals(a.pos, eye * 1.5):
			if other == a or other.dead or other.removed or not other.is_predator():
				continue
			var d2 := a.pos.distance_squared_to(other.pos)
			if d2 < eye * eye * 2.25 and (best == Vector2.INF or d2 < best_d2):
				best_d2 = d2
				best = other.pos
	return best

static func nearest_human(world: WorldState, from: Vector2, radius: float) -> Human:
	var best: Human = null
	var best_d2 := radius * radius
	for human in world.people:
		var d2 := from.distance_squared_to(human.pos)
		if d2 < best_d2:
			best_d2 = d2
			best = human
	return best

static func nearest_prey(world: WorldState, from: Vector2, radius: float) -> Animal:
	var best: Animal = null
	var best_d2 := radius * radius
	for other in world.nearby_animals(from, radius):
		if other.dead or other.removed or not other.is_prey():
			continue
		var d2 := from.distance_squared_to(other.pos)
		if d2 < best_d2:
			best_d2 = d2
			best = other
	return best

static func nearest_carcass(world: WorldState, from: Vector2, radius: float) -> Animal:
	var best: Animal = null
	var best_d2 := radius * radius
	for other in world.nearby_animals(from, radius):
		if not other.is_carcass():
			continue
		var d2 := from.distance_squared_to(other.pos)
		if d2 < best_d2:
			best_d2 = d2
			best = other
	return best

static func animal_by_id(world: WorldState, animal_id: int) -> Animal:
	if world.animal_index.active:
		return world.animal_index.lookup(animal_id)
	for a in world.animals:
		if a.id == animal_id:
			return a
	return null

# Конец дня: старение, потомство весной, порча туш.
static func daily(sim: Simulation, season: int) -> void:
	var world := sim.world
	var rng := sim.rng
	var land := sim.land
	for a in world.animals:
		if a.removed:
			continue
		if a.dead:
			a.carcass *= 0.82
			if a.carcass <= 0.05:
				a.removed = true
				sim.journal.add(sim.time.tick, &"carcass_gone", {species = a.species, cause = a.death_cause}, a.id)
			continue
		a.age_days += 1
		a.breed_cooldown = maxi(0, a.breed_cooldown - 1)
		if a.age_days >= int(a.stat("max_age")) and rng.randf() < 0.02:
			a.die("old")
	if world.animals.any(func(x: Animal) -> bool: return x.removed):
		world.animals = world.animals.filter(func(x: Animal) -> bool: return not x.removed)
	if season != 0:
		return
	# Весна: взрослые пары неподалёку дают потомство, если земля ещё держит вид.
	var alive_counts := {}
	for a in world.animals:
		if not a.dead and not a.removed:
			alive_counts[a.species] = int(alive_counts.get(a.species, 0)) + 1
	var newborns: Array[Animal] = []
	for a in world.animals:
		if not a.is_adult() or a.breed_cooldown > 0:
			continue
		var cap := int(a.stat("cap") * sim.environment.game(season))
		if int(alive_counts.get(a.species, 0)) >= cap:
			continue
		var partner: Animal = null
		var best_d := 26.0
		for b in world.animals:
			if b == a or not b.is_adult() or b.breed_cooldown > 0 or b.species != a.species:
				continue
			var d := a.pos.distance_to(b.pos)
			if d < best_d:
				best_d = d
				partner = b
		if partner == null:
			continue
		var baby := Animal.new()
		baby.id = world.next_animal_id
		world.next_animal_id += 1
		baby.species = a.species
		baby.pos = land.free_spot_near(a.pos + Vector2(2.5, 1.5))
		baby.prev_pos = baby.pos
		baby.anchor = a.anchor
		baby.herd = a.herd
		baby.health = a.stat("hp")
		baby.age_days = 0
		baby.hunger = 85.0
		baby.state = "graze"
		baby.state_left = 30
		baby.cache_stats()
		newborns.append(baby)
		a.breed_cooldown = 25 + rng.randi_range(0, 20)
		partner.breed_cooldown = a.breed_cooldown
		alive_counts[a.species] = int(alive_counts[a.species]) + 1
		sim.journal.add(sim.time.tick, &"animal_born", {species = a.species, mother_id = float(a.id)}, a.id)
	world.animals.append_array(newborns)
