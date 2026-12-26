extends RefCounted

# Diagnostic counters only. Never used for simulation decisions.
static var enabled := false

static var people_us := 0
static var animals_us := 0
static var environment_us := 0
static var navigation_us := 0

static var searches := 0
static var cells := 0
static var max_cells := 0
static var max_search_us := 0
static var wide_searches := 0

static var tick_people := 0
static var tick_animals := 0
static var tick_environment := 0
static var tick_navigation := 0
static var tick_cells := 0
static var tick_searches := 0
static var tick_limit := 0

static var worst_tick := 0
static var worst_us := 0
static var worst_people := 0
static var worst_animals := 0
static var worst_environment := 0
static var worst_navigation := 0
static var worst_cells := 0
static var worst_searches := 0
static var worst_limit := 0

static func begin_tick() -> void:
	tick_people = 0
	tick_animals = 0
	tick_environment = 0
	tick_navigation = 0
	tick_cells = 0
	tick_searches = 0
	tick_limit = 0

static func reset() -> void:
	people_us = 0
	animals_us = 0
	environment_us = 0
	navigation_us = 0
	searches = 0
	cells = 0
	max_cells = 0
	max_search_us = 0
	wide_searches = 0
	worst_tick = 0
	worst_us = 0
	worst_people = 0
	worst_animals = 0
	worst_environment = 0
	worst_navigation = 0
	worst_cells = 0
	worst_searches = 0
	worst_limit = 0
	begin_tick()

static func record_search(
	elapsed: int,
	visited: int,
	limit: int
) -> void:
	navigation_us += elapsed
	searches += 1
	cells += visited

	tick_navigation += elapsed
	tick_searches += 1
	tick_cells += visited
	tick_limit = maxi(tick_limit, limit)

	max_cells = maxi(max_cells, visited)
	max_search_us = maxi(max_search_us, elapsed)

	if limit >= 260:
		wide_searches += 1

static func end_tick(number: int, elapsed: int) -> void:
	people_us += tick_people
	animals_us += tick_animals
	environment_us += tick_environment

	if elapsed > worst_us:
		worst_us = elapsed
		worst_tick = number
		worst_people = tick_people
		worst_animals = tick_animals
		worst_environment = tick_environment
		worst_navigation = tick_navigation
		worst_cells = tick_cells
		worst_searches = tick_searches
		worst_limit = tick_limit

static func report(ticks: int) -> void:
	var divisor := 1000.0 * maxi(1, ticks)

	print("PROFILE: People avg ms: ", people_us / divisor)
	print("PROFILE: Animals avg ms: ", animals_us / divisor)
	print("PROFILE: Environment avg ms: ", environment_us / divisor)
	print("PROFILE: Navigation avg ms: ", navigation_us / divisor)

	print("PROFILE: Searches: ", searches)
	print("PROFILE: Wide searches: ", wide_searches)
	print("PROFILE: Processed cells: ", cells)
	print("PROFILE: Maximum cells: ", max_cells)
	print("PROFILE: Maximum search ms: ", max_search_us / 1000.0)

	if searches > 0:
		print("PROFILE: Cells per search: ", float(cells) / searches)
		print("PROFILE: Average search ms: ", navigation_us / (1000.0 * searches))

	print("PROFILE: Worst tick number: ", worst_tick)
	print("PROFILE: Worst tick ms: ", worst_us / 1000.0)
	print("PROFILE: Worst people ms: ", worst_people / 1000.0)
	print("PROFILE: Worst animals ms: ", worst_animals / 1000.0)
	print("PROFILE: Worst environment ms: ", worst_environment / 1000.0)
	print("PROFILE: Worst navigation ms: ", worst_navigation / 1000.0)
	print("PROFILE: Worst cells: ", worst_cells)
	print("PROFILE: Worst searches: ", worst_searches)
	print("PROFILE: Worst search limit: ", worst_limit)