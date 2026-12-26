class_name Simulation extends RefCounted
# Сердце игры. Один вызов step() = мир прожил один тик (6 игровых минут).
# Здесь нельзя использовать Node, delta, обычный randf() и всё из presentation/.

const SimProfiler = preload("res://simulation/diagnostics/simulation_profiler.gd")

const SAVE_VERSION := 8
const FIRE_DECAY := 0.35 / 240.0   # уровень костра за тик: полный костёр живёт без дров почти три дня

var land := Land.get_shared()            # карта, она не меняется
var time := WorldTime.new()
var world := WorldState.new()
var journal := EventJournal.new()
var environment := EnvironmentProvider.new()   # погода и плодородие по сезонам
var rng := RandomNumberGenerator.new()   # единственный источник случайности

static func create(seed_value: int) -> Simulation:
	var sim := Simulation.new()
	sim.rng.seed = seed_value
	sim.time.tick = WorldTime.START_TICK
	sim.world.people.append(Human.new(0, "Аран", seed_value))
	sim.world.ensure_amounts(sim.land)
	sim.world.ensure_fires(sim.land)
	AnimalWorld.spawn(sim.land, sim.world, sim.rng, sim.environment.game(sim.time.season()))
	sim.journal.add(sim.time.tick, &"world_created")
	return sim

func step() -> void:
	var profile_active := SimProfiler.enabled
	var profile_start := 0
	var profile_mark := 0

	if profile_active:
		SimProfiler.begin_tick()
		profile_start = Time.get_ticks_usec()
	time.tick += 1
	if time.is_season_start():
		if time.season() == 2:
			world.refresh_acorns()
		journal.add(time.tick, &"season_started", {season = WorldTime.SEASONS[time.season()]})
	if time.tick % WorldTime.TICKS_PER_DAY == 0:
		regrow_food()
		spoil_daily()
	var season_now := time.season()

	if profile_active:
		profile_mark = Time.get_ticks_usec()
		SimProfiler.tick_environment = profile_mark - profile_start
	for human in world.people:
		human.update(land, world, rng, time.hour(), environment.cold(season_now), season_now, environment.fish(season_now))
	if profile_active:
		SimProfiler.tick_people = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()

	AnimalWorld.update_all(self)

	if profile_active:
		SimProfiler.tick_animals = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
	for animal in world.animals:
		if animal.dead and not animal.logged:
			animal.logged = true
			journal.add(time.tick, &"animal_died", {species = animal.species, cause = animal.death_cause, meat = animal.carcass}, animal.id)
	burn_fires()

	if profile_active:
		var profile_end := Time.get_ticks_usec()
		SimProfiler.tick_environment += profile_end - profile_mark
		SimProfiler.end_tick(time.tick, profile_end - profile_start)

# Костёр горит сам по себе и гаснет. Подложенные дрова поднимают уровень
# до этого места в тике, поэтому здесь же видно «погас» и «разжёгся».
func burn_fires() -> void:
	for idx in world.fire_levels.keys():
		var level_now := float(world.fire_levels[idx])
		if level_now > 0.0 and bool(world.fire_was_out.get(idx, false)):
			world.fire_was_out[idx] = false
			journal.add(time.tick, &"fire_lit", {thing_index = float(idx)})
		if level_now <= 0.0:
			continue
		var now := maxf(0.0, level_now - FIRE_DECAY)
		world.fire_levels[idx] = now
		if now <= 0.0:
			world.fire_was_out[idx] = true
			journal.add(time.tick, &"fire_out", {thing_index = float(idx)})

# Намерение игрока идёт тем же путём, что и выбор самого человека.
func command_human(human_id: int, act: String, at := Vector2.INF) -> bool:
	for human in world.people:
		if human.id == human_id:
			var intent := {verb = act, source = "player"}
			if at != Vector2.INF:
				intent.pos = at
			human.command(intent)
			return true
	return false

# Ягоды отрастают раз в сутки, смотря по сезону. Зимой прошлогодние мёрзнут и опадают.
func regrow_food() -> void:
	var season := time.season()
	var growth := environment.growth(season)
	for i in land.bush_indices:
		if i >= world.thing_amounts.size():
			continue
		if season == 3:
			world.thing_amounts[i] = maxf(0.0, world.thing_amounts[i] - 0.5)
		else:
			world.thing_amounts[i] = minf(land.things[i].amount, world.thing_amounts[i] + 0.35 * growth)
	# Дрова на деревьях отрастают тихо: ветки снова появляются за недели.
	for i in land.tree_indices:
		if i < world.thing_amounts.size():
			world.thing_amounts[i] = minf(land.things[i].amount, world.thing_amounts[i] + 0.04)

# Несёное мясо портится понемногу каждый день.
func spoil_daily() -> void:
	for human in world.people:
		if human.meat > 0.0:
			human.meat *= 0.94
			if human.meat < 0.02:
				human.meat = 0.0
		if human.dry_meat > 0.0:
			human.dry_meat *= 0.995   # сушёное хранится долго, но не вечно
			if human.dry_meat < 0.02:
				human.dry_meat = 0.0

func run_days(days: int) -> void:
	for i in days * WorldTime.TICKS_PER_DAY:
		step()

# --- Сохранение ---

func to_dict() -> Dictionary:
	return {
		version = SAVE_VERSION,
		tick = time.tick,
		# Строками, потому что JSON портит такие большие числа.
		rng_seed = str(rng.seed),
		rng_state = str(rng.state),
		world = world.to_dict(),
		journal = journal.to_array(),
	}

func to_json() -> String:
	return JSON.stringify(to_dict(), "", true, true)

# Возвращает null, если текст не похож на сохранение этой версии.
static func from_json(text: String) -> Simulation:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	if data.get("version") != SAVE_VERSION:
		return null
	if not data.has_all(["tick", "rng_seed", "rng_state", "world", "journal"]):
		return null
	var sim := Simulation.new()
	sim.time.tick = int(data.tick)
	sim.rng.seed = int(data.rng_seed)
	sim.rng.state = int(data.rng_state)
	sim.world = WorldState.from_dict(data.world)
	sim.world.ensure_amounts(sim.land)
	sim.world.ensure_fires(sim.land)
	sim.journal = EventJournal.from_array(data.journal)
	return sim

# Отпечаток мира. Два мира одинаковы, только если отпечатки совпали.
func fingerprint() -> String:
	return to_json().sha256_text().left(12)
