@tool
class_name ThingProperties extends RefCounted
# Свойства предметов: что они умеют, а не только как называются.
# Общие правила потом смотрят на эти числа: вода поит, еда корми́т, костёр греет.
# Новую модель человек поймёт, если её Kind попадёт в таблицу (bush, campfire, spring…).
# Сезонность еды смотрит choice.gd: жёлуди бывают только осенью, ягоды зимой мёрзнут.

static func properties_for(kind: String, size: float) -> Dictionary:
	var aliases := {stone = "rock", stick = "wood", branch = "wood", log = "wood"}
	var key: String = str(aliases.get(kind, kind))
	var table := {
		campfire = {heat = 1.0, light = 1.0, reach = 3.2},
		bush = {food = 0.85, reach = 2.4, amount = 3.0},
		oak = {wood = 1.0, hard = 0.65, food = 0.5, reach = 2.2, amount = 10.0},   # осенью под дубом — жёлуди
		birch = {wood = 0.8, hard = 0.5, reach = 2.2, amount = 8.0},
		pine = {wood = 0.9, hard = 0.55, reach = 2.2, amount = 9.0},
		rock = {hard = 0.9, sharp = 0.3, heavy = 0.8, reach = 2.2, amount = 5.0},
		wood = {wood = 0.7, hard = 0.35, reach = 1.8, amount = 2.0},
		hut = {shelter = 0.8, rest = 0.7, reach = 3.5},
		spring = {water = 1.0, reach = 2.2},
		pond = {water = 1.0, reach = 2.2},
		well = {water = 1.0, reach = 2.2},
	}
	var props: Dictionary = (table.get(key, {}) as Dictionary).duplicate()
	props["reach"] = float(props.get("reach", 2.2))
	if key == "rock":
		props["amount"] = float(props.get("amount", 0.0)) * size
	return props

static func amount_for(props: Dictionary, look: float) -> float:
	return float(props.get("amount", 0.0)) * (0.75 + 0.5 * look)
