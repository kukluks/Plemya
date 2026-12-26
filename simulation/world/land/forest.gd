@tool
class_name Forest extends RefCounted
# Что где растёт: лес, кусты и камни, плюс камыш и камни вдоль воды.
# Случайность приходит снаружи с seed 2024: карта одинаковая во всех мирах.

const TREE_GAP := 6.4            # метров между деревьями в густом лесу
const CLEARING := 24.0           # радиус поляны без деревьев

var terrain: Terrain
var taken: Callable              # func(p, gap) -> bool: место занято предметом из сцены

func _init(p_terrain: Terrain, p_taken: Callable) -> void:
	terrain = p_terrain
	taken = p_taken

# Весь саморастущий мир карты одним списком: сначала лес, потом берег.
func grow(rng: RandomNumberGenerator, half: float) -> Array[WorldThing]:
	var grown: Array[WorldThing] = []
	grown.append_array(grow_forest(half - 6.0, rng))
	# Камни и камыш вдоль воды.
	var z := -half + 4.0
	while z < half - 4.0:
		for side: float in [-1.0, 1.0]:
			var edge := terrain.river_x(z) + side * (terrain.river_half_width(z) + rng.randf_range(-0.6, 2.2))
			var luck := rng.randf()
			if luck < 0.34:
				add_thing(grown, "reed", Vector2(edge, z), rng.randf_range(0.7, 1.2), rng)
			elif luck < 0.50:
				add_thing(grown, "rock", Vector2(edge, z), rng.randf_range(0.4, 1.3), rng)
		z += 1.7
	return grown

# Лес: идём по сетке со сдвигом, чтобы деревья не слипались.
func grow_forest(half: float, rng: RandomNumberGenerator) -> Array[WorldThing]:
	var grown: Array[WorldThing] = []
	var row := -half
	while row < half:
		var col := -half
		while col < half:
			var p := Vector2(col + rng.randf_range(-3.0, 3.0), row + rng.randf_range(-3.0, 3.0))
			var luck := rng.randf()
			var age := rng.randf()
			col += TREE_GAP
			var from_middle := p.length()
			if terrain.from_river(p) < 5.0 or from_middle < CLEARING:
				continue
			var thick := terrain.groves.get_noise_2dv(p) + smoothstep(30.0, 100.0, from_middle) * 0.42 - 0.12
			var thing: WorldThing = null
			if luck < clampf(thick * 1.9, 0.015, 0.86):
				# Старых великанов мало, молодых деревьев много: так лес кажется большим.
				thing = make_thing(pick_tree(p, rng), p, lerpf(0.38, 1.45, age * age * 0.55 + age * 0.45), rng)
			elif luck > 0.95:
				thing = make_thing("bush", p, rng.randf_range(0.8, 1.5), rng)
			elif luck > 0.92:
				thing = make_thing("rock", p, lerpf(0.5, 3.4, pow(age, 4.0)), rng)
			if thing:
				grown.append(thing)
		row += TREE_GAP
	return grown

func pick_tree(p: Vector2, rng: RandomNumberGenerator) -> String:
	var cold := terrain.height(p) * 0.06 + terrain.hills.get_noise_2dv(p * 2.0 + Vector2(900, 0)) * 0.9
	if cold + rng.randf_range(-0.2, 0.2) > 0.42:
		return "pine"
	return "birch" if rng.randf() < 0.27 else "oak"

func add_thing(grown: Array[WorldThing], kind: String, p: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	var thing := make_thing(kind, p, size, rng)
	if thing:
		grown.append(thing)

# Возвращает null, если место уже занято предметом, поставленным руками.
func make_thing(kind: String, p: Vector2, size: float, rng: RandomNumberGenerator) -> WorldThing:
	var thing := WorldThing.new()
	thing.kind = kind
	thing.pos = p
	thing.size = size
	thing.turn = rng.randf_range(0.0, TAU)
	thing.look = rng.randf()
	thing.props = ThingProperties.properties_for(kind, size)
	thing.amount = ThingProperties.amount_for(thing.props, thing.look)
	return null if bool(taken.call(p, 1.0)) else thing
