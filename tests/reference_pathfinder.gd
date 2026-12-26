@tool
extends RefCounted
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
func reachable_from(start_pos: Vector2, wanted: Array[String] = [], amounts: Array = [], extra_cell := -1, max_steps := 220, season := 0, acorns: Dictionary = {}) -> Dictionary:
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
	var queue := PackedInt32Array()
	queue.append(start_idx)
	var found: Dictionary = {}
	var water_point := Vector2.ZERO
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		var cell := grid.index_cell(idx)
		var steps := dist_val[idx]
		if wanted.has("thirst") and not found.has("thirst") and grid.cell_near_water(cell):
			found["thirst"] = idx
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var near := cell + Vector2i(dx, dy)
					if near.x >= 0 and near.y >= 0 and near.x < MapGrid.CELLS and near.y < MapGrid.CELLS and grid.water[grid.cell_index(near)] == 1:
						water_point = grid.cell_center(near)
						break
				if water_point != Vector2.ZERO:
					break
		for category in ["food", "warmth", "thirst", "wood"]:
			if not wanted.has(category) or found.has(category):
				continue
			var stands: Dictionary = grid.stands_by_need.get(category, {})
			if not stands.has(idx):
				continue
			var thing_index := int(stands[idx])
			if category == "food" or category == "wood":
				# Жёлуди под дубом — только осенью (season == 2), в остальное время дуб не еда.
				# Пустой куст, дуб без веток — не место: поиск идёт дальше, как у ягоды.
				if category == "food" and season != 2 and grid.things[thing_index].kind == "oak":
					continue
				var min_have := 0.5 if category == "wood" else 0.05   # веток на охапку мало — дерево пустое, идём дальше
				if category == "food" and grid.things[thing_index].kind == "oak":
					if float(acorns.get(thing_index, 2.5)) <= min_have:
						continue
				elif amounts.size() > thing_index and float(amounts[thing_index]) <= min_have:
					continue
			found[category] = idx
		if extra_cell >= 0 and idx == extra_cell:
			found["goto"] = idx
		if all_wanted_found(wanted, found, extra_cell):
			break
		if steps >= max_steps:
			continue
		for dir in dirs:
			var next := cell + dir
			if next.x < 0 or next.y < 0 or next.x >= MapGrid.CELLS or next.y >= MapGrid.CELLS:
				continue
			var next_idx := grid.cell_index(next)
			if grid.blocked[next_idx] == 1 or seen_stamp[next_idx] == stamp:
				continue
			seen_stamp[next_idx] = stamp
			dist_val[next_idx] = steps + 1
			parent_arr[next_idx] = idx
			queue.append(next_idx)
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
