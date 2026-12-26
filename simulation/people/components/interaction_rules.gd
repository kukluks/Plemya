extends RefCounted

const STAND_TOLERANCE := 0.72
const BUTCHER_REACH := 3.1

const OBJECT_NEEDS := {
	"eat": "food",
	"gather": "wood",
	"warm": "warmth",
	"fuel": "warmth",
	"dry": "warmth"
}

static func at_stand(h: Human) -> bool:
	return h.movement.at_destination(Land.CELL * STAND_TOLERANCE)

static func object_accessible(h: Human, land: Land, need: String) -> bool:
	var index := h.thing_index
	if index < 0 or index >= land.things.size():
		return false

	if not at_stand(h):
		return false

	if land.is_blocked(h.pos):
		return false

	var cell := land.cell_index(land.cell_of(h.pos))
	var stands: Dictionary = land.stands_by_need.get(need, {})

	if int(stands.get(cell, -1)) != index:
		return false

	var thing := land.things[index]
	var reach := float(thing.props.get("reach", 2.2))

	return h.pos.distance_to(thing.pos) <= reach + 0.01

static func water_accessible(h: Human, land: Land) -> bool:
	if not at_stand(h) or land.is_blocked(h.pos):
		return false

	var cell := land.cell_of(h.pos)

	if land.cell_near_water(cell):
		return true

	if h.verb == "drink":
		return object_accessible(h, land, "thirst")

	return false

static func carcass_accessible(h: Human, world: WorldState) -> bool:
	var animal := AnimalWorld.animal_by_id(world, h.hunt_animal_id)

	if animal == null or animal.removed:
		return false

	if not animal.is_carcass():
		return false

	return h.pos.distance_to(animal.pos) <= BUTCHER_REACH

static func can_work(h: Human, world: WorldState, land: Land) -> bool:
	if h.verb == "eat" and h.action_target.is_inventory():
		return h.inventory.amount_of(h.action_target.item_id) > 0.0

	if h.verb == "butcher":
		return carcass_accessible(h, world)

	if h.verb == "drink" or h.verb == "fish":
		return water_accessible(h, land)

	if not OBJECT_NEEDS.has(h.verb):
		return true

	var need := str(OBJECT_NEEDS[h.verb])

	if not object_accessible(h, land, need):
		return false

	var index := h.thing_index

	match h.verb:
		"eat":
			return world.food_at(land, index) > 0.0
		"gather":
			return world.amount_at(index, 0.0) > 0.0
		"fuel":
			return world.fire_levels.has(index)
		"warm", "dry":
			return world.fire_levels.has(index) and world.fire_at(index) > 0.05

	return true