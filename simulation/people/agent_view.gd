extends RefCounted
# View of the world through a human's eyes. Human knows about animals,
# carcasses and fires only if it has actually seen them.

const Balance = preload("res://simulation/balance.gd")
const Memory = preload("res://simulation/people/components/human_memory.gd")

var human
var world
var land

func _init(h, w, l) -> void:
	human = h
	world = w
	land = l

func observe_surroundings() -> void:
	var origin: Vector2 = human.pos
	var tick: int = human.age_ticks
	var sight_sq: float = Balance.HUNT_RADIUS * Balance.HUNT_RADIUS
	for a in world.animals:
		if a.removed:
			continue
		if origin.distance_squared_to(a.pos) > sight_sq:
			continue
		if a.is_carcass():
			human.memory.remember_carcass(a.id, tick)
		elif not a.dead:
			human.memory.remember_animal(a.id, tick)

func known_prey() -> Array:
	var known: Array = human.memory.known_animal_ids(human.age_ticks)
	if known.is_empty():
		return []
	var known_set: Dictionary = {}
	for id in known:
		known_set[int(id)] = true
	var nearest: Dictionary = {}
	var distances: Dictionary = {}
	var radius_sq: float = Balance.HUNT_RADIUS * Balance.HUNT_RADIUS
	for a in world.animals:
		if not known_set.has(a.id):
			continue
		if a.dead or a.removed or not a.is_prey():
			continue
		if a.growth() < Balance.PREY_MIN_GROWTH:
			continue
		var d: float = human.pos.distance_squared_to(a.pos)
		if d >= radius_sq:
			continue
		if not _same_bank(land, human.pos, a.pos):
			continue
		var species := str(a.species)
		if d < float(distances.get(species, INF)):
			nearest[species] = a
			distances[species] = d
	var result: Array = []
	var keys := nearest.keys()
	keys.sort()
	for s in keys:
		result.append(nearest[s])
	return result

func known_carcass(radius: float) -> Animal:
	var known: Array = human.memory.known_carcass_ids(human.age_ticks)
	if known.is_empty():
		return null
	var known_set: Dictionary = {}
	for id in known:
		known_set[int(id)] = true
	var best = null
	var best_d: float = radius
	for a in world.animals:
		if not known_set.has(a.id):
			continue
		if not a.is_carcass():
			continue
		var d: float = human.pos.distance_to(a.pos)
		if d < best_d:
			best_d = d
			best = a
	return best

func animal_by_id(id: int) -> Animal:
	return AnimalWorld.animal_by_id(world, id)

func known_fire_at(index: int) -> float:
	return human.memory.observe(index, "fire", human.pos, human.age_ticks, land, world)

func nearby_people(center: Vector2, radius: float) -> Array:
	var result: Array = []
	for other in world.people:
		if other.id == human.id:
			continue
		if other.pos.distance_to(center) < radius:
			result.append(other)
	return result

static func _same_bank(l: Land, a: Vector2, b: Vector2) -> bool:
	return signf(a.x - l.river_x(a.y)) == signf(b.x - l.river_x(b.y))