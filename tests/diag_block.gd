extends SceneTree

func _init() -> void:
    WorldView.load_land()
    for seed_value in range(1, 6):
        var sim := Simulation.create(seed_value)
        for i in 2000:
            sim.step()
            for human in sim.world.people:
                if sim.land.is_blocked(human.pos):
                    print("BLOCK seed=", seed_value, " step=", i,
                        " id=", human.get("id"), " verb=", human.get("verb"))
                    quit(1)
                    return
    print("NO BLOCK")
    quit(0)