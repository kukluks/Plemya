class_name HumanView extends Node3D
# Показывает одного человека. Только читает данные, ничего в них не меняет.
# Дело человека само подсказывает движение: пьёт и собирает — наклоняется,
# греется и отдыхает — садится, очень устал — ложится, торопится — бежит.

var human: Human
var last_spot := Vector2.INF
var fitting := -1                # примерка поз клавишей P, -1 = выключена

@onready var body: HumanBody = $Body

func _ready() -> void:
	body.build(human.id)

# blend от 0 до 1: какая часть пути между прошлым и нынешним тиком пройдена.
func refresh(land: Land, blend: float, delta: float) -> void:
	var spot := human.prev_pos.lerp(human.pos, blend)
	var walked := 0.0 if last_spot == Vector2.INF else spot.distance_to(last_spot)
	last_spot = spot
	position = Vector3(spot.x, land.height(spot), spot.y)

	var way := human.pos - human.prev_pos
	# Куда смотреть: по дороге — по движению, на месте — куда повёрнут в симуляции.
	var look_angle := atan2(way.x, way.y) if way.length() > 0.01 else human.facing
	rotation.y = lerp_angle(rotation.y, look_angle, 1.0 - exp(-delta * 10.0))

	if fitting >= 0:
		body.move = fitting as HumanBody.Move
		if walked == 0.0 and HumanBody.STRIDE.has(body.move):
			walked = HumanBody.STRIDE[body.move] * delta      # шагает на месте
	elif human.phase == "do":
		match human.verb:
			"drink":
				body.move = HumanBody.Move.DRINK
			"eat":
				body.move = HumanBody.Move.EAT
			"warm":
				body.move = HumanBody.Move.SIT
			"rest":
				body.move = HumanBody.Move.LIE if human.energy < 18.0 else HumanBody.Move.SIT
			"butcher", "fish":
				body.move = HumanBody.Move.BEND
			_:
				body.move = HumanBody.Move.STAND
	elif way.length() > 0.01:
		body.move = HumanBody.Move.RUN if human.hurried else HumanBody.Move.WALK
	elif human.verb == "hunt":
		body.move = HumanBody.Move.BEND   # стоит над зверем и бьёт
	else:
		body.move = HumanBody.Move.STAND
	body.animate(delta, walked)
	if body.bundle:
		body.bundle.visible = body.move == HumanBody.Move.CARRY or human.wood > 0.3 or human.meat > 0.3 or human.dry_meat > 0.3

# Позы клавишей P можно примерить вручную, но обычно движение выбирает дело.
func show_next_pose() -> void:
	fitting = fitting + 1 if fitting < HumanBody.Move.size() - 1 else -1
