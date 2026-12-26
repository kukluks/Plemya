extends RefCounted

var _data: Dictionary = {}

func _entry(other: int) -> Dictionary:
    if not _data.has(other):
        _data[other] = {
            "attachment": 0.0,
            "trust": 0.0,
            "respect": 0.0,
            "resentment": 0.0
        }
    return _data[other]

func get_relation(other: int) -> Dictionary:
    return _entry(other)

func add(other: int, key: String, amount: float) -> void:
    var e := _entry(other)
    e[key] = clampf(float(e.get(key, 0.0)) + amount, -1.0, 1.0)

func to_dict() -> Dictionary:
    var out := {}
    for k in _data:
        var e: Dictionary = _data[k]
        out[str(k)] = {
            "attachment": ExactNumbers.encode(float(e.get("attachment", 0.0))),
            "trust": ExactNumbers.encode(float(e.get("trust", 0.0))),
            "respect": ExactNumbers.encode(float(e.get("respect", 0.0))),
            "resentment": ExactNumbers.encode(float(e.get("resentment", 0.0)))
        }
    return out

func load_dict(d: Dictionary) -> void:
    _data.clear()
    for k in d:
        var e: Dictionary = d[k]
        _data[int(k)] = {
            "attachment": clampf(ExactNumbers.decode(e.get("attachment", 0.0)), -1.0, 1.0),
            "trust": clampf(ExactNumbers.decode(e.get("trust", 0.0)), -1.0, 1.0),
            "respect": clampf(ExactNumbers.decode(e.get("respect", 0.0)), -1.0, 1.0),
            "resentment": clampf(ExactNumbers.decode(e.get("resentment", 0.0)), -1.0, 1.0)
        }