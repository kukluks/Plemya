class_name EventJournal extends RefCounted
# Журнал: что случилось и почему. Записи только добавляются.
# В data клади строки и дробные числа. Целые после загрузки станут дробными,
# и отпечаток мира изменится.

var events: Array[SimEvent] = []

func add(tick: int, type: StringName, data := {}, actor := -1, causes: Array[int] = []) -> int:
	var event := SimEvent.new()
	event.id = events.size()
	event.tick = tick
	event.type = type
	event.actor = actor
	event.data = data
	event.causes = causes
	events.append(event)
	return event.id              # номер пригодится как причина следующих событий

func to_array() -> Array:
	return events.map(func(e: SimEvent) -> Dictionary: return e.to_dict())

static func from_array(source: Array) -> EventJournal:
	var journal := EventJournal.new()
	for item: Dictionary in source:
		journal.events.append(SimEvent.from_dict(item))
	return journal
