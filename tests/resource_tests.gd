extends SceneTree

const ReferencePathfinder = preload("res://tests/reference_pathfinder.gd")

var failures := 0

func check(condition: bool, title: String) -> void:
	if not condition:
		failures += 1
		push_error("FAILED: " + title)
	else:
		print("PASSED: ", title)

func test_navigation(sim: Simulation) -> void:
	var land := sim.land
	var world := sim.world
	var old := ReferencePathfinder.new(land.grid)
	var current := MapPathfinder.new(land.grid)
	var random := RandomNumberGenerator.new()

	random.seed = 87654321

	var requests: Array = [
		["food"],
		["warmth"],
		["thirst"],
		["wood"],
		["food", "warmth", "thirst", "wood"],
		["food", "thirst"],
		[],
		["food", "food"]
	]

	var amounts := world.thing_amounts.duplicate()
	var acorns := world.acorn_amounts.duplicate()

	for i in land.tree_indices:
		if i % 3 == 0:
			amounts[i] = 0.0

		if land.things[i].kind == "oak" and i % 2 == 0:
			acorns[i] = 0.0

	for i in land.bush_indices:
		if i % 2 == 1:
			amounts[i] = 0.0

	for test_index in 48:
		var pos := Vector2(
			random.randf_range(-940.0, 940.0),
			random.randf_range(-940.0, 940.0)
		)

		if test_index < 8:
			pos = world.people[0].pos

		if land.is_blocked(pos):
			pos = land.free_spot_near(pos)

		var wanted: Array[String] = []
		wanted.assign(requests[test_index % requests.size()])

		var limit := 35 if test_index >= 8 else 130
		var season := floori(float(test_index) / 8.0)
		season = season % 4

		var target := -1

		if test_index % 3 == 0 or wanted.is_empty():
			target = land.cell_index(land.cell_of(pos + Vector2(12, 8)))

		var a := old.reachable_from(
			pos, wanted, amounts, target, limit, season, acorns
		)

		var b := current.reachable_from(
			pos, wanted, amounts, target, limit, season, acorns
		)

		check(a.found == b.found, "BFS targets " + str(test_index))
		check(a.water_point == b.water_point, "BFS water " + str(test_index))
		check(a.start_cell == b.start_cell, "BFS start " + str(test_index))

		for category in a.found:
			var idx := int(a.found[category])

			check(
				old.dist_of(a, idx) == current.dist_of(b, idx),
				"BFS distance " + str(test_index)
			)

			check(
				old.build_path(a, idx, pos) == current.build_path(b, idx, pos),
				"BFS route " + str(test_index)
			)

		for sample in 10:
			var offset := Vector2(
				random.randf_range(-40.0, 40.0),
				random.randf_range(-40.0, 40.0)
			)

			var idx := land.cell_index(land.cell_of(pos + offset))

			check(
				old.dist_of(a, idx) == current.dist_of(b, idx),
				"BFS visited " + str(test_index)
			)

	print("ALPHA6_NAVIGATION_TESTS_COMPLETE")

func test_spatial() -> void:
	var sim := Simulation.create(7341)
	var world := sim.world

	world.animals.clear()

	var random := RandomNumberGenerator.new()
	random.seed = 778899

	for i in 256:
		var pos := Vector2(
			random.randf_range(-900.0, 900.0),
			random.randf_range(-900.0, 900.0)
		)

		var species := "wolf" if i % 7 == 0 else "deer"

		AnimalWorld.add_animal(
			world, species, pos, pos, -1
		)

	var spatial := world.animal_index

	check(not spatial.active, "Spatial default state")

	spatial.begin_update(world.animals)

	check(spatial.active, "Spatial activation")

	for i in world.animals.size():
		var animal := world.animals[i]

		check(
			spatial.lookup(animal.id) == animal,
			"Spatial lookup " + str(i)
		)

	check(spatial.lookup(-999) == null, "Missing animal")

	for i in 64:
		var origin := Vector2(
			random.randf_range(-900.0, 900.0),
			random.randf_range(-900.0, 900.0)
		)

		var radius := random.randf_range(3.0, 180.0)

		var actual := AnimalWorld.nearest_prey(world, origin, radius)

		var expected: Animal = null
		var best := radius * radius

		for animal in world.animals:
			if animal.dead or animal.removed or not animal.is_prey():
				continue

			var distance := origin.distance_squared_to(animal.pos)

			if distance < best:
				best = distance
				expected = animal

		check(actual == expected, "Spatial nearest " + str(i))

	var moving := world.animals[3]
	var previous := moving.pos

	moving.pos = Vector2(-64.1, 128.1)
	spatial.update_position(3, previous)

	check(
		spatial.query(moving.pos, 1.0).has(moving),
		"Spatial movement"
	)

	previous = moving.pos
	moving.pos = Vector2(-63.9, 127.9)
	spatial.update_position(3, previous)

	check(
		spatial.query(moving.pos, 1.0).has(moving),
		"Spatial boundary crossing"
	)

	spatial.finish_update()

	check(not spatial.active, "Spatial deactivation")
	check(spatial.buckets.is_empty(), "Spatial cleanup")
	check(spatial.by_id.is_empty(), "Spatial lookup cleanup")
	check(world.animals.size() == 256, "Spatial preserves population")

	print("ALPHA6_SPATIAL_TESTS_COMPLETE")

func test_perception() -> void:
	var sim := Simulation.create(13579)
	var world := sim.world
	var land := sim.land

	var observer := Human.new(500, "Observer")
	var stranger := Human.new(501, "Stranger")

	var oak := -1

	for index in land.tree_indices:
		if land.things[index].kind == "oak":
			oak = index
			break

	check(oak >= 0, "Perception oak")

	if oak < 0:
		return

	var near := land.things[oak].pos
	var far := near + Vector2(100.0, 0.0)

	var initial := observer.memory.observe(
		oak, "food", near, 10, land, world
	)

	check(initial > 0.0, "Observed available resource")

	world.take_food(land, oak, 100.0)

	var belief := observer.memory.observe(
		oak, "food", far, 20, land, world
	)

	check(belief == initial, "Remote depletion remains unknown")
	check(world.food_at(land, oak) == 0.0, "Actual stock depleted")

	var corrected := observer.memory.observe(
		oak, "food", near, 30, land, world
	)

	check(corrected == 0.0, "Observation corrects false belief")

	var unknown := stranger.memory.recall(
		"food:" + str(oak), 30
	)

	check(unknown == -1.0, "No automatic knowledge sharing")

	var saved := Simulation.from_json(sim.to_json())

	check(saved != null, "Cognition world load")

	if saved != null:
		for i in 300:
			sim.step()
			saved.step()

		check(
			sim.fingerprint() == saved.fingerprint(),
			"Continuation after load"
		)

	print("COGNITION: False belief test complete")

func test_prey_options() -> void:
	var sim := Simulation.create(80123)
	var world := sim.world
	var land := sim.land
	var origin := world.people[0].pos

	world.animals.clear()

	var side := signf(origin.x - land.river_x(origin.y))

	if side == 0.0:
		origin.x += 10.0
		side = 1.0

	for i in 4:
		var pos := origin + Vector2(side * (5.0 + i * 3.0), 0.0)
		var species := "rabbit" if i < 2 else "deer"

		AnimalWorld.add_animal(world, species, pos, pos, -1)

	var options := HumanActions.prey_options(world, land, origin)
	var seen := {}

	for animal in options:
		check(not seen.has(animal.species), "One option per species")
		seen[animal.species] = animal.id

		check(
			HumanActions.valid_prey(animal, land, origin),
			"Eligible prey only"
		)

		for other in world.animals:
			if other.species != animal.species:
				continue
			if not HumanActions.valid_prey(other, land, origin):
				continue

			check(
				origin.distance_squared_to(animal.pos) <=
				origin.distance_squared_to(other.pos),
				"Nearest representative"
			)

	check(options.size() == 2, "Two prey species")

	world.animals.reverse()

	var reversed_options := HumanActions.prey_options(
		world, land, origin
	)

	check(
		reversed_options.size() == options.size(),
		"Stable candidate count"
	)

	for animal in reversed_options:
		check(
			int(seen.get(animal.species, -1)) == animal.id,
			"Order independent species selection"
		)

	world.animals.clear()

	check(
		HumanActions.prey_options(world, land, origin).is_empty(),
		"Empty animal population"
	)

	print("ALPHA8: Prey selection tests complete")

func _init() -> void:
	WorldView.load_land()

	var sim := Simulation.create(12345)
	var land := sim.land
	var world := sim.world

	var oak := -1

	for i in land.tree_indices:
		if land.things[i].kind == "oak":
			oak = i
			break

	check(oak >= 0, "Oak exists")

	if oak < 0:
		quit(1)
		return

	var original_wood := world.amount_at(oak, 0.0)
	var original_food := world.acorns_at(oak)

	check(original_wood > 0.0, "Initial wood")
	check(original_food > 0.0, "Initial acorns")

	var eaten := world.take_food(land, oak, 0.5)

	check(
		is_equal_approx(eaten, 0.5),
		"Acorn consumption"
	)

	check(
		is_equal_approx(world.amount_at(oak, 0.0), original_wood),
		"Eating does not consume wood"
	)

	var food_after := world.acorns_at(oak)

	world.spend_amount(oak, 0.5)

	check(
		is_equal_approx(world.acorns_at(oak), food_after),
		"Wood gathering does not consume food"
	)

	var wood_after := world.amount_at(oak, 0.0)

	var restored := Simulation.from_json(sim.to_json())

	check(restored != null, "Save loading")

	if restored != null:
		check(
			is_equal_approx(
				restored.world.acorns_at(oak),
				food_after
			),
			"Acorn persistence"
		)

		check(
			is_equal_approx(
				restored.world.amount_at(oak, 0.0),
				wood_after
			),
			"Wood persistence"
		)

		check(
			restored.fingerprint() == sim.fingerprint(),
			"Save fingerprint"
		)

	var taken := world.take_food(land, oak, 10000.0)

	check(
		is_equal_approx(taken, food_after),
		"Cannot overdraw food"
	)

	check(
		world.acorns_at(oak) == 0.0,
		"Food exhausted"
	)

	check(
		world.take_food(land, oak, 1.0) == 0.0,
		"No repeated consumption"
	)

	world.refresh_acorns()

	check(
		is_equal_approx(world.acorns_at(oak), original_food),
		"Harvest restored"
	)

	check(
		is_equal_approx(world.amount_at(oak, 0.0), wood_after),
		"Harvest does not regenerate wood"
	)

	var old_data := world.to_dict()
	old_data.erase("acorn_amounts")

	var legacy := WorldState.from_dict(old_data)

	check(
		is_equal_approx(
			legacy.acorns_at(oak),
			WorldState.ACORN_CAPACITY
		),
		"Legacy format compatibility"
	)

	var origin := world.people[0].pos
	var reach := land.reachable_from(origin, ["thirst"])
	var start_cell := int(reach.start_cell)

	land.reachable_from(origin, ["warmth"])

	check(
		land.build_path(reach, start_cell, origin).is_empty(),
		"Stale path rejected"
	)

	check(
		world.take_food(land, -1, 1.0) == 0.0,
		"Invalid object rejected"
	)

	# Alpha.3: typed targets and interaction safety.

	var person := Human.new(9001, "TargetTest")
	var random := RandomNumberGenerator.new()
	random.seed = 123

	person.food = 20.0
	person.meat = 1.0
	person.dry_meat = 1.0

	HumanActions.start_candidate(person, {
		verb = "eat",
		need = "food",
		item_id = "meat",
		target_kind = "meat",
		target_pos = person.pos,
		stand_pos = person.pos
	}, {}, land, "ai")

	check(person.thing_index == -1, "No fake object index")
	check(person.action_target.is_inventory(), "Inventory target")
	check(person.action_target.item_id == "meat", "Meat target")

	HumanActions.work(person, world, random, 1.0, land)

	check(is_equal_approx(person.food, 25.0), "Fresh food nutrition")
	check(is_equal_approx(person.meat, 0.875), "Fresh food spent")
	check(is_equal_approx(person.dry_meat, 1.0), "Dry food unchanged")

	var person_data := person.to_dict()
	var copy := Human.from_dict(person_data)

	check(copy.action_target.item_id == "meat", "Saved target")
	check(copy.thing_index == -1, "Saved target object index")

	person_data.erase("target_item")
	person_data["thing_index"] = -3

	var old_person := Human.from_dict(person_data)

	check(old_person.action_target.item_id == "dry_meat", "Legacy dry meat")
	check(old_person.thing_index == -1, "Migrated object index")

	var before_food := old_person.food

	HumanActions.work(old_person, world, random, 1.0, land)

	check(is_equal_approx(old_person.food - before_food, 6.5), "Dry nutrition")
	check(is_equal_approx(old_person.dry_meat, 0.875), "Dry food spent")

	person_data["thing_index"] = -2

	var old_fresh := Human.from_dict(person_data)

	check(old_fresh.action_target.item_id == "meat", "Legacy fresh meat")

	var remote := Human.new(9002, "RemoteTest")
	remote.pos = land.things[oak].pos + Vector2(50.0, 0.0)
	remote.stand_pos = remote.pos
	remote.verb = "gather"
	remote.phase = "do"
	remote.work_left = 10

	remote.action_target.configure(
		oak, "", -1, land.things[oak].pos
	)

	var stock_before := world.amount_at(oak, 0.0)

	HumanActions.work(remote, world, random, 1.0, land)

	check(remote.wood == 0.0, "Remote wood rejected")
	check(remote.phase == "idle", "Invalid gathering cancelled")
	check(world.amount_at(oak, 0.0) == stock_before, "Remote stock preserved")

	remote.verb = "eat"
	remote.phase = "do"
	remote.food = 10.0

	remote.action_target.configure(
		oak, "", -1, land.things[oak].pos
	)

	var acorns_before := world.acorns_at(oak)

	HumanActions.work(remote, world, random, 1.0, land)

	check(remote.food == 10.0, "Remote eating rejected")
	check(world.acorns_at(oak) == acorns_before, "Remote food preserved")

	remote.verb = "butcher"
	remote.phase = "do"
	remote.hunt_animal_id = 99999999

	HumanActions.work(remote, world, random, 1.0, land)

	check(remote.meat == 0.0, "Missing carcass rejected")
	check(remote.phase == "idle", "Invalid butcher cancelled")

	remote.verb = "eat"
	remote.phase = "do"
	remote.inventory.add_item("stone", 1.0)
	remote.action_target.configure(-1, "stone", -1, remote.pos)

	HumanActions.work(remote, world, random, 1.0, land)

	check(remote.inventory.amount_of("stone") == 1.0, "Stone is not food")
	check(remote.food == 10.0, "Invalid nutrition rejected")

	print("ALPHA3_TARGET_TESTS_COMPLETE")

	test_prey_options()
	test_perception()
	test_navigation(sim)
	test_spatial()

	if failures == 0:
		print("RESOURCE_TESTS_PASSED")
	else:
		print("RESOURCE_TESTS_FAILED: ", failures)

	quit(0 if failures == 0 else 1)