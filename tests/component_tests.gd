extends SceneTree

const SimProfiler = preload("res://simulation/diagnostics/simulation_profiler.gd")

const Inventory = preload("res://simulation/people/components/inventory.gd")

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

const PersonalityInfluence = preload("res://simulation/people/components/personality_influence.gd")

func test_personality() -> void:
	var a := Human.new(101, "A", 2024)
	var b := Human.new(101, "B", 2024)
	var c := Human.new(102, "C", 2024)
	var d := Human.new(101, "D", 9876)

	check(a.personality != b.personality, "Independent personality")

	check(
		a.personality.to_dict() == b.personality.to_dict(),
		"Personality determinism"
	)

	check(
		a.personality.to_dict() != c.personality.to_dict(),
		"Different person IDs"
	)

	check(
		a.personality.to_dict() != d.personality.to_dict(),
		"Different world seeds"
	)

	var saved_person := Human.from_dict(a.to_dict())

	check(
		saved_person.personality.to_dict() == a.personality.to_dict(),
		"Personality persistence"
	)

	var old_data := a.to_dict()
	old_data.erase("personality")

	var legacy_a := Human.from_dict(old_data)
	var legacy_b := Human.from_dict(old_data)

	check(
		legacy_a.personality.to_dict() == legacy_b.personality.to_dict(),
		"Legacy personality migration"
	)

	a.food = 80.0
	a.thirst = 80.0
	a.energy = 80.0
	a.warmth = 80.0

	var supplies := {verb = "dry", score = 100.0}

	a.personality.conscientiousness = 1.0
	var prepared := PersonalityInfluence.evaluate(a, supplies)

	a.personality.conscientiousness = -1.0
	var careless := PersonalityInfluence.evaluate(a, supplies)

	check(prepared > careless, "Preparation preference")
	check(a.is_lazy(), "Low conscientiousness")

	a.personality.conscientiousness = 1.0
	check(not a.is_lazy(), "High conscientiousness")

	var danger := {
		verb = "hunt",
		target_kind = "boar",
		score = 100.0
	}

	a.personality.neuroticism = 1.0
	var cautious := PersonalityInfluence.evaluate(a, danger)

	a.personality.neuroticism = -1.0
	var bold := PersonalityInfluence.evaluate(a, danger)

	check(bold > cautious, "Risk sensitivity")
	check(bold <= 125.0, "Bounded positive influence")
	check(cautious >= 75.0, "Bounded negative influence")

	a.habit_count = 5
	a.habit_verb = "fish"

	var familiar := {verb = "fish", score = 50.0}

	a.personality.openness = -1.0
	var traditional := PersonalityInfluence.evaluate(a, familiar)

	a.personality.openness = 1.0
	var curious := PersonalityInfluence.evaluate(a, familiar)

	check(traditional > curious, "Habit preference")

	a.food = 2.0

	check(
		PersonalityInfluence.evaluate(a, danger) == 100.0,
		"Emergency preference suppression"
	)

	var negative := {verb = "hunt", score = -10.0}

	check(
		PersonalityInfluence.evaluate(a, negative) == -10.0,
		"Negative utility preserved"
	)

	var lazy_count := 0
	var total_openness := 0.0
	var valid_traits := true

	for i in 1000:
		var person := Human.new(i, "Population", 2024)
		var p := person.personality

		if person.is_lazy():
			lazy_count += 1

		total_openness += p.openness

		for value: float in [
			p.openness,
			p.conscientiousness,
			p.extraversion,
			p.agreeableness,
			p.neuroticism
		]:
			if not is_finite(value) or absf(value) > 1.0:
				valid_traits = false

	check(valid_traits, "Trait ranges")
	check(lazy_count > 0 and lazy_count < 1000, "Population diversity")
	check(absf(total_openness / 1000.0) < 0.1, "Population distribution")

	print("PERSONALITY: Population: 1000")
	print("PERSONALITY: Low conscientiousness: ", lazy_count)
	print("PERSONALITY: Mean openness: ", total_openness / 1000.0)
	print("PERSONALITY: Cautious hunt score: ", cautious)
	print("PERSONALITY: Bold hunt score: ", bold)
	print("PERSONALITY: Prepared score: ", prepared)
	print("PERSONALITY: Careless score: ", careless)
	print("PERSONALITY: Tests complete")

const ActionUtility = preload("res://simulation/people/components/action_utility.gd")

func test_cognition() -> void:
	var a := Human.new(10, "A", 100)
	var b := Human.new(11, "B", 100)

	a.memory.remember("food:3", 2.0, 100)

	check(a.memory.recall("food:3", 100) == 2.0, "Memory recall")
	check(b.memory.recall("food:3", 100) == -1.0, "Private memory")

	var expiry := WorldTime.TICKS_PER_DAY * 3

	check(a.memory.recall("food:3", 100 + expiry) == -1.0, "Memory expiry")
	check(a.memory.confidence("food:3", 100) == 1.0, "Full confidence")
	check(a.memory.confidence("food:3", 101) < 1.0, "Confidence decay")

	a.memory.remember("food:3", 0.0, 110)

	check(a.memory.recall("food:3", 110) == 0.0, "Corrected belief")

	for i in 200:
		a.memory.remember("wood:" + str(i), 1.0, 200 + i)

	check(a.memory.facts.size() == 128, "Bounded memory")

	a.food = 90.0
	a.thirst = 90.0
	a.energy = 90.0
	a.warmth = 90.0

	var candidate := {verb = "fish", score = 100.0}
	var neutral := ActionUtility.evaluate(a, candidate)

	for i in 10:
		a.experience.learn("fish", true)

	var successful := ActionUtility.evaluate(a, candidate)

	check(successful > neutral, "Success increases utility")
	check(b.experience.reliability("fish") == 0.5, "Individual experience")

	for i in 20:
		a.experience.learn("fish", false)

	var failed_score := ActionUtility.evaluate(a, candidate)

	check(failed_score < neutral, "Failure decreases utility")

	a.food = 1.0

	check(
		ActionUtility.evaluate(a, candidate) == 100.0,
		"Emergency learning suppression"
	)

	var restored := Human.from_dict(a.to_dict())

	check(
		restored.memory.to_dict() == a.memory.to_dict(),
		"Memory persistence"
	)

	check(
		restored.experience.to_dict() == a.experience.to_dict(),
		"Experience persistence"
	)

	var legacy := a.to_dict()
	legacy.erase("memory")
	legacy.erase("experience")

	var migrated := Human.from_dict(legacy)

	check(migrated.memory.facts.is_empty(), "Legacy memory")
	check(migrated.experience.outcomes.is_empty(), "Legacy experience")

	print("COGNITION: Memory limit: ", a.memory.facts.size())
	print("COGNITION: Neutral score: ", neutral)
	print("COGNITION: Successful score: ", successful)
	print("COGNITION: Failed score: ", failed_score)

func test_contextual_experience() -> void:
	var a := Human.new(301, "Hunter", 555)
	var b := Human.new(302, "Other", 555)

	a.food = 80.0
	a.thirst = 80.0
	a.energy = 80.0
	a.warmth = 80.0

	var exp_state := a.experience

	check(
		exp_state.estimate("hunt", "boar") == 0.5,
		"Neutral initial hunting experience"
	)

	for i in 12:
		exp_state.learn_context("hunt", "rabbit", true)
		exp_state.learn_context("hunt", "boar", false)

	var rabbit := exp_state.estimate("hunt", "rabbit")
	var boar := exp_state.estimate("hunt", "boar")
	var deer := exp_state.estimate("hunt", "deer")

	check(rabbit > deer, "Successful species preference")
	check(deer > boar, "Unsuccessful species avoidance")
	check(rabbit > boar, "Context separation")

	check(
		b.experience.estimate("hunt", "rabbit") == 0.5,
		"Individual learning"
	)

	var rabbit_option := {
		verb = "hunt",
		target_kind = "rabbit",
		score = 100.0
	}

	var boar_option := {
		verb = "hunt",
		target_kind = "boar",
		score = 100.0
	}

	var rabbit_score := ActionUtility.evaluate(a, rabbit_option)
	var boar_score := ActionUtility.evaluate(a, boar_option)

	check(rabbit_score > boar_score, "Experience affects decisions")

	var restored := Human.from_dict(a.to_dict())

	check(
		restored.experience.to_dict() == exp_state.to_dict(),
		"Context persistence"
	)

	a.food = 2.0

	check(
		ActionUtility.evaluate(a, rabbit_option) == 100.0,
		"Emergency suppresses contextual preference"
	)

	var old := Human.new(303, "Legacy", 555)
	old.experience.learn("hunt", true)

	check(
		old.experience.estimate("hunt", "deer") ==
		old.experience.reliability("hunt"),
		"Legacy general experience fallback"
	)

	var observer := Human.new(304, "Observer", 555)
	observer.verb = "hunt"
	observer.target_kind = "boar"
	observer.source = "ai"
	observer.phase = "seek"
	observer.finish_action(false)

	check(
		observer.experience.estimate("hunt", "boar") < 0.5,
		"Action lifecycle records context"
	)

	var before := observer.experience.to_dict()

	observer.verb = "hunt"
	observer.target_kind = "rabbit"
	observer.source = "player"
	observer.phase = "seek"
	observer.finish_action(true)

	check(
		observer.experience.to_dict() == before,
		"Player command learning policy preserved"
	)

	print("ALPHA8: Rabbit reliability: ", rabbit)
	print("ALPHA8: Boar reliability: ", boar)
	print("ALPHA8: Unknown species reliability: ", deer)
	print("ALPHA8: Rabbit score: ", rabbit_score)
	print("ALPHA8: Boar score: ", boar_score)

func _init() -> void:
	test_contextual_experience()
	test_cognition()
	test_personality()
	var bag := Inventory.new()

	bag.add_item("wood", 3.0)
	bag.add_item("meat", 2.0)

	check(bag.amount_of("wood") == 3.0, "Wood amount")
	check(bag.amount_of("meat") == 2.0, "Meat amount")

	check(bag.take_item("wood", 5.0) == 3.0, "Overdraw")
	check(bag.amount_of("wood") == 0.0, "Negative inventory")
	check(bag.amount_of("meat") == 2.0, "Independent items")

	check(not bag.try_consume("meat", 3.0), "Atomic consumption")
	check(bag.amount_of("meat") == 2.0, "Failed consumption")

	bag.add_item("stone", 10.0)
	bag.add_item("hide", 1.5)

	var restored := Inventory.new()
	restored.load_dict(bag.to_dict())

	check(restored.amount_of("stone") == 10.0, "Stone persistence")
	check(restored.amount_of("hide") == 1.5, "Hide persistence")

	var person := Human.new(1, "Test")
	person.meat = 4.0
	person.inventory.add_item("stone", 2.0)

	check(person.inventory.amount_of("meat") == 4.0, "Legacy property")
	check(person.inventory.amount_of("stone") == 2.0, "New item")

	person.hunt_ticks = 12
	check(person.activity.hunt_ticks == 12, "Activity state")

	var saved := person.to_dict()
	var loaded := Human.from_dict(saved)

	check(loaded.meat == 4.0, "Human meat persistence")
	check(loaded.inventory.amount_of("stone") == 2.0, "Human inventory persistence")
	check(loaded.hunt_ticks == 12, "Human activity persistence")

	saved.erase("inventory")
	var legacy := Human.from_dict(saved)
	check(legacy.meat == 4.0, "Legacy save migration")

	# Alpha.4: independent state components.
	var first := Human.new(1001, "First")
	var second := Human.new(1002, "Second")

	check(first.body != second.body, "Independent bodies")
	check(first.movement != second.movement, "Independent movement")
	check(first.action != second.action, "Independent actions")
	check(first.habits != second.habits, "Independent habits")
	check(first.action_target != second.action_target, "Independent targets")

	first.food = 12.0
	check(first.body.food == 12.0, "Body compatibility setter")

	first.body.food = 21.0
	check(first.food == 21.0, "Body compatibility getter")
	check(second.food == 42.0, "Body isolation")

	first.add_need("food", 200.0)
	check(first.food == 100.0, "Food upper bound")

	first.add_need("food", -400.0)
	check(first.food == 0.0, "Food lower bound")

	first.set_need("food", NAN)
	check(first.food == 0.0, "Invalid need rejected")

	first.pos = Vector2(12.0, 16.0)
	check(first.movement.pos == first.pos, "Position delegation")

	first.path.append(Vector2(4.0, 8.0))
	first.path.append(Vector2(8.0, 12.0))

	check(first.movement.is_moving(), "Active movement")
	check(second.path.is_empty(), "Route isolation")

	first.action.begin_seek(3)

	check(first.phase == "seek", "Seek phase")
	check(first.wait_ticks == 3, "Seek delay")

	first.action.begin_work(8)

	check(first.action.is_working(), "Working phase")
	check(first.work_left == 8, "Work duration")
	check(first.wait_ticks == 0, "Work delay reset")

	first.verb = "eat"
	first.action_target.configure(-1, "meat", -1, first.pos)

	first.meat = 3.5
	first.hunt_ticks = 20
	first.strike_left = 7
	first.fish_caught = true
	first.hurried = true
	first.habit_verb = "drink"
	first.habit_count = 4

	var snapshot := first.to_dict()
	var restored_person := Human.from_dict(snapshot)

	check(restored_person.food == first.food, "Body persistence")
	check(restored_person.pos == first.pos, "Position persistence")
	check(restored_person.path == first.path, "Route persistence")
	check(restored_person.phase == "do", "Action persistence")
	check(restored_person.work_left == 8, "Work persistence")
	check(restored_person.meat == 3.5, "Inventory persistence")
	check(restored_person.habit_count == 4, "Habit persistence")
	check(restored_person.hunt_ticks == 20, "Activity persistence")
	check(restored_person.action_target.item_id == "meat", "Target persistence")

	first.cancel_action()

	check(first.action.is_idle(), "Cancel action")
	check(first.path.is_empty(), "Cancel clears route")
	check(first.path_step == 0, "Cancel clears route step")
	check(not first.hurried, "Cancel clears run state")
	check(first.work_left == 0, "Cancel clears work")
	check(first.wait_ticks == 1, "Cancel cooldown")
	check(first.last_verb == "eat", "Last action tracking")
	check(first.hunt_ticks == 0, "Cancel clears hunt")
	check(first.strike_left == 0, "Cancel clears strike")
	check(not first.fish_caught, "Cancel clears fishing")
	check(first.action_target.item_id == "", "Cancel clears target")
	check(first.habit_count == 4, "Cancellation preserves habit")
	check(first.meat == 3.5, "Cancellation preserves inventory")

	check(restored_person.path.size() == 2, "Restored route isolation")
	check(restored_person.work_left == 8, "Restored action isolation")

	first.habits.reset()

	check(first.habit_count == 0, "Habit reset")
	check(first.habit_verb == "", "Habit verb reset")

	print("ALPHA4_COMPONENT_TESTS_COMPLETE")

	# Alpha.5: deterministic diagnostic counters.
	check(not SimProfiler.enabled, "Profiler disabled by default")

	SimProfiler.reset()
	SimProfiler.begin_tick()
	SimProfiler.record_search(120, 450, 130)
	SimProfiler.record_search(250, 900, 260)

	SimProfiler.tick_people = 500
	SimProfiler.tick_animals = 100
	SimProfiler.tick_environment = 50

	SimProfiler.end_tick(42, 650)

	check(SimProfiler.searches == 2, "Search count")
	check(SimProfiler.cells == 1350, "Cell count")
	check(SimProfiler.navigation_us == 370, "Navigation time")
	check(SimProfiler.max_cells == 900, "Maximum cells")
	check(SimProfiler.max_search_us == 250, "Maximum search")
	check(SimProfiler.wide_searches == 1, "Wide searches")
	check(SimProfiler.worst_tick == 42, "Worst tick number")
	check(SimProfiler.worst_people == 500, "Worst people")
	check(SimProfiler.worst_navigation == 370, "Worst navigation")

	SimProfiler.begin_tick()
	SimProfiler.end_tick(43, 100)

	check(SimProfiler.worst_tick == 42, "Worst tick retained")
	check(SimProfiler.tick_cells == 0, "Tick reset")

	SimProfiler.reset()

	check(SimProfiler.cells == 0, "Counters reset")
	check(SimProfiler.worst_us == 0, "Maximum reset")
	check(SimProfiler.searches == 0, "Search reset")

	print("ALPHA5_PROFILER_TESTS_COMPLETE")

	if failures == 0:
		print("ALL COMPONENT TESTS PASSED")
	else:
		print("FAILED TESTS: ", failures)

	quit(0 if failures == 0 else 1)