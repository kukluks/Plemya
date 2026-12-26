extends SceneTree

const AgentView = preload("res://simulation/people/agent_view.gd")

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAILED: " + message)
	else:
		print("PASSED: ", message)

func _init() -> void:
	WorldView.load_land()
	var sim := Simulation.create(12345)
	var human := sim.world.people[0]
	human.memory.facts.clear()

	var view := AgentView.new(human, sim.world, sim.land)

	check(view.known_prey().is_empty(), "Empty memory means no known prey")

	var rabbit: Animal = null
	for a in sim.world.animals:
		if str(a.species) == "rabbit" and a.is_prey():
			rabbit = a
			break
	check(rabbit != null, "Rabbit exists")
	if rabbit == null:
		quit(1)
		return

	rabbit.pos = human.pos + Vector2(5.0, 0.0)
	rabbit.dead = false
	rabbit.removed = false

	check(view.known_prey().is_empty(), "Still unknown before observing")

	view.observe_surroundings()

	var found := false
	for a in view.known_prey():
		if a.id == rabbit.id:
			found = true
			break
	check(found, "Observed rabbit is in known_prey")

	rabbit.pos = human.pos + Vector2(300.0, 0.0)
	var still_in := false
	for a in view.known_prey():
		if a.id == rabbit.id:
			still_in = true
			break
	check(not still_in, "Far rabbit filtered by radius")

	if failures == 0:
		print("AGENT VIEW TESTS PASSED")
	else:
		print("FAILED AGENT VIEW TESTS: ", failures)
	quit(0 if failures == 0 else 1)