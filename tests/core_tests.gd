extends SceneTree

func _init() -> void:
    WorldView.load_land()
    var sim := Simulation.create(42)
    var h := sim.world.people[0]

    h.emotion.add_fear(0.5)
    assert(h.emotion.fear > 0.0, "fear rises")

    h.relationships.add(7, "trust", 0.6)
    assert(h.relationships.get_relation(7)["trust"] > 0.3, "trust")

    h.memory.remember("food:5", 1.0, 0)
    var c := h.memory.confidence("food:5", 100)
    assert(c > 0.0 and c < 1.0, "confidence decays")

    var saved := h.to_dict()
    var loaded := Human.from_dict(saved)
    assert(is_equal_approx(loaded.emotion.fear, h.emotion.fear), "emotion persistence")
    assert(is_equal_approx(loaded.relationships.get_relation(7)["trust"], 0.6), "trust persistence")

    print("CORE TESTS PASSED")
    quit(0)