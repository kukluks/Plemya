extends RefCounted

var events: Array = []
var _next_id := 1

func record(type: String, tick: int, actor: int, target: int, data: Dictionary, causes: Array) -> int:
    var e := {
        "id": _next_id,
        "type": type,
        "tick": tick,
        "actor": actor,
        "target": target,
        "data": data,
        "causes": causes.duplicate()
    }
    _next_id += 1
    events.append(e)
    return int(e["id"])

func causes_of(id: int) -> Array:
    for e in events:
        if int(e.get("id", -1)) == id:
            return e.get("causes", [])
    return []

func recent(limit: int) -> Array:
    var start := maxi(0, events.size() - limit)
    return events.slice(start, events.size())

func to_dict() -> Dictionary:
    return {"events": events, "next_id": _next_id}

func load_dict(d: Dictionary) -> void:
    events = d.get("events", [])
    _next_id = int(d.get("next_id", 1))