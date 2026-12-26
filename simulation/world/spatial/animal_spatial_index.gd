extends RefCounted

# Temporary index. Rebuilt before each animal update.
# Original array indices preserve deterministic tie resolution.

const CELL_SIZE := 64.0
const DEFAULT_THRESHOLD := 64

var threshold := DEFAULT_THRESHOLD
var active := false
var buckets: Dictionary = {}
var by_id: Dictionary = {}
var members: Array[Animal] = []

func key_of(pos: Vector2) -> Vector2i:
	return Vector2i(
		floori(pos.x / CELL_SIZE),
		floori(pos.y / CELL_SIZE)
	)

func insert(index: int, key: Vector2i) -> void:
	if not buckets.has(key):
		buckets[key] = []

	var bucket: Array = buckets[key]
	bucket.append(index)

func begin_update(animals: Array[Animal]) -> void:
	finish_update()

	if animals.size() < threshold:
		return

	active = true
	members = animals

	for i in animals.size():
		var animal := animals[i]

		if not by_id.has(animal.id):
			by_id[animal.id] = animal

		insert(i, key_of(animal.pos))

func update_position(index: int, previous: Vector2) -> void:
	if not active:
		return

	var old_key := key_of(previous)
	var new_key := key_of(members[index].pos)

	if old_key == new_key:
		return

	if buckets.has(old_key):
		var bucket: Array = buckets[old_key]
		bucket.erase(index)

		if bucket.is_empty():
			buckets.erase(old_key)

	insert(index, new_key)

func query(origin: Vector2, radius: float) -> Array[Animal]:
	var result: Array[Animal] = []

	if not active:
		return result

	var r := absf(radius) + 0.001
	var low := key_of(origin - Vector2(r, r))
	var high := key_of(origin + Vector2(r, r))
	var area := (high.x - low.x + 1) * (high.y - low.y + 1)

	if area > members.size():
		return members

	var indices: Array[int] = []

	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var key := Vector2i(x, y)

			if not buckets.has(key):
				continue

			var bucket: Array = buckets[key]

			for index: int in bucket:
				indices.append(index)

	indices.sort()

	for index in indices:
		result.append(members[index])

	return result

func lookup(animal_id: int) -> Animal:
	return by_id.get(animal_id, null)

func finish_update() -> void:
	active = false
	buckets.clear()
	by_id.clear()
	members = []