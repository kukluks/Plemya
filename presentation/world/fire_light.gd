class_name FireLight extends OmniLight3D
# Живой свет костра: дрожит и разгорается к ночи. Числа меняются в инспекторе.

@export var day_power := 0.15
@export var night_power := 2.3
@export var day_range := 9.0
@export var night_range := 21.0
## Насколько сильно свет дрожит.
@export_range(0.0, 1.0) var flicker := 0.3

var darkness := 0.0              # 0 днём, 1 ночью. Задаёт WorldView
var amount := 1.0                # насколько костёр горит сейчас (0 погас). Задаёт WorldView
var noise := FastNoiseLite.new()
@onready var home := position

func _ready() -> void:
	noise.frequency = 0.9

func _process(_delta: float) -> void:
	var beat := noise.get_noise_1d(Time.get_ticks_msec() * 0.004)
	var side := noise.get_noise_1d(Time.get_ticks_msec() * 0.003 + 99.0)
	visible = amount > 0.01
	light_energy = lerpf(day_power, night_power, darkness) * (1.0 + beat * flicker) * amount
	omni_range = (lerpf(day_range, night_range, darkness) + beat * 0.8) * (0.35 + 0.65 * amount)
	position = home + Vector3(beat * 0.12, beat * 0.1, side * 0.12)
