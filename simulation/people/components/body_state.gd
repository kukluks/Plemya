extends RefCounted

var food := 42.0                 # сытость
var thirst := 38.0               # влага
var energy := 78.0               # бодрость
var warmth := 65.0               # тепло
var health := 100.0              # здоровье: падает, пока какая-то нужда равна нулю
var age_ticks := 0

func need_value(need: String) -> float:
	match need:
		"food": return food
		"thirst": return thirst
		"energy": return energy
		"warmth": return warmth
	return 100.0

func set_need(need: String, value: float) -> void:
	if not is_finite(value):
		return

	var amount := clampf(value, 0.0, 100.0)

	match need:
		"food": food = amount
		"thirst": thirst = amount
		"energy": energy = amount
		"warmth": warmth = amount

func add_need(need: String, amount: float) -> void:
	set_need(need, need_value(need) + amount)
