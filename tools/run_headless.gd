extends SceneTree
# Прожить годы без картинки:
# godot --headless --path . --script tools/run_headless.gd -- --seed 1 --years 5

func _init() -> void:
	var seed_value := read_number("--seed", 1)
	var years := read_number("--years", 5)
	WorldView.load_land()
	var sim := Simulation.create(seed_value)
	var started := Time.get_ticks_msec()
	for year in years:
		sim.run_days(WorldTime.DAYS_PER_YEAR)
		print("Прожито лет: %d, событий: %d" % [year + 1, sim.journal.events.size()])
	print("Seed %d, лет %d, отпечаток мира %s, заняло %.2f с" % [
		seed_value, years, sim.fingerprint(), (Time.get_ticks_msec() - started) / 1000.0])
	quit()

func read_number(key: String, default: int) -> int:
	var args := OS.get_cmdline_user_args()
	var i := args.find(key)
	if i < 0:
		return default
	if i + 1 >= args.size() or not args[i + 1].is_valid_int():
		push_error("После %s нужно целое число" % key)
		return default
	return int(args[i + 1])
