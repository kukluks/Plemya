@tool
class_name Terrain extends RefCounted
# Рельеф карты: река, берега и высоты. Только земля, без предметов и людей.
# Центр карты (0, 0) — поляна под стоянку.

const SIZE := 2000.0             # метров в стороне: карта большая, человек маленький
const HALF := SIZE / 2.0
const WATER_LEVEL := -0.5

var hills := FastNoiseLite.new()
var groves := FastNoiseLite.new()

func _init() -> void:
	hills.seed = 11
	hills.frequency = 0.008
	groves.seed = 5
	groves.frequency = 0.017
	groves.fractal_octaves = 2

func river_x(z: float) -> float:       # где проходит середина реки
	return 11.0 + 18.0 * sin(z * 0.014 + 0.6) + 9.0 * sin(z * 0.031 + 2.0)

func river_half_width(z: float) -> float:
	return 9.5 + 2.5 * sin(z * 0.023 + 1.0)

# Метров от берега. Меньше нуля — в русле.
func from_river(p: Vector2) -> float:
	var bend := (river_x(p.y + 1.0) - river_x(p.y - 1.0)) / 2.0
	var ragged := 1.6 * hills.get_noise_2dv(p * 14.0)   # берег неровный
	return absf(p.x - river_x(p.y)) / sqrt(1.0 + bend * bend) - river_half_width(p.y) + ragged

func height(p: Vector2) -> float:
	var far := smoothstep(45.0, 210.0, p.length())
	var ground := 0.35 + 0.25 * hills.get_noise_2dv(p * 3.0)
	ground += far * (9.0 + 19.0 * hills.get_noise_2dv(p))
	ground = maxf(ground, 0.1)
	return lerpf(-1.8, ground, smoothstep(-3.0, 7.0 + far * 34.0, from_river(p)))

func is_water(p: Vector2) -> bool:
	return height(p) < WATER_LEVEL
