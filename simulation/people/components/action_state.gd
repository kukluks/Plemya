extends RefCounted

var phase := "idle"
var verb := "wander"
var need_name := "none"
var source := "ai"               # намерение выбрал сам человек или игрок
var target_kind := ""
var wait_ticks := 0              # пауза перед ходом: человек поворачивается и смотрит
var work_left := 0               # сколько тиков осталось занятым делом
var last_verb := ""

const Target = preload("res://simulation/people/components/action_target.gd")

var target := Target.new()

func is_idle() -> bool:
	return phase == "idle"

func is_seeking() -> bool:
	return phase == "seek"

func is_working() -> bool:
	return phase == "do"

func begin_work(duration: int) -> void:
	phase = "do"
	work_left = maxi(0, duration)
	wait_ticks = 0

func begin_seek(delay: int = 0) -> void:
	phase = "seek"
	wait_ticks = maxi(0, delay)

func finish() -> void:
	last_verb = verb
	phase = "idle"
	wait_ticks = 1
	work_left = 0
	target.reset()
