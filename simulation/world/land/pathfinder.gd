@tool
class_name MapPathfinder extends RefCounted
# Поиск дороги по клеткам карты: от человека наружу к ближайшему месту
# под нужду (вода, еда, тепло) или к заданной клетке.
#
# Карта теперь 2000x2000 м (миллион клеток), поэтому тут не выделяют
# два огромных массива на каждый поиск. Вместо этого у клетки хранится
# номер поиска («штамп»), который её видел, и тот же поиск узнаёт:
# штамп мой — клетка посещена в этом поиске. Память одна на все поиски,
# а путь по parent строить надо сразу, до следующего поиска.

const SimProfiler = preload("res://simulation/diagnostics/simulation_profiler.gd")

var grid: MapGrid

# Shared working memory, valid for one search at a time.
var search_queue := PackedInt32Array()
var water_cache := PackedByteArray()

const NEED_FOOD := 1
const NEED_WARMTH := 2
const NEED_THIRST := 4
const NEED_WOOD := 8
const NEED_TARGET := 16
const NEED_UNKNOWN := 32

func request_mask(wanted: Array[String], extra_cell: int) -> int:
	var mask := NEED_TARGET if extra_cell >= 0 else 0

	for category in wanted:
		match category:
			"food":
				mask |= NEED_FOOD
			"warmth":
				mask |= NEED_WARMTH
			"thirst":
				mask |= NEED_THIRST
			"wood":
				mask |= NEED_WOOD
			"goto":
				mask |= NEED_TARGET
			_:
				mask |= NEED_UNKNOWN

	return mask

func near_water_cached(idx: int) -> bool:
	var cached_value := water_cache[idx]

	if cached_value == 0:
		cached_value = 2 if grid.cell_near_water(grid.index_cell(idx)) else 1
		water_cache[idx] = cached_value

	return cached_value == 2

func water_position(idx: int) -> Vector2:
	var cell := grid.index_cell(idx)

	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var near := cell + Vector2i(dx, dy)

			if near.x < 0 or near.y < 0:
				continue

			if near.x >= MapGrid.CELLS or near.y >= MapGrid.CELLS:
				continue

			if grid.water[grid.cell_index(near)] == 1:
				return grid.cell_center(near)

	return Vector2.ZERO

var seen_stamp := PackedInt32Array()   # каким поиском клетка посещена
var dist_val := PackedInt32Array()     # шагов от старта в том поиске
var parent_arr := PackedInt32Array()   # откуда пришли в том поиске
var stamp := 0

func _init(p_grid: MapGrid) -> void:
	grid = p_grid
	var cells := MapGrid.CELLS * MapGrid.CELLS
	seen_stamp.resize(cells)
	dist_val.resize(cells)
	parent_arr.resize(cells)
	search_queue.resize(cells)
	water_cache.resize(cells)

# Сколько шагов до клетки в сохранённом поиске. -1 = поиск туда не дошёл.
func dist_of(reach: Dictionary, cell: int) -> int:
	if cell < 0 or cell >= seen_stamp.size():
		return -1
	if int(reach.get("stamp", 0)) != stamp:
		return -1
	if seen_stamp[cell] != stamp:
		return -1
	return dist_val[cell]

# Останавливается, как только найдёт ближайшее достижимое место для каждой
# запрошенной нужды. amounts — нынешнее количество в предметах мира
# (пустой куст пропускаем).
func reachable_from(start_pos: Vector2, wanted: Array[String] = [], amounts: Array = [], extra_cell := -1, max_steps := 220, season := 0, acorns: Dictionary = {}, perception: Callable = Callable()) -> Dictionary:
	var profile_started := 0
	if SimProfiler.enabled:
		profile_started = Time.get_ticks_usec()

	stamp += 1
	if stamp > 1000000000:
		seen_stamp.fill(0)
		stamp = 1
	var start_at := grid.free_spot_near(start_pos) if grid.is_blocked(start_pos) else start_pos
	var start_idx := grid.cell_index(grid.cell_of(start_at))
	seen_stamp[start_idx] = stamp
	dist_val[start_idx] = 0
	parent_arr[start_idx] = start_idx
	search_queue[0] = start_idx

	var head := 0
	var tail := 1
	var found: Dictionary = {}
	var water_point := Vector2.ZERO
	var pending := request_mask(wanted, extra_cell)

	var food: Dictionary = grid.stands_by_need.get("food", {})
	var warmth: Dictionary = grid.stands_by_need.get("warmth", {})
	var thirst: Dictionary = grid.stands_by_need.get("thirst", {})
	var wood: Dictionary = grid.stands_by_need.get("wood", {})

	var width := MapGrid.CELLS
	var cell_count := width * width
	var amount_count := amounts.size()
	var blocked := grid.blocked

	while head < tail:
		var idx := search_queue[head]
		head += 1

		var steps := dist_val[idx]

		if pending & NEED_THIRST:
			if near_water_cached(idx):
				found["thirst"] = idx
				water_point = water_position(idx)
				pending &= ~NEED_THIRST

		if pending & NEED_FOOD:
			var food_index := int(food.get(idx, -1))

			if food_index >= 0:
				var available := false

				if perception.is_valid():
					if grid.things[food_index].kind != "oak" or season == 2:
						available = float(perception.call(food_index, "food")) > 0.05
				elif grid.things[food_index].kind == "oak":
					available = season == 2 and float(acorns.get(food_index, 2.5)) > 0.05
				else:
					available = food_index >= amount_count or float(amounts[food_index]) > 0.05

				if available:
					found["food"] = idx
					pending &= ~NEED_FOOD

		if pending & NEED_WARMTH:
			if warmth.has(idx):
				found["warmth"] = idx
				pending &= ~NEED_WARMTH

		if pending & NEED_THIRST:
			if thirst.has(idx):
				found["thirst"] = idx
				pending &= ~NEED_THIRST

		if pending & NEED_WOOD:
			var wood_index := int(wood.get(idx, -1))

			if wood_index >= 0:
				var wood_available := false

				if perception.is_valid():
					wood_available = float(perception.call(wood_index, "wood")) > 0.5
				else:
					wood_available = wood_index >= amount_count or float(amounts[wood_index]) > 0.5

				if wood_available:
					found["wood"] = idx
					pending &= ~NEED_WOOD

		if extra_cell >= 0 and idx == extra_cell:
			found["goto"] = idx
			pending &= ~NEED_TARGET

		if pending == 0:
			break

		if steps >= max_steps:
			continue

		var column := idx % width
		var next_steps := steps + 1
		var next_idx: int

		if column < width - 1:
			next_idx = idx + 1

			if seen_stamp[next_idx] != stamp and blocked[next_idx] != 1:
				seen_stamp[next_idx] = stamp
				dist_val[next_idx] = next_steps
				parent_arr[next_idx] = idx
				search_queue[tail] = next_idx
				tail += 1

		if column > 0:
			next_idx = idx - 1

			if seen_stamp[next_idx] != stamp and blocked[next_idx] != 1:
				seen_stamp[next_idx] = stamp
				dist_val[next_idx] = next_steps
				parent_arr[next_idx] = idx
				search_queue[tail] = next_idx
				tail += 1

		if idx < cell_count - width:
			next_idx = idx + width

			if seen_stamp[next_idx] != stamp and blocked[next_idx] != 1:
				seen_stamp[next_idx] = stamp
				dist_val[next_idx] = next_steps
				parent_arr[next_idx] = idx
				search_queue[tail] = next_idx
				tail += 1

		if idx >= width:
			next_idx = idx - width

			if seen_stamp[next_idx] != stamp and blocked[next_idx] != 1:
				seen_stamp[next_idx] = stamp
				dist_val[next_idx] = next_steps
				parent_arr[next_idx] = idx
				search_queue[tail] = next_idx
				tail += 1

	if SimProfiler.enabled:
		SimProfiler.record_search(
			Time.get_ticks_usec() - profile_started,
			head,
			max_steps
		)

	return {stamp = stamp, parent = parent_arr, start_cell = start_idx, found = found, water_point = water_point}

func all_wanted_found(wanted: Array[String], found: Dictionary, extra_cell: int) -> bool:
	for category in wanted:
		if not found.has(category):
			return false
	return extra_cell < 0 or found.has("goto")

# Путь по найденным клеткам, выпрямленный там, где прямая дорога свободна.
# Работает только сразу после reachable_from: parent принадлежит тому поиску.
func build_path(reach: Dictionary, to_cell: int, from_pos: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if to_cell < 0 or not reach.has("parent"):
		return result
	if to_cell >= seen_stamp.size():
		return result
	if dist_of(reach, to_cell) < 0:
		return result
	if int(reach.get("stamp", -1)) != stamp:
		return result
	var cells: Array[int] = []
	var cur := to_cell
	var guard := 0
	while cur >= 0 and guard <= MapGrid.CELLS * MapGrid.CELLS:
		cells.append(cur)
		if cur == int(reach.get("start_cell", -1)):
			break
		cur = parent_arr[cur]
		guard += 1
	if cells.is_empty() or cells.back() != int(reach.get("start_cell", -1)):
		return result
	cells.reverse()
	var points: Array[Vector2] = []
	for idx in cells:
		points.append(grid.cell_center(grid.index_cell(idx)))
	var anchor := from_pos
	var i := 0
	while i < points.size():
		var j := points.size() - 1
		while j > i and not grid.is_clear_line(anchor, points[j]):
			j -= 1
		result.append(points[j])
		anchor = points[j]
		i = j + 1
	return result
