class_name CameraControl extends Node
# Управление камерой. Хранит, куда смотрим, и плавно догоняет желаемое.

const TILT := deg_to_rad(33.0)
const CLOSEST := 11.0            # метров по высоте экрана
const FARTHEST := 420.0          # дальше карта — каша из пикселей, ближе интереснее
const EDGE := 960.0              # карта теперь 2000 м: ходить можно почти до края

@export var view: PixelView

var goal_focus := Vector2(6, -1)
var goal_turn := deg_to_rad(45.0)
var goal_tall := 26.0
var focus := goal_focus
var turn := goal_turn
var tall := goal_tall
var dragging := false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			dragging = click.pressed
		elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(0.85, click.position)
		elif click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0 / 0.85, click.position)
	elif event is InputEventMouseMotion and dragging:
		var move := event as InputEventMouseMotion
		var before := view.point_on_ground(move.position - move.relative)
		var after := view.point_on_ground(move.position)
		move_by(Vector2(before.x - after.x, before.z - after.z))
		focus = goal_focus
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_Q: goal_turn -= PI / 4.0
			KEY_E: goal_turn += PI / 4.0

# Приближает к тому месту, где стоит мышь.
func zoom(times: float, mouse: Vector2) -> void:
	var old := goal_tall
	goal_tall = clampf(goal_tall * times, CLOSEST, FARTHEST)
	var under := view.point_on_ground(mouse)
	move_by((Vector2(under.x, under.z) - goal_focus) * (1.0 - goal_tall / old))

func move_by(shift: Vector2) -> void:
	goal_focus = (goal_focus + shift).clampf(-EDGE, EDGE)

func _process(delta: float) -> void:
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	move_by(keys.limit_length().rotated(-turn) * goal_tall * delta)
	var soft := 1.0 - exp(-delta * 9.0)
	focus = focus.lerp(goal_focus, soft)
	turn = lerpf(turn, goal_turn, soft)
	tall = lerpf(tall, goal_tall, soft)
	if absf(tall - goal_tall) < goal_tall * 0.004:   # в конце зума встаём ровно, картинка снова 1:1
		tall = goal_tall
	if absf(turn - goal_turn) < 0.002:
		turn = goal_turn
	view.look_at_world(Vector3(focus.x, 0.0, focus.y), turn, TILT, tall, goal_tall, delta)
