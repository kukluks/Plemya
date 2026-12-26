class_name WorldState extends RefCounted
# Всё, что существует прямо сейчас. Пока это люди и запасы в предметах карты.
# Карта Land общая и не меняется, поэтому нынешнее количество ягод лежит здесь.

var people: Array[Human] = []
var animals: Array[Animal] = []        # живые звери и туши
const AnimalSpatialIndex = preload("res://simulation/world/spatial/animal_spatial_index.gd")

# Derived runtime data. Not part of the save format.
var animal_index := AnimalSpatialIndex.new()

func nearby_animals(origin: Vector2, radius: float) -> Array[Animal]:
	if animal_index.active:
		return animal_index.query(origin, radius)

	return animals

var next_animal_id := 1
var thing_amounts: Array[float] = []   # нынешнее количество по номеру предмета в Land
var fire_levels := {}                    # номер костра -> насколько горит (0 погас, 1 пылает)
var fire_was_out := {}                   # номер костра -> был ли погашен (для журнала, не сохраняется)

# Acorn stock is independent from wood.
# Missing entry means a full seasonal harvest.
const ACORN_CAPACITY := 2.5

var acorn_amounts: Dictionary = {}

func acorns_at(index: int) -> float:
	if index < 0 or index >= thing_amounts.size():
		return 0.0
	return clampf(
		float(acorn_amounts.get(index, ACORN_CAPACITY)),
		0.0,
		ACORN_CAPACITY
	)

func food_at(land: Land, index: int) -> float:
	if index < 0 or index >= land.things.size():
		return 0.0
	var thing := land.things[index]
	if thing.kind == "oak":
		return acorns_at(index)
	if float(thing.props.get("food", 0.0)) <= 0.0:
		return 0.0
	return amount_at(index, 0.0)

func take_food(land: Land, index: int, wanted: float) -> float:
	if not is_finite(wanted) or wanted <= 0.0:
		return 0.0
	if index < 0 or index >= land.things.size():
		return 0.0
	if index >= thing_amounts.size():
		return 0.0
	var available := food_at(land, index)
	if available <= 0.0:
		return 0.0
	var taken := minf(wanted, available)
	if land.things[index].kind == "oak":
		acorn_amounts[index] = available - taken
		return taken
	return spend_amount(index, taken)

func refresh_acorns() -> void:
	acorn_amounts.clear()

func save_acorns() -> Array:
	var result: Array = []
	var keys := acorn_amounts.keys()
	keys.sort()
	for index in keys:
		result.append([
			index,
			ExactNumbers.encode(float(acorn_amounts[index]))
		])
	return result

func load_acorns(data: Array) -> void:
	acorn_amounts.clear()
	for entry in data:
		if not entry is Array:
			continue
		if entry.size() != 2:
			continue
		var index := int(entry[0])
		if index < 0 or index >= thing_amounts.size():
			continue
		var amount := ExactNumbers.decode(entry[1])
		if is_finite(amount):
			acorn_amounts[index] = clampf(
				amount,
				0.0,
				ACORN_CAPACITY
			)

func ensure_amounts(land: Land) -> void:
	# Дополняем только отсутствующие записи. Ноль здесь значит «предмет пуст»,
	# а не «записи не было», поэтому готовые количества не трогаем.
	for i in range(thing_amounts.size(), land.things.size()):
		thing_amounts.append(land.things[i].amount)
	if thing_amounts.size() > land.things.size():
		thing_amounts.resize(land.things.size())

# У каждого костра в мире свой огонь: карта общая, а горит он по-разному.
func ensure_fires(land: Land) -> void:
	for i in land.fire_indices:
		if not fire_levels.has(i):
			fire_levels[i] = 1.0
		if not fire_was_out.has(i):
			fire_was_out[i] = fire_at(i) <= 0.0

func fire_at(index: int) -> float:
	return float(fire_levels.get(index, 1.0))

func add_fire(index: int, delta: float) -> void:
	fire_levels[index] = clampf(fire_at(index) + delta, 0.0, 1.0)

func amount_at(index: int, fallback: float) -> float:
	if index < 0 or index >= thing_amounts.size():
		return fallback
	return thing_amounts[index]

# Забирает из предмета сколько есть. Возвращает, сколько удалось взять.
func spend_amount(index: int, wanted: float) -> float:
	if index < 0 or index >= thing_amounts.size() or wanted <= 0.0:
		return 0.0
	var taken := minf(wanted, thing_amounts[index])
	thing_amounts[index] -= taken
	return taken

func to_dict() -> Dictionary:
	var fires: Array = []
	for idx in fire_levels.keys():
		fires.append([idx, ExactNumbers.encode(float(fire_levels[idx]))])
	return {
		people = people.map(func(h: Human) -> Dictionary: return h.to_dict()),
		animals = animals.map(func(a: Animal) -> Dictionary: return a.to_dict()),
		next_animal_id = next_animal_id,
		fire_levels = fires,
		acorn_amounts = save_acorns(),
		thing_amounts = thing_amounts.map(func(v: float) -> PackedByteArray: return ExactNumbers.encode(v)),
	}

static func from_dict(data: Dictionary) -> WorldState:
	var world := WorldState.new()
	for item: Dictionary in data.people:
		world.people.append(Human.from_dict(item))
	for item: Dictionary in data.get("animals", []):
		world.animals.append(Animal.from_dict(item))
	world.next_animal_id = int(data.get("next_animal_id", world.animals.size() + 1))
	for pair: Array in data.get("fire_levels", []):
		world.fire_levels[int(pair[0])] = ExactNumbers.decode(pair[1], 1.0)
	for value in data.get("thing_amounts", []):
		world.thing_amounts.append(ExactNumbers.decode(value))
	world.load_acorns(data.get("acorn_amounts", []))
	return world
