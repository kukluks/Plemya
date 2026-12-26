class_name Human extends RefCounted
# Один человек из симуляции: только его данные и общий ход одного тика.
# Тело меняется само (body.gd), дело человек выбирает по нуждам и привычкам
# (choice.gd и habits.gd), а выбранное дело исполняют actions.gd.
# Картинка тут не нужна: если выключить экран, человек живёт точно так же.

const STEP := 2.0                # метров за тик обычным шагом
const RUN_STEP := 3.2            # бегом, когда потребность совсем острая
const WALK_AREA := 34.0          # если всё хорошо, бродить не дальше этого от центра

const BodyComponent = preload("res://simulation/people/components/body_state.gd")
var body := BodyComponent.new()

const MovementComponent = preload("res://simulation/people/components/movement_state.gd")
var movement := MovementComponent.new()

const ActionComponent = preload("res://simulation/people/components/action_state.gd")
var action := ActionComponent.new()

const HabitComponent = preload("res://simulation/people/components/habit_state.gd")
var habits := HabitComponent.new()

const PersonalityComponent = preload("res://simulation/people/components/personality.gd")

const MemoryComponent = preload("res://simulation/people/components/human_memory.gd")
const ExperienceComponent = preload("res://simulation/people/components/experience.gd")

var memory := MemoryComponent.new()
var experience := ExperienceComponent.new()

var personality := PersonalityComponent.new()

var id := 0
var name := ""
var pos: Vector2:
	get:
		return movement.pos
	set(value):
		movement.pos = value
var prev_pos: Vector2:
	get:
		return movement.prev_pos
	set(value):
		movement.prev_pos = value
var facing: float:
	get:
		return movement.facing
	set(value):
		movement.facing = value

# Потребности: 0 = совсем плохо, 100 = всё хорошо.
var food: float:
	get:
		return body.food
	set(value):
		body.food = value
var thirst: float:
	get:
		return body.thirst
	set(value):
		body.thirst = value
var energy: float:
	get:
		return body.energy
	set(value):
		body.energy = value
var warmth: float:
	get:
		return body.warmth
	set(value):
		body.warmth = value
var health: float:
	get:
		return body.health
	set(value):
		body.health = value
var age_ticks: int:
	get:
		return body.age_ticks
	set(value):
		body.age_ticks = value

# Что человек сейчас делает. phase: idle (думает/ждёт) | seek (идёт) | do (занят делом)
var phase: String:
	get:
		return action.phase
	set(value):
		action.phase = value
var verb: String:
	get:
		return action.verb
	set(value):
		action.verb = value
var need_name: String:
	get:
		return action.need_name
	set(value):
		action.need_name = value
var source: String:
	get:
		return action.source
	set(value):
		action.source = value
var target_kind: String:
	get:
		return action.target_kind
	set(value):
		action.target_kind = value
const TargetComponent = preload("res://simulation/people/components/action_target.gd")

var action_target: TargetComponent:
	get:
		return action.target

var thing_index: int:
	get:
		return action_target.object_index
	set(value):
		action_target.object_index = value

var target_pos: Vector2:
	get:
		return action_target.position
	set(value):
		action_target.position = value

var stand_pos: Vector2:
	get:
		return movement.stand_pos
	set(value):
		movement.stand_pos = value
var path: Array[Vector2]:
	get:
		return movement.path
	set(value):
		movement.path = value
var path_step: int:
	get:
		return movement.path_step
	set(value):
		movement.path_step = value
var wait_ticks: int:
	get:
		return action.wait_ticks
	set(value):
		action.wait_ticks = value
var work_left: int:
	get:
		return action.work_left
	set(value):
		action.work_left = value
var hurried: bool:
	get:
		return movement.hurried
	set(value):
		movement.hurried = value
var last_verb: String:
	get:
		return action.last_verb
	set(value):
		action.last_verb = value
var last_choice: Dictionary = {} # последнее решение и его причина (для проверки, не для игрока)
var why := ""                     # причина последнего решения простыми словами
var pending_command: Dictionary = {}  # намерение игрока, ждёт своей очереди

# Привычка: дело, которое уже получалось. Человек делает его снова,
# пока не появится причина поменять (см. habits.gd).
var habit_verb: String:
	get:
		return habits.habit_verb
	set(value):
		habits.habit_verb = value
var habit_count: int:
	get:
		return habits.habit_count
	set(value):
		habits.habit_count = value

# Несёное мясо в рационах и охота: кого гоним и когда можно ударить снова.
const InventoryComponent = preload("res://simulation/people/components/inventory.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const ActivityComponent = preload("res://simulation/people/components/activity_state.gd")
const EmotionComponent = preload("res://simulation/people/components/emotion_state.gd")
const RelationshipsComponent = preload("res://simulation/people/components/relationships.gd")

var inventory := InventoryComponent.new()
var activity := ActivityComponent.new()
var emotion := EmotionComponent.new()
var relationships := RelationshipsComponent.new()

# Compatibility properties for existing gameplay and UI.
var meat: float:
	get:
		return inventory.amount_of("meat")
	set(value):
		inventory.set_amount("meat", value)

var dry_meat: float:
	get:
		return inventory.amount_of("dry_meat")
	set(value):
		inventory.set_amount("dry_meat", value)

var wood: float:
	get:
		return inventory.amount_of("wood")
	set(value):
		inventory.set_amount("wood", value)

var hunt_animal_id: int:
	get:
		return activity.hunt_animal_id
	set(value):
		activity.hunt_animal_id = value

var strike_left: int:
	get:
		return activity.strike_left
	set(value):
		activity.strike_left = value

var hunt_ticks: int:
	get:
		return activity.hunt_ticks
	set(value):
		activity.hunt_ticks = value

var fish_caught: bool:
	get:
		return activity.fish_caught
	set(value):
		activity.fish_caught = value

var wide_search_at := -100000      # когда широкий поиск дороги был в последний раз (age_ticks)
var wide_search_pos := Vector2.INF # откуда он был: пока рядом, широкий поиск не повторяем

func _init(new_id: int, new_name: String, world_seed: int = 0) -> void:
	id = new_id
	name = new_name
	personality.generate(world_seed, new_id)

# Compatibility accessor for existing habit rules.
func is_lazy() -> bool:
	return personality.is_lazy()

# --- Потребности: простые числа от 0 до 100 ---
func get_need(need: String) -> float:
	if need == "wood":
		return inventory.amount_of("wood")
	return body.need_value(need)

func set_need(need: String, value: float) -> void:
	body.set_need(need, value)

func add_need(need: String, delta: float) -> void:
	body.add_need(need, delta)

func command(intent: Dictionary) -> void:
	var copy := {verb = str(intent.get("verb", "wander")), source = str(intent.get("source", "player"))}
	if intent.has("pos"):
		var raw: Variant = intent.pos
		if raw is Vector2:
			var p: Vector2 = raw
			copy.pos = [p.x, p.y]
		elif raw is Array and raw.size() == 2:
			copy.pos = raw
	pending_command = copy
	wait_ticks = 0

# --- Один тик человека ---
func update(land: Land, world: WorldState, rng: RandomNumberGenerator, hour: float, cold := 1.0, season := 0, fish_factor := 1.0) -> void:
	movement.prev_pos = movement.pos
	body.age_ticks += 1
	BodyNeeds.live(self, land, world, hour, cold)
	match action.phase:
		"seek":
			HumanActions.seek(self, land, world, rng)
		"do":
			HumanActions.work(self, world, rng, fish_factor, land)
		_:
			if wait_ticks > 0:
				wait_ticks -= 1
			else:
				var view := AgentView.new(self, world, land)
				view.observe_surroundings()
				ActionChoice.decide(self, land, view, rng, season, fish_factor)

# Дело кончилось. Удачное дело становится привычкой, неудачное — нет:
# пустой куст привычкой не станет, человек пойдёт искать другой.
func finish_action(ok := true) -> void:
	if not action.is_idle() and action.source == "ai":
		experience.learn_context(action.verb, action.target_kind, ok)
	if ok:
		Habits.remember(self, action.verb)

	action.finish()
	activity.reset()
	movement.clear_route()

func cancel_action() -> void:
	finish_action(false)

func face_toward(point: Vector2) -> void:
	movement.face_point(point)

func pending_copy() -> Dictionary:
	var copy := pending_command.duplicate()
	if copy.has("pos") and copy.pos is Array:
		var arr: Array = (copy.pos as Array).duplicate()
		if arr.size() == 2:
			arr[0] = ExactNumbers.encode(ExactNumbers.decode(arr[0]))
			arr[1] = ExactNumbers.encode(ExactNumbers.decode(arr[1]))
		copy.pos = arr
	return copy

func to_dict() -> Dictionary:
	return {
		id = id, name = name, pos = [ExactNumbers.encode(pos.x), ExactNumbers.encode(pos.y)], facing = ExactNumbers.encode(facing),
		food = ExactNumbers.encode(food), thirst = ExactNumbers.encode(thirst), energy = ExactNumbers.encode(energy), warmth = ExactNumbers.encode(warmth), health = ExactNumbers.encode(health),
		age_ticks = age_ticks, phase = phase, verb = verb, need_name = need_name, source = source,
		target_kind = target_kind, thing_index = thing_index, target_item = action_target.item_id,
		target_pos = [ExactNumbers.encode(target_pos.x), ExactNumbers.encode(target_pos.y)], stand_pos = [ExactNumbers.encode(stand_pos.x), ExactNumbers.encode(stand_pos.y)],
		path = path.map(func(p: Vector2) -> Array: return [ExactNumbers.encode(p.x), ExactNumbers.encode(p.y)]),
		path_step = path_step, wait_ticks = wait_ticks, work_left = work_left, hurried = hurried,
		last_verb = last_verb, last_choice = {}, pending_command = pending_copy(),
		habit_verb = habit_verb, habit_count = habit_count,
		memory = memory.to_dict(), experience = experience.to_dict(), personality = personality.to_dict(), emotion = emotion.to_dict(), relationships = relationships.to_dict(), inventory = inventory.to_dict(), meat = ExactNumbers.encode(meat), dry_meat = ExactNumbers.encode(dry_meat), wood = ExactNumbers.encode(wood), hunt_animal_id = hunt_animal_id, strike_left = strike_left, hunt_ticks = hunt_ticks, fish_caught = fish_caught, wide_search_at = wide_search_at, wide_search_pos = [ExactNumbers.encode(wide_search_pos.x), ExactNumbers.encode(wide_search_pos.y)],
	}

static func from_dict(data: Dictionary) -> Human:
	var human := Human.new(int(data.id), str(data.name))
	if data.get("memory") is Dictionary:
		human.memory.load_dict(data["memory"])

	if data.get("experience") is Dictionary:
		human.experience.load_dict(data["experience"])

	if data.get("personality") is Dictionary:
		human.personality.load_dict(data["personality"])
	if data.get("emotion") is Dictionary:
		human.emotion.load_dict(data["emotion"])
	if data.get("relationships") is Dictionary:
		human.relationships.load_dict(data["relationships"])
	var saved_pos: Array = data.pos
	human.pos = Vector2(ExactNumbers.decode(saved_pos[0]), ExactNumbers.decode(saved_pos[1]))
	human.facing = ExactNumbers.decode(data.get("facing", 0.0))
	human.food = ExactNumbers.decode(data.get("food", 42.0), 42.0)
	human.thirst = ExactNumbers.decode(data.get("thirst", 38.0), 38.0)
	human.energy = ExactNumbers.decode(data.get("energy", 78.0), 78.0)
	human.warmth = ExactNumbers.decode(data.get("warmth", 65.0), 65.0)
	human.health = ExactNumbers.decode(data.get("health", 100.0), 100.0)
	human.age_ticks = int(data.get("age_ticks", 0))
	human.phase = str(data.get("phase", "idle"))
	human.verb = str(data.get("verb", "wander"))
	human.need_name = str(data.get("need_name", "none"))
	human.source = str(data.get("source", "ai"))
	human.target_kind = str(data.get("target_kind", ""))
	human.thing_index = int(data.get("thing_index", -1))
	var target: Array = data.get("target_pos", [0.0, 0.0])
	human.target_pos = Vector2(ExactNumbers.decode(target[0]), ExactNumbers.decode(target[1]))
	var stand: Array = data.get("stand_pos", [human.pos.x, human.pos.y])
	human.stand_pos = Vector2(ExactNumbers.decode(stand[0]), ExactNumbers.decode(stand[1]))
	for point: Array in data.get("path", []):
		human.path.append(Vector2(ExactNumbers.decode(point[0]), ExactNumbers.decode(point[1])))
	human.path_step = int(data.get("path_step", 0))
	human.wait_ticks = int(data.get("wait_ticks", 0))
	human.work_left = int(data.get("work_left", 0))
	human.hurried = bool(data.get("hurried", false))
	human.last_verb = str(data.get("last_verb", ""))
	human.last_choice = (data.get("last_choice", {}) as Dictionary).duplicate()
	human.pending_command = (data.get("pending_command", {}) as Dictionary).duplicate()
	human.habit_verb = str(data.get("habit_verb", ""))
	human.habit_count = int(data.get("habit_count", 0))
	if data.has("inventory") and data["inventory"] is Dictionary:
		human.inventory.load_dict(data["inventory"])
	else:
		human.meat = ExactNumbers.decode(data.get("meat", 0.0))
		human.dry_meat = ExactNumbers.decode(data.get("dry_meat", 0.0))
		human.wood = ExactNumbers.decode(data.get("wood", 0.0))
	human.hunt_animal_id = int(data.get("hunt_animal_id", -1))
	human.action_target.restore(
		human.thing_index,
		str(data.get("target_item", "")),
		human.hunt_animal_id,
		human.target_pos
	)
	human.strike_left = int(data.get("strike_left", 0))
	human.hunt_ticks = int(data.get("hunt_ticks", 0))
	human.fish_caught = bool(data.get("fish_caught", false))
	human.wide_search_at = int(data.get("wide_search_at", -100000))
	var wsp: Array = data.get("wide_search_pos", [INF, INF])
	var wspx := ExactNumbers.decode(wsp[0])
	human.wide_search_pos = Vector2.INF if is_inf(wspx) else Vector2(wspx, ExactNumbers.decode(wsp[1]))
	human.prev_pos = human.pos
	return human
