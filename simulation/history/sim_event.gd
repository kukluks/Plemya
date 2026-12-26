class_name SimEvent extends RefCounted
# Одно событие истории. causes хранит номера событий, из-за которых оно случилось.
# На ступени 5 добавятся место, свидетели и важность.

var id := 0
var tick := 0
var type := &""
var actor := -1                  # id человека, -1 если событие не о человеке
var data := {}
var causes: Array[int] = []

func to_dict() -> Dictionary:
	return {id = id, tick = tick, type = String(type), actor = actor, data = data, causes = causes}

static func from_dict(source: Dictionary) -> SimEvent:
	var event := SimEvent.new()
	event.id = int(source.id)
	event.tick = int(source.tick)
	event.type = StringName(source.type)
	event.actor = int(source.actor)
	event.data = source.data
	for cause: float in source.causes:
		event.causes.append(int(cause))
	return event
