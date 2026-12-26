extends RefCounted

enum Kind {
	NONE,
	POSITION,
	WORLD_OBJECT,
	ANIMAL,
	INVENTORY_ITEM
}

var kind: Kind = Kind.NONE
var object_index: int = -1
var animal_id: int = -1
var item_id: String = ""
var position: Vector2 = Vector2.ZERO

func reset() -> void:
	kind = Kind.NONE
	object_index = -1
	animal_id = -1
	item_id = ""
	position = Vector2.ZERO

func configure(index: int, item: String, animal: int, point: Vector2) -> void:
	reset()
	position = point
	if not item.is_empty():
		kind = Kind.INVENTORY_ITEM
		item_id = item
	elif animal >= 0:
		kind = Kind.ANIMAL
		animal_id = animal
	elif index >= 0:
		kind = Kind.WORLD_OBJECT
		object_index = index
	else:
		kind = Kind.POSITION

func restore(index: int, item: String, animal: int, point: Vector2) -> void:
	# Compatibility with saves before alpha.3.
	if index == -2:
		item = "meat"
	elif index == -3:
		item = "dry_meat"
	configure(index, item, animal, point)

func is_inventory() -> bool:
	return kind == Kind.INVENTORY_ITEM

func is_object() -> bool:
	return kind == Kind.WORLD_OBJECT