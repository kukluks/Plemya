extends SceneTree

const SimProfiler = preload("res://simulation/diagnostics/simulation_profiler.gd")

const SAMPLE_TICKS := 10000
const WARMUP_TICKS := 500

const STRESS_TICKS := 300
const STRESS_ANIMALS := 256

func create_stress_world() -> Simulation:
	var sim := Simulation.create(73948)

	sim.world.animals.clear()

	var random := RandomNumberGenerator.new()
	random.seed = 918273

	for i in STRESS_ANIMALS:
		var pos := Vector2(
			random.randf_range(-850.0, 850.0),
			random.randf_range(-850.0, 850.0)
		)

		pos = sim.land.free_spot_near(pos) if sim.land.is_blocked(pos) else pos

		var species := "wolf" if i % 10 == 0 else "deer"

		AnimalWorld.add_animal(
			sim.world, species, pos, pos, -1
		)

	return sim

func stress_test() -> bool:
	var linear := create_stress_world()
	var indexed := create_stress_world()

	linear.world.animal_index.threshold = 1000000
	indexed.world.animal_index.threshold = 1

	if linear.fingerprint() != indexed.fingerprint():
		push_error("Stress initial state mismatch")
		return false

	# Warmup both modes.
	for i in 20:
		linear.step()
		indexed.step()

	if linear.fingerprint() != indexed.fingerprint():
		push_error("Spatial warmup mismatch")
		return false

	var linear_us := 0
	var indexed_us := 0

	for batch in 6:
		var start_time := Time.get_ticks_usec()

		for i in 50:
			linear.step()

		linear_us += Time.get_ticks_usec() - start_time

		start_time = Time.get_ticks_usec()

		for i in 50:
			indexed.step()

		indexed_us += Time.get_ticks_usec() - start_time

		if linear.fingerprint() != indexed.fingerprint():
			push_error("Spatial determinism mismatch: batch " + str(batch))
			return false

	var linear_ms := linear_us / (1000.0 * STRESS_TICKS)
	var indexed_ms := indexed_us / (1000.0 * STRESS_TICKS)

	print("STRESS: Initial animals: ", STRESS_ANIMALS)
	print("STRESS: Ticks: ", STRESS_TICKS)
	print("STRESS: Linear avg ms: ", linear_ms)
	print("STRESS: Indexed avg ms: ", indexed_ms)
	print("STRESS: Speedup x", linear_ms / maxf(indexed_ms, 0.000001))
	print("STRESS: Determinism PASSED")

	return true

func _init() -> void:
	WorldView.load_land()

	var sim := Simulation.create(2024)

	for i in WARMUP_TICKS:
		sim.step()

	var samples: Array[float] = []
	var started := Time.get_ticks_usec()

	for i in SAMPLE_TICKS:
		var before := Time.get_ticks_usec()

		sim.step()

		var elapsed := Time.get_ticks_usec() - before
		samples.append(float(elapsed) / 1000.0)

	var total := float(
		Time.get_ticks_usec() - started
	) / 1000000.0

	samples.sort()

	var average := total * 1000.0 / SAMPLE_TICKS
	var p95 := samples[int(samples.size() * 0.95)]
	var p99 := samples[int(samples.size() * 0.99)]
	var maximum: float = samples.back()
	var throughput := SAMPLE_TICKS / maxf(total, 0.000001)

	print("===== PLEMYA BENCHMARK =====")
	print("Ticks: ", SAMPLE_TICKS)
	print("People: ", sim.world.people.size())
	print("Animals: ", sim.world.animals.size())
	print("Total seconds: ", total)
	print("Average tick ms: ", average)
	print("P95 tick ms: ", p95)
	print("P99 tick ms: ", p99)
	print("Maximum tick ms: ", maximum)
	print("Ticks per second: ", throughput)
	print("Theoretical speed x", throughput / 2.0)
	print("x256 simulation budget met: ", throughput >= 512.0)
	# Separate diagnostic run so normal benchmark stays comparable.
	var expected_state := sim.fingerprint()

	var diagnostic := Simulation.create(2024)

	for i in WARMUP_TICKS:
		diagnostic.step()

	SimProfiler.reset()
	SimProfiler.enabled = true

	for i in SAMPLE_TICKS:
		diagnostic.step()

	SimProfiler.enabled = false

	SimProfiler.report(SAMPLE_TICKS)

	if diagnostic.fingerprint() != expected_state:
		push_error("Profiling changed simulation results")
		quit(1)
		return

	if SimProfiler.searches <= 0:
		push_error("Navigation profiler recorded no searches")
		quit(1)
		return

	if SimProfiler.worst_us <= 0:
		push_error("Simulation profiler recorded no ticks")
		quit(1)
		return

	print("PROFILE: Determinism PASSED")
	if not stress_test():
		quit(1)
		return

	print("BENCHMARK_COMPLETE")

	quit(0)