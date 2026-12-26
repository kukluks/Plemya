extends RefCounted

# Generic inventory. Amounts are stored per item identifier.
var _items: Dictionary = {}

func amount_of(item: String) -> float:
	return float(_items.get(item, 0.0))

func has_amount(item: String, amount: float) -> bool:
	return is_finite(amount) and amount >= 0.0 and amount_of(item) >= amount

func set_amount(item: String, amount: float) -> void:
	if item.is_empty() or not is_finite(amount):
		return
	if amount <= 0.0:
		_items.erase(item)
	else:
		_items[item] = amount

func add_item(item: String, amount: float) -> float:
	if item.is_empty() or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var next := amount_of(item) + amount
	if not is_finite(next):
		return 0.0
	set_amount(item, next)
	return amount

func take_item(item: String, amount: float) -> float:
	if not is_finite(amount) or amount <= 0.0:
		return 0.0
	var available := amount_of(item)
	var taken := minf(available, amount)
	set_amount(item, available - taken)
	return taken

func try_consume(item: String, amount: float) -> bool:
	if amount <= 0.0 or not has_amount(item, amount):
		return false
	take_item(item, amount)
	return true

func item_ids() -> Array:
	var ids := _items.keys()
	ids.sort()
	return ids

func to_dict() -> Dictionary:
	var data := {}
	for item in item_ids():
		data[item] = ExactNumbers.encode(amount_of(str(item)))
	return data

func load_dict(data: Dictionary) -> void:
	_items.clear()
	for item in data:
		set_amount(str(item), ExactNumbers.decode(data[item]))

func clear() -> void:
	_items.clear()