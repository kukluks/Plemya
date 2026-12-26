extends RefCounted

# Temporary state associated with specialized activities.
var hunt_animal_id := -1
var strike_left := 0
var hunt_ticks := 0
var fish_caught := false

func reset_hunt() -> void:
	hunt_animal_id = -1
	strike_left = 0
	hunt_ticks = 0

func reset_fishing() -> void:
	fish_caught = false

func reset() -> void:
	reset_hunt()
	reset_fishing()