@tool
class_name WorldThing extends RefCounted
# Один предмет на карте: дерево, куст, камень. Только данные, без правил:
# чем предмет полезен, решает thing_properties.gd.

var kind: String             # oak, birch, pine, bush, rock, reed, campfire…
var pos: Vector2
var size: float              # 1.0 = обычный размер
var turn: float              # поворот в радианах
var look: float              # 0..1, чтобы предметы немного отличались цветом
var radius := 0.0            # сколько метров вокруг занято
var by_hand := false         # поставлен человеком в world.tscn
var props: Dictionary = {}   # чем предмет полезен: food, heat, water, wood…
var amount := 0.0            # сколько в нём сейчас: ягоды и т.п. (стартовое количество)
