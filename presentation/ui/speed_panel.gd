class_name SpeedPanel extends Control
# Дата, скорость, сохранение. Сама ничего не решает, только сообщает сигналами.
# Медленные скорости x0.5 и x0.25 нужны, чтобы спокойно смотреть на человека:
# мир при этом тот же, просто всё движется медленнее на экране.

signal speed_chosen(value: float)
signal save_pressed
signal load_pressed

const SPEEDS := [0.0, 0.25, 0.5, 1.0, 4.0, 16.0, 64.0, 256.0]
const KEYS := [KEY_SPACE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7]

var current := 1.0
var before_pause := 1.0

@onready var time_label: Label = %Time
@onready var message_label: Label = %Message
@onready var speed_buttons: HBoxContainer = %Speeds

func _ready() -> void:
	for i in SPEEDS.size():
		var button := Button.new()
		button.text = "Пауза" if SPEEDS[i] == 0.0 else speed_name(SPEEDS[i])
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(56, 36)
		button.pressed.connect(choose.bind(SPEEDS[i]))
		speed_buttons.add_child(button)
	%Save.pressed.connect(save_pressed.emit)
	%Load.pressed.connect(load_pressed.emit)

# Целые скорости — без хвостика, дробные — как есть: x1, x4, x0.25, x0.5.
static func speed_name(value: float) -> String:
	return ("x%d" % int(value)) if value == int(value) else "x" + str(value)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var i := KEYS.find((event as InputEventKey).physical_keycode)
	if i >= 0:
		choose(SPEEDS[i])

func choose(value: float) -> void:
	if value == 0.0 and current == 0.0:      # повторная пауза возвращает прежнюю скорость
		value = before_pause
	speed_chosen.emit(value)

func show_speed(value: float) -> void:
	current = value
	if value > 0.0:
		before_pause = value
	for i in SPEEDS.size():
		(speed_buttons.get_child(i) as Button).set_pressed_no_signal(SPEEDS[i] == value)

func show_time(text: String) -> void:
	time_label.text = text

func show_message(text: String) -> void:
	message_label.text = text
