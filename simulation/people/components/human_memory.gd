extends RefCounted

const SIGHT := 40.0
const SIGHT_SQ := SIGHT * SIGHT
const CAPACITY := 128
const LIFETIME := WorldTime.TICKS_PER_DAY * 3

var facts: Dictionary = {}

func remember(key: String, amount: float, tick: int) -> void:
	if key.is_empty() or not is_finite(amount):
		return

	if not facts.has(key) and facts.size() >= CAPACITY:
		var oldest := ""
		var oldest_tick := 9223372036854775807

		for k in facts:
			var t := int(facts[k][1])
			if t < oldest_tick or (t == oldest_tick and str(k) < oldest):
				oldest = str(k)
				oldest_tick = t

		facts.erase(oldest)

	facts[key] = [maxf(0.0, amount), tick]

func recall(key: String, tick: int, fallback: float = -1.0) -> float:
	if not facts.has(key):
		return fallback

	var entry: Array = facts[key]
	var age := tick - int(entry[1])

	if age < 0 or age >= LIFETIME:
		return fallback

	return float(entry[0])

func confidence(key: String, tick: int) -> float:
	if not facts.has(key):
		return 0.0

	var age := tick - int(facts[key][1])

	if age < 0:
		return 0.0

	return clampf(1.0 - float(age) / LIFETIME, 0.0, 1.0)

func observe(
	index: int,
	need: String,
	origin: Vector2,
	tick: int,
	land: Land,
	world: WorldState
) -> float:
	if index < 0 or index >= land.things.size():
		return 0.0

	var thing := land.things[index]
	var key := need + ":" + str(index)

	if origin.distance_squared_to(thing.pos) <= SIGHT_SQ:
		var actual := 0.0

		match need:
			"food":
				actual = world.food_at(land, index)
			"wood":
				actual = world.amount_at(index, 0.0)
			"fire":
				actual = world.fire_at(index)
			_:
				return 0.0

		remember(key, actual, tick)
		return actual

	var expected := 1.0

	match need:
		"wood":
			expected = minf(2.0, float(thing.amount))
		"fire":
			expected = 0.5

	return recall(key, tick, expected)

func to_dict() -> Dictionary:
	var result := {}
	var keys := facts.keys()
	keys.sort()

	for key in keys:
		var entry: Array = facts[key]
		result[key] = [
			ExactNumbers.encode(float(entry[0])),
			int(entry[1])
		]

	return result

func load_dict(data: Dictionary) -> void:
	facts.clear()

	for key in data:
		var entry = data[key]

		if entry is Array and entry.size() == 2:
			remember(
				str(key),
				ExactNumbers.decode(entry[0]),
				int(entry[1])
			)
func remember_animal(id: int, tick: int) -> void:
	if id < 0:
		return
	remember("animal:" + str(id), 1.0, tick)

func remember_carcass(id: int, tick: int) -> void:
	if id < 0:
		return
	remember("carcass:" + str(id), 1.0, tick)

func known_animal_ids(tick: int) -> Array:
	var result: Array = []
	for key in facts:
		var k := str(key)
		if not k.begins_with("animal:"):
			continue
		var age := tick - int(facts[key][1])
		if age < 0 or age >= LIFETIME:
			continue
		result.append(int(k.substr(7)))
	return result

func known_carcass_ids(tick: int) -> Array:
	var result: Array = []
	for key in facts:
		var k := str(key)
		if not k.begins_with("carcass:"):
			continue
		var age := tick - int(facts[key][1])
		if age < 0 or age >= LIFETIME:
			continue
		result.append(int(k.substr(8)))
	return result