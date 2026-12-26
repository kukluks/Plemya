@tool
class_name MapGrid extends RefCounted
# Клетки проходимости: где вода, куда нельзя ступить и откуда удобно
# пользоваться предметом. Сама дорога ищется в pathfinder.gd.

const CELL := 2.0                # клетка проходимости
const CELLS := 1000            # 2000 м / клетка 2 м

var blocked := PackedByteArray() # 1 = сюда нельзя ступить
var water := PackedByteArray()   # 1 = в клетке вода
var stands_by_need: Dictionary = {"food": {}, "warmth": {}, "thirst": {}, "wood": {}}

var terrain: Terrain
var things: Array[WorldThing]

func _init(p_terrain: Terrain, all_things: Array[WorldThing]) -> void:
	terrain = p_terrain
	things = all_things
	mark_blocked()
	build_stands()

# --- Клетки ---

func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2(Terrain.HALF, Terrain.HALF)) / CELL).floor())

func cell_index(cell: Vector2i) -> int:
	return cell.y * CELLS + cell.x

func index_cell(idx: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(idx % CELLS, idx / CELLS)

func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL - Vector2(Terrain.HALF, Terrain.HALF)

func cell_near_water(cell: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var near := cell + Vector2i(dx, dy)
			if near.x >= 0 and near.y >= 0 and near.x < CELLS and near.y < CELLS and water[cell_index(near)] == 1:
				return true
	return false

# --- Куда можно ступить ---

func is_blocked(p: Vector2) -> bool:
	var c := cell_of(p)
	if c.x < 0 or c.y < 0 or c.x >= CELLS or c.y >= CELLS:
		return true
	return blocked[c.y * CELLS + c.x] == 1

func free_spot_near(p: Vector2) -> Vector2:
	for ring in range(1, 40):
		for i in 16:
			var spot := p + Vector2.from_angle(TAU * i / 16.0) * ring
			if not is_blocked(spot):
				return spot
	return p

# Можно ли пройти по прямой.
func is_clear_line(from: Vector2, to: Vector2) -> bool:
	var length := from.distance_to(to)
	var walked := 0.0
	while walked < length:       # проверка каждые 25 см
		walked = minf(walked + 0.25, length)
		if is_blocked(from.move_toward(to, walked)):
			return false
	return true

func mark_blocked() -> void:
	blocked.resize(CELLS * CELLS)
	water.resize(CELLS * CELLS)
	for y in CELLS:
		for x in CELLS:
			var center := cell_center(Vector2i(x, y))
			var wet := terrain.is_water(center)
			blocked[y * CELLS + x] = 1 if wet else 0
			water[y * CELLS + x] = 1 if wet else 0
	for thing in things:
		if thing.by_hand and thing.radius > 0.0:
			block_circle(thing.pos, thing.radius)
		elif not thing.by_hand and thing.kind != "reed":
			block_cell(cell_of(thing.pos))

func block_circle(p: Vector2, radius: float) -> void:
	block_cell(cell_of(p))
	var low := cell_of(p - Vector2(radius, radius))
	var high := cell_of(p + Vector2(radius, radius))
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var center := cell_center(Vector2i(x, y))
			if center.distance_to(p) <= radius:
				block_cell(Vector2i(x, y))

func block_cell(c: Vector2i) -> void:
	if c.x >= 0 and c.y >= 0 and c.x < CELLS and c.y < CELLS:
		blocked[c.y * CELLS + c.x] = 1

# Клетки, откуда удобно пользоваться предметом, сгруппированы по нуждам человека.
func build_stands() -> void:
	stands_by_need = {"food": {}, "warmth": {}, "thirst": {}, "wood": {}}
	for index in things.size():
		var thing := things[index]
		var categories: Array[String] = []
		if float(thing.props.get("food", 0.0)) > 0.0:
			categories.append("food")
		if float(thing.props.get("heat", 0.0)) > 0.0:
			categories.append("warmth")
		if float(thing.props.get("water", 0.0)) > 0.0:
			categories.append("thirst")
		if float(thing.props.get("wood", 0.0)) > 0.0:
			categories.append("wood")
		var reach_m := float(thing.props.get("reach", 2.2))
		for category in categories:
			var stands: Dictionary = stands_by_need[category]
			var low := cell_of(thing.pos - Vector2(reach_m + 2.0, reach_m + 2.0))
			var high := cell_of(thing.pos + Vector2(reach_m + 2.0, reach_m + 2.0))
			for y in range(low.y, high.y + 1):
				for x in range(low.x, high.x + 1):
					var cell := Vector2i(x, y)
					if cell.x < 0 or cell.y < 0 or cell.x >= CELLS or cell.y >= CELLS:
						continue
					var idx := cell_index(cell)
					if blocked[idx] == 1:
						continue
					var dist_m := cell_center(cell).distance_to(thing.pos)
					if dist_m < 0.9 or dist_m > reach_m:
						continue
					if not stands.has(idx):
						stands[idx] = index
