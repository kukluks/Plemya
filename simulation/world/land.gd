@tool
class_name Land extends RefCounted
# Карта целиком — тонкая сборка из кусочков, каждый живёт отдельным файлом
# в папке land/:
#   terrain.gd           река и высоты
#   world_thing.gd       данные одного предмета
#   thing_properties.gd  что предмет умеет (Kind → свойства)
#   forest.gd            что где растёт
#   map_grid.gd          клетки: вода, занято, откуда пользоваться предметом
#   pathfinder.gd        поиск дороги по клеткам
# Карта неизменная и одна на все миры, поэтому в сохранение не попадает.
# Центр карты (0, 0) — поляна под стоянку.

const SIZE = Terrain.SIZE
const HALF = Terrain.HALF
const WATER_LEVEL = Terrain.WATER_LEVEL
const CELL = MapGrid.CELL
const CELLS = MapGrid.CELLS
const TREE_GAP = Forest.TREE_GAP
const CLEARING = Forest.CLEARING

var things: Array[WorldThing] = []
var placed_things: Array[WorldThing] = []   # те из них, что поставлены руками
var bush_indices: Array[int] = []           # номера кустов: ягоды отрастают и мёрзнут по ним
var fire_indices: Array[int] = []           # номера костров: у них есть уровень огня в WorldState
var tree_indices: Array[int] = []           # номера деревьев: дрова на них отрастают медленно

var terrain: Terrain
var forest: Forest
var grid: MapGrid
var pathfinder: MapPathfinder

# Короткие ссылки для читателей снаружи (те же массивы и шумы, что внутри кусочков).
var blocked := PackedByteArray()
var water := PackedByteArray()
var stands_by_need: Dictionary = {}
var hills: FastNoiseLite
var groves: FastNoiseLite

static var cached: Land

# Карта одинаковая для всех, поэтому строится один раз.
static func get_shared() -> Land:
	if cached == null:
		push_error("Карта не готова. Сначала вызови WorldView.load_land()")
		setup([])
	return cached

# placed — предметы, поставленные руками: {kind, pos, size, turn, radius}.
static func setup(placed: Array[Dictionary]) -> void:
	cached = Land.new(placed)

func _init(placed: Array[Dictionary] = []) -> void:
	terrain = Terrain.new()
	hills = terrain.hills
	groves = terrain.groves
	for data in placed:
		add_placed(data)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024              # своя случайность карты, к миру не относится
	forest = Forest.new(terrain, Callable(self, "is_taken"))
	things.append_array(forest.grow(rng, Terrain.HALF))
	grid = MapGrid.new(terrain, things)
	blocked = grid.blocked
	water = grid.water
	stands_by_need = grid.stands_by_need
	pathfinder = MapPathfinder.new(grid)
	for i in things.size():
		if things[i].kind == "bush":
			bush_indices.append(i)
		if things[i].kind == "campfire":
			fire_indices.append(i)
		if float(things[i].props.get("wood", 0.0)) > 0.0:
			tree_indices.append(i)

# --- Предметы, поставленные руками ---

func add_placed(data: Dictionary) -> void:
	var thing := WorldThing.new()
	thing.kind = data.kind
	thing.pos = data.pos
	thing.size = data.size
	thing.turn = data.turn
	thing.radius = data.radius
	thing.look = 0.5
	thing.props = ThingProperties.properties_for(thing.kind, thing.size)
	thing.amount = ThingProperties.amount_for(thing.props, thing.look)
	thing.by_hand = true
	things.append(thing)
	placed_things.append(thing)

# Занято ли место чем-то, что поставлено руками. gap — сколько ещё отступить.
func is_taken(p: Vector2, gap: float) -> bool:
	for thing in placed_things:
		if thing.radius > 0.0 and p.distance_to(thing.pos) < thing.radius + gap:
			return true
	return false

# Метров до ближайшей хижины (INF, если хижин нет).
func from_hut(p: Vector2) -> float:
	var near := INF
	for thing in placed_things:
		if thing.kind == "hut":
			near = minf(near, p.distance_to(thing.pos))
	return near

# Позиция ближайшей хижины или Vector2.INF.
func nearest_hut(p: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	for thing in placed_things:
		if thing.kind == "hut":
			var d := p.distance_to(thing.pos)
			if d < best_d:
				best_d = d
				best = thing.pos
	return best

# Метров до ближайшего костра.
func from_fire(p: Vector2) -> float:
	var near := INF
	for thing in placed_things:
		if thing.kind == "campfire":
			near = minf(near, p.distance_to(thing.pos))
	return near

# --- Рельеф (terrain.gd) ---

func river_x(z: float) -> float:
	return terrain.river_x(z)

func river_half_width(z: float) -> float:
	return terrain.river_half_width(z)

func from_river(p: Vector2) -> float:
	return terrain.from_river(p)

func height(p: Vector2) -> float:
	return terrain.height(p)

func is_water(p: Vector2) -> bool:
	return terrain.is_water(p)

# --- Клетки (map_grid.gd) ---

func cell_of(p: Vector2) -> Vector2i:
	return grid.cell_of(p)

func cell_index(cell: Vector2i) -> int:
	return grid.cell_index(cell)

func index_cell(idx: int) -> Vector2i:
	return grid.index_cell(idx)

func cell_center(cell: Vector2i) -> Vector2:
	return grid.cell_center(cell)

func cell_near_water(cell: Vector2i) -> bool:
	return grid.cell_near_water(cell)

func is_blocked(p: Vector2) -> bool:
	return grid.is_blocked(p)

func free_spot_near(p: Vector2) -> Vector2:
	return grid.free_spot_near(p)

func is_clear_line(from: Vector2, to: Vector2) -> bool:
	return grid.is_clear_line(from, to)

# --- Поиск дороги (pathfinder.gd) ---

func reachable_from(start_pos: Vector2, wanted: Array[String] = [], amounts: Array = [], extra_cell := -1, max_steps := 130, season := 0, acorns: Dictionary = {}, perception: Callable = Callable()) -> Dictionary:
	return pathfinder.reachable_from(start_pos, wanted, amounts, extra_cell, max_steps, season, acorns, perception)

func all_wanted_found(wanted: Array[String], found: Dictionary, extra_cell: int) -> bool:
	return pathfinder.all_wanted_found(wanted, found, extra_cell)

func build_path(reach: Dictionary, to_cell: int, from_pos: Vector2) -> Array[Vector2]:
	return pathfinder.build_path(reach, to_cell, from_pos)

# Шагов до клетки в поиске reach. -1 = поиск туда не дошёл.
func dist_of(reach: Dictionary, cell: int) -> int:
	return pathfinder.dist_of(reach, cell)

# --- Свойства предметов (thing_properties.gd) ---

func properties_for(kind: String, size: float) -> Dictionary:
	return ThingProperties.properties_for(kind, size)

func amount_for(props: Dictionary, look: float) -> float:
	return ThingProperties.amount_for(props, look)
