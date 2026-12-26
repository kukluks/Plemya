class_name HumanActions extends RefCounted
# Исполнение выбранного дела: дойти до места и делать, пока не получится
# или пока дело не кончится само.
# Все дела живут тут одним списком. Чтобы добавить новое дело позже,
# нужно дописать строку в DURATIONS и случай в work() — и больше ничего.

const InteractionRules = preload("res://simulation/people/components/interaction_rules.gd")
const Balance = preload("res://simulation/balance.gd")

const FOOD_VALUES := {
	"meat": 40.0,
	"dry_meat": 52.0
}

const FOOD_BITE := 0.125
const FOOD_SATISFIED := 88.0

static func eat_inventory(h: Human) -> void:
	var item: String = h.action_target.item_id

	if not FOOD_VALUES.has(item):
		h.cancel_action()
		return

	var taken: float = h.inventory.take_item(item, FOOD_BITE)

	if taken <= 0.0:
		h.cancel_action()
		return

	h.add_need("food", taken * float(FOOD_VALUES[item]))

	if h.food >= FOOD_SATISFIED or h.inventory.amount_of(item) <= 0.01:
		h.finish_action(true)

const HUNT_RADIUS := Balance.HUNT_RADIUS

static func valid_prey(
	animal: Animal,
	land: Land,
	origin: Vector2
) -> bool:
	if animal.dead or animal.removed:
		return false

	if not animal.is_prey() or animal.growth() < Balance.PREY_MIN_GROWTH:
		return false

	if origin.distance_squared_to(animal.pos) >= HUNT_RADIUS * HUNT_RADIUS:
		return false

	return ActionChoice.same_bank(land, origin, animal.pos)

static func allowed_prey(
	world: WorldState,
	land: Land,
	origin: Vector2
) -> Animal:
	var best: Animal = null
	var best_distance := HUNT_RADIUS * HUNT_RADIUS

	for animal in world.animals:
		if not valid_prey(animal, land, origin):
			continue

		var distance := origin.distance_squared_to(animal.pos)

		if distance < best_distance:
			best = animal
			best_distance = distance

	return best

# One nearest eligible representative per species.
static func prey_options(
	world: WorldState,
	land: Land,
	origin: Vector2
) -> Array[Animal]:
	var nearest := {}
	var distances := {}

	for animal in world.animals:
		if not valid_prey(animal, land, origin):
			continue

		var species := str(animal.species)
		var distance := origin.distance_squared_to(animal.pos)
		var previous := float(distances.get(species, INF))

		if distance > previous:
			continue

		if distance == previous and nearest.has(species):
			var other: Animal = nearest[species]
			if other.id <= animal.id:
				continue

		nearest[species] = animal
		distances[species] = distance

	var result: Array[Animal] = []
	var keys := nearest.keys()
	keys.sort()

	for species in keys:
		result.append(nearest[species])

	return result

static func can_dry(h: Human, world: WorldState, index: int) -> bool:
	if index < 0 or not world.fire_levels.has(index):
		return false
	if h.meat <= Balance.MEAT_MIN or h.dry_meat >= Balance.DRY_MEAT_CAP:
		return false
	return world.fire_at(index) > Balance.FIRE_FOR_DRY

const DURATIONS := {"drink": 3, "eat": 4, "warm": 14, "rest": 32, "butcher": 14, "fish": 18, "gather": 10, "fuel": 6, "dry": 16}   # сколько тиков делается дело

static func duration_of(act: String) -> int:
	return int(DURATIONS.get(act, 0))

# Намерение игрока исполняется тем же путём, что и собственное решение человека.
static func start_forced(h: Human, intent: Dictionary, land: Land, world: WorldState, rng: RandomNumberGenerator, season := 0) -> bool:
	var who := str(intent.get("source", "player"))
	match str(intent.get("verb", "")):
		"drink", "eat", "warm":
			var need: String = {"drink": "thirst", "eat": "food", "warm": "warmth"}[str(intent.verb)]
			var reach := land.reachable_from(h.pos, [need], world.thing_amounts, -1, 130, season, world.acorn_amounts)
			var cand := ActionChoice.make_candidate(h, reach, str(intent.verb), need, land, world, true)
			if cand.is_empty():
				return false
			start_candidate(h, cand, reach, land, who, "так сказал игрок")
			return true
		"rest":
			start_candidate(h, {
				verb = "rest", need = "energy", cell = -1, thing_index = -1, target_kind = "",
				target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0,
				benefit = clampf((Balance.REST_ENERGY_TOP - h.energy) / Balance.REST_ENERGY_SPAN, Balance.REST_BENEFIT_MIN, 1.0), score = 100.0,
			}, {}, land, who, "так сказал игрок")
			return true
		"gather":
			var reach_w := land.reachable_from(h.pos, ["wood"], world.thing_amounts)
			var cand_w := ActionChoice.make_candidate(h, reach_w, "gather", "wood", land, world, true, world.thing_amounts)
			if cand_w.is_empty():
				return false
			start_candidate(h, cand_w, reach_w, land, who, "так сказал игрок")
			return true
		"fuel", "dry":
			if str(intent.verb) == "fuel" and h.wood < Balance.WOOD_FOR_FUEL_MIN:
				return false
			if str(intent.verb) == "dry" and h.meat < Balance.MEAT_FOR_DRY_MIN:
				return false
			var reach_f := land.reachable_from(h.pos, ["warmth"], world.thing_amounts)
			var cand_f := ActionChoice.make_candidate(h, reach_f, "warm", "warmth", land, world, true, world.thing_amounts)
			if cand_f.is_empty():
				return false
			if str(intent.verb) == "dry" and not can_dry(h, world, int(cand_f.thing_index)):
				return false
			cand_f.verb = str(intent.verb)
			start_candidate(h, cand_f, reach_f, land, who, "так сказал игрок")
			return true
		"hunt":
			var prey := allowed_prey(world, land, h.pos)
			if prey == null:
				return false
			start_candidate(h, {
				verb = "hunt", need = "food", cell = -1, thing_index = -1, target_kind = prey.species,
				target_pos = prey.pos, stand_pos = prey.pos, dist_m = h.pos.distance_to(prey.pos),
				benefit = Balance.HUNT_FORCED_BENEFIT, score = 100.0, animal_id = prey.id,
			}, {}, land, who, "так сказал игрок")
			return true
		"fish":
			var reach_f := land.reachable_from(h.pos, ["thirst"], world.thing_amounts)
			var found_f: Dictionary = reach_f.get("found", {})
			if not found_f.has("thirst"):
				return false
			var fish_cell := int(found_f.thirst)
			start_candidate(h, {
				verb = "fish", need = "food", cell = fish_cell, thing_index = -1, target_kind = "water",
				target_pos = reach_f.get("water_point", h.pos), stand_pos = land.cell_center(land.index_cell(fish_cell)),
				dist_m = float(land.dist_of(reach_f, fish_cell)) * Land.CELL, benefit = Balance.FISH_BENEFIT, score = 100.0,
			}, reach_f, land, who, "так сказал игрок")
			return true
		"butcher":
			var carcass := nearest_carcass(world, h.pos, Balance.FORCED_CARCASS_SEARCH)
			if carcass == null:
				return false
			if not ActionChoice.same_bank(land, h.pos, carcass.pos):
				return false
			return start_at_animal(h, carcass, "butcher", land, who, "так сказал игрок")
		"wander":
			start_wander(h, land, rng, who, "так сказал игрок")
			return true
		"go_to":
			if not intent.has("pos"):
				return false
			var at: Array = intent.pos
			var target := Vector2(ExactNumbers.decode(at[0]), ExactNumbers.decode(at[1]))
			if land.is_blocked(target):
				target = land.free_spot_near(target)
			var cell := land.cell_index(land.cell_of(target))
			var reach2 := land.reachable_from(h.pos, [], [], cell)
			var found2: Dictionary = reach2.get("found", {})
			if not found2.has("goto"):
				return false
			start_candidate(h, {
				verb = "go_to", need = "none", cell = cell, thing_index = -1, target_kind = "",
				target_pos = target, stand_pos = land.cell_center(land.index_cell(cell)),
				dist_m = float(land.dist_of(reach2, cell)) * Land.CELL, benefit = 0.0, score = 100.0,
			}, reach2, land, who, "так сказал игрок")
			return true
	return false

# Начать дело: запомнить куда идти, построить дорогу и пойти.
static func start_candidate(h: Human, cand: Dictionary, reach: Dictionary, land: Land, who: String, cause := "") -> void:
	h.verb = str(cand.get("verb", "wander"))
	h.need_name = str(cand.get("need", "none"))
	h.source = who
	h.target_kind = str(cand.get("target_kind", ""))
	h.action_target.configure(
		int(cand.get("thing_index", -1)),
		str(cand.get("item_id", "")),
		int(cand.get("animal_id", -1)),
		cand.get("target_pos", h.pos)
	)
	h.stand_pos = cand.get("stand_pos", h.pos)
	h.hurried = h.need_name != "none" and h.get_need(h.need_name) < Balance.TIRED_ENERGY
	h.path.clear()
	h.path_step = 0
	if cand.has("path"):
		for point: Vector2 in cand.path:
			h.path.append(point)
	elif int(cand.get("cell", -1)) >= 0 and reach.has("parent"):
		h.path = land.build_path(reach, int(cand.cell), h.pos)
	h.work_left = duration_of(h.verb)
	h.hunt_animal_id = h.action_target.animal_id
	h.why = cause
	h.last_choice = {
		verb = h.verb, need = h.need_name, source = who, target_kind = h.target_kind,
		score = float(cand.get("score", 0.0)), travel_m = float(cand.get("dist_m", 0.0)),
		urgency = BodyNeeds.urgency_of(h, h.need_name) if h.need_name != "none" else 0.0,
		benefit = float(cand.get("benefit", 0.0)), cause = cause,
		habit = h.verb == h.habit_verb,
		base_score = float(cand.get("base_score", 0.0)),
		personality_score = float(cand.get("personality_score", 0.0)),
		experience = float(cand.get("experience", 0.5)),
		estimated_cost = float(cand.get("estimated_cost", 0.0)),
		future_value = float(cand.get("future_value", 0.0)),
	}
	h.face_toward(h.target_pos)
	if h.verb == "hunt":
		h.phase = "seek"          # зверь убегает: дорогу каждый тик заново не ищут
		h.wait_ticks = 0
		h.strike_left = 0
		h.hunt_ticks = 0
	elif h.path.is_empty():
		if h.pos.distance_to(h.stand_pos) > Land.CELL * Balance.STAND_TOLERANCE:
			h.cancel_action()
			return
		h.action.begin_work(duration_of(h.verb))
	else:
		h.action.begin_seek(2 if h.pos.distance_to(h.stand_pos) > Balance.SEEK_NEAR_DIST else 0)

# Когда всё хорошо и никаких причин что-то делать нет, человек просто бродит рядом.
static func start_wander(h: Human, land: Land, rng: RandomNumberGenerator, who: String, cause := "") -> void:
	for attempt in 10:
		var spot := Vector2(rng.randf_range(-Human.WALK_AREA, Human.WALK_AREA), rng.randf_range(-Human.WALK_AREA, Human.WALK_AREA))
		if land.is_blocked(spot):
			continue
		if land.is_clear_line(h.pos, spot):
			start_candidate(h, {
				verb = "wander", need = "none", cell = -1, thing_index = -1, target_kind = "",
				target_pos = spot, stand_pos = spot, dist_m = h.pos.distance_to(spot),
				benefit = 0.0, score = 0.0, path = [spot],
			}, {}, land, who, cause)
			return
	h.phase = "idle"
	h.verb = "wander"
	h.need_name = "none"
	h.source = who
	h.wait_ticks = 3
	h.why = cause
	h.last_choice = {verb = "wander", need = "none", source = who, target_kind = "", score = 0.0, travel_m = 0.0, urgency = 0.0, benefit = 0.0, cause = cause, habit = false}

# Идти по дороге к месту. Больно идти быстро не получается — скорость ниже.
# Охота особая: зверь живой и убегает, поэтому целится каждый тик.
static func seek(h: Human, land: Land, world: WorldState, rng: RandomNumberGenerator) -> void:
	if h.verb == "hunt":
		hunt_seek(h, land, world, rng)
		return
	if h.wait_ticks > 0:
		h.wait_ticks -= 1
		return
	var speed := Human.RUN_STEP if h.hurried else Human.STEP
	if h.health < Balance.HURT_HEALTH:
		speed *= Balance.HURT_SPEED_MULT
	var budget := speed
	while budget > 0.0 and h.movement.is_moving():
		var point := h.path[h.path_step]
		var dist_m := h.pos.distance_to(point)
		if dist_m <= 0.001:
			h.path_step += 1
			continue
		h.face_toward(point)
		if dist_m <= budget:
			var candidate := point
			if land.is_blocked(candidate):
				h.cancel_action()
				return
			h.pos = candidate
			budget -= dist_m
			h.path_step += 1
		else:
			var candidate := h.pos.move_toward(point, budget)
			if land.is_blocked(candidate):
				h.cancel_action()
				return
			h.pos = candidate
			budget = 0.0
	if h.path_step >= h.path.size():
		arrive(h)

# Дошёл. Побродить и «пойти туда» на этом заканчиваются, остальные дела начинаются.
static func arrive(h: Human) -> void:
	h.face_toward(h.target_pos)
	if h.verb == "wander" or h.verb == "go_to":
		h.cancel_action()
		return
	h.action.begin_work(duration_of(h.verb))

# Делать дело каждый тик, пока оно не кончится или не станет незачем.
# Куст опустел — дело кончилось плохо, привычки из этого не будет.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor := 1.0, land: Land = null) -> void:
	var active_land := land if land != null else Land.get_shared()

	if h.thing_index >= 0:
		match h.verb:
			"eat":
				h.memory.observe(h.thing_index, "food", h.pos, h.age_ticks, active_land, world)
			"gather":
				h.memory.observe(h.thing_index, "wood", h.pos, h.age_ticks, active_land, world)
			"fuel", "warm", "dry":
				h.memory.observe(h.thing_index, "fire", h.pos, h.age_ticks, active_land, world)

	if not InteractionRules.can_work(h, world, active_land):
		h.cancel_action()
		return
	match h.verb:
		"drink":
			h.add_need("thirst", 25.0)
			h.work_left -= 1
		"eat":
			if h.action_target.is_inventory():
				eat_inventory(h)
				return
			if h.thing_index < 0:
				h.cancel_action()
				return
			var resource_land := active_land
			var taken := world.take_food(resource_land, h.thing_index, 0.25)
			h.memory.observe(h.thing_index, "food", h.pos, h.age_ticks, active_land, world)
			if taken <= 0.0:
				h.cancel_action()
				return
			h.add_need("food", taken * 50.0)
			h.work_left -= 1
		"butcher":
			# Разделка: от туши в запас, сколько унести можно (4 рациона).
			var carcass := AnimalWorld.animal_by_id(world, h.hunt_animal_id)
			if carcass == null or not carcass.is_carcass() or h.meat >= Balance.MEAT_FOR_BUTCHER:
				h.finish_action(carcass != null and h.meat > 0.0)
				return
			var cut := minf(Balance.BUTCHER_BITE, minf(carcass.carcass, Balance.MEAT_FOR_BUTCHER - h.meat))
			carcass.carcass -= cut
			h.meat += cut
			h.work_left -= 1
			if h.work_left <= 0:
				h.finish_action(true)
				return
		"fish":
			# Ловля у берега: сидеть и ждать рыбу, смотря по сезону.
			if rng.randf() < Balance.FISH_BASE_CHANCE * fish_factor:
				h.add_need("food", Balance.FISH_CAUGHT_FOOD)
				h.fish_caught = true
			h.work_left -= 1
			if h.work_left <= 0:
				h.finish_action(h.fish_caught)
				return
		"warm":
			h.work_left -= 1
			if h.warmth >= 85.0:
				h.finish_action(true)
				return
		"rest":
			var rest_gain := 8.0 if land != null and land.from_hut(h.pos) < 4.5 else 5.5
			h.add_need("energy", rest_gain)   # в хижине отдых крепче
			h.work_left -= 1
			if h.energy >= 85.0:
				h.finish_action(true)
				return
		"gather":
			# Дрова у дерева: ломать сухие ветки, пока охапка не полная.
			if h.wood >= Balance.WOOD_TARGET:
				h.finish_action(true)
				return
			if h.thing_index < 0:
				h.finish_action(h.wood >= 1.0)
				return
			var got := world.spend_amount(h.thing_index, minf(Balance.GATHER_WOOD_BITE, Balance.WOOD_TARGET - h.wood))
			h.memory.observe(h.thing_index, "wood", h.pos, h.age_ticks, active_land, world)
			if got <= 0.0:
				h.finish_action(h.wood >= 1.0)
				return
			h.wood = minf(Balance.WOOD_TARGET, h.wood + got)
			h.work_left -= 1
			if h.work_left <= 0:
				h.finish_action(true)
				return
		"fuel":
			# Подложить дрова в костёр: одна порция сильно поднимает огонь.
			if h.thing_index < 0 or h.wood <= 0.0 or world.fire_at(h.thing_index) >= Balance.FIRE_FULL:
				h.finish_action(h.thing_index >= 0 and world.fire_at(h.thing_index) > Balance.FIRE_FOR_DRY)
				return
			var burn := minf(Balance.FIRE_FUEL_BURN, h.wood)
			h.wood -= burn
			world.add_fire(h.thing_index, burn * Balance.FIRE_FUEL_HEAT)
			h.work_left -= 1
			if h.work_left <= 0:
				h.finish_action(true)
				return
		"dry":
			# Сушка у костра: две порции свежего дают одну сухую, зато хранится долго.
			if h.meat <= Balance.MEAT_MIN or h.dry_meat >= Balance.DRY_MEAT_CAP:
				h.finish_action(true)
				return
			var piece := minf(Balance.DRY_BITE, minf(h.meat, (Balance.DRY_MEAT_CAP - h.dry_meat) * 2.0))
			h.meat -= piece
			h.dry_meat = minf(Balance.DRY_MEAT_CAP, h.dry_meat + piece * Balance.DRY_MEAT_LOSS)
			h.work_left -= 1
			if h.work_left <= 0:
				h.finish_action(true)
				return
		_:
			h.work_left -= 1
	if h.work_left <= 0:
		h.finish_action(true)

# Ближайшая взрослая добыча в радиусе. Волка человек не трогает.
static func nearest_prey(world: WorldState, from: Vector2, radius: float) -> Animal:
	var best: Animal = null
	var best_d := radius
	for a in world.animals:
		if a.dead or a.removed or not a.is_prey() or a.growth() < 0.6:
			continue
		var d := from.distance_to(a.pos)
		if d < best_d:
			best_d = d
			best = a
	return best

static func nearest_carcass(world: WorldState, from: Vector2, radius: float) -> Animal:
	return AnimalWorld.nearest_carcass(world, from, radius)

# Пойти разделывать конкретную тушу: встать рядом и построить дорогу.
static func start_at_animal(h: Human, animal: Animal, act: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	var stand := animal.pos
	if h.pos.distance_to(animal.pos) > 0.5:
		stand = animal.pos + (h.pos - animal.pos).normalized() * 1.5
	if land.is_blocked(stand):
		stand = land.free_spot_near(stand)
	var cell := land.cell_index(land.cell_of(stand))
	var reach := land.reachable_from(h.pos, [], [], cell)
	var found: Dictionary = reach.get("found", {})
	if not found.has("goto"):
		return false   # до цели не дойти (например, она через реку): вызывающий выберет другое дело
	start_candidate(h, {
		verb = act, need = "food", cell = cell, thing_index = -1, target_kind = animal.species,
		target_pos = animal.pos, stand_pos = stand,
		dist_m = float(land.dist_of(reach, cell)) * Land.CELL, benefit = benefit, score = score, animal_id = animal.id,
	}, reach, land, who, cause)
	return true

# Погоня за зверем: бежать за ним, обходя деревья, и бить, когда догонит.
# Зверь устаёт от долгого бегства (см. animals.gd) — поэтому догнать можно.
# Кабан опасен: может ударить в ответ.
static func hunt_seek(h: Human, land: Land, world: WorldState, rng: RandomNumberGenerator) -> void:
	var prey := AnimalWorld.animal_by_id(world, h.hunt_animal_id)
	if prey == null or prey.dead or prey.removed:
		h.cancel_action()   # зверь умер сам, ушёл волк или туша пропала
		return
	h.hunt_ticks += 1
	h.strike_left = maxi(0, h.strike_left - 1)
	var dist := h.pos.distance_to(prey.pos)
	if h.hunt_ticks > Balance.HUNT_MAX_TICKS or dist > Balance.HUNT_MAX_DIST:
		h.why = "не догнал: зверь ушёл"
		h.cancel_action()
		return
	h.hurried = true
	if dist < Balance.HUNT_STRIKE_DIST:
		h.face_toward(prey.pos)
		if h.strike_left <= 0:
			h.strike_left = Balance.STRIKE_COOLDOWN
			strike(h, prey, rng)
			if prey.dead:
				h.why = "догнал и забил зверя"
				h.finish_action(true)
		return
	var speed := Human.RUN_STEP * (Balance.HURT_SPEED_MULT if h.health < Balance.HURT_HEALTH else 1.0)
	var dir := (prey.pos - h.pos).normalized()
	for ang: float in [0.0, 0.55, -0.55, 1.05, -1.05, 1.7, -1.7]:
		var next := h.pos + dir.rotated(ang) * speed
		if not land.is_blocked(next):
			h.pos = next
			h.face_toward(next)
			return

static func strike(h: Human, prey: Animal, rng: RandomNumberGenerator) -> void:
	var chance := Balance.STRIKE_CHANCE_BASE
	if prey.species == "rabbit":
		chance = Balance.STRIKE_CHANCE_RABBIT
	elif prey.species == "boar":
		chance = Balance.STRIKE_CHANCE_BOAR
	if rng.randf() >= chance:
		return
	prey.health -= 1.0
	if prey.health <= 0.0:
		prey.die("human")
	elif prey.species == "boar" and rng.randf() < Balance.BOAR_HIT_BACK_CHANCE:
		h.health = maxf(1.0, h.health - rng.randf_range(Balance.BOAR_HIT_DAMAGE_MIN, Balance.BOAR_HIT_DAMAGE_MAX))
		h.why = "кабан ударил в ответ"

# Пойти в точку и делать там дело (отдых в хижине): дорогу строим сейчас.
static func start_at_point(h: Human, stand: Vector2, target: Vector2, act: String, need: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	if land.is_blocked(stand):
		stand = land.free_spot_near(stand)
	var cell := land.cell_index(land.cell_of(stand))
	var reach := land.reachable_from(h.pos, [], [], cell)
	var found: Dictionary = reach.get("found", {})
	if not found.has("goto"):
		return false
	start_candidate(h, {
		verb = act, need = need, cell = cell, thing_index = -1, target_kind = "",
		target_pos = target, stand_pos = stand,
		dist_m = float(land.dist_of(reach, cell)) * Land.CELL, benefit = benefit, score = score,
	}, reach, land, who, cause)
	return true
