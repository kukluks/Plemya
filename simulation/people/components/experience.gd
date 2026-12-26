extends RefCounted

const LIMIT := 64
const LEARNING_RATE := 0.15

var outcomes: Dictionary = {}

func learn(verb: String, success: bool) -> void:
	if verb in ["", "wander", "go_to"]:
		return

	if not outcomes.has(verb) and outcomes.size() >= LIMIT:
		return

	var previous := reliability(verb)
	var result := 1.0 if success else 0.0

	outcomes[verb] = lerpf(previous, result, LEARNING_RATE)

func reliability(verb: String) -> float:
	return float(outcomes.get(verb, 0.5))

func to_dict() -> Dictionary:
	var data := {}
	var keys := outcomes.keys()
	keys.sort()

	for key in keys:
		data[key] = ExactNumbers.encode(float(outcomes[key]))

	return data

func load_dict(data: Dictionary) -> void:
	outcomes.clear()

	for key in data:
		if outcomes.size() >= LIMIT:
			break

		var value := ExactNumbers.decode(data[key])

		if is_finite(value):
			outcomes[str(key)] = clampf(value, 0.0, 1.0)

# Specific experience complements general experience.

func learn_context(
	verb: String,
	target: String,
	success: bool
) -> void:
	learn(verb, success)

	if verb != "hunt" or target.is_empty():
		return

	learn(verb + ":" + target, success)

func estimate(verb: String, target: String) -> float:
	var general := reliability(verb)

	if verb != "hunt" or target.is_empty():
		return general

	var key := verb + ":" + target

	if not outcomes.has(key):
		return general

	var specific := reliability(key)

	return lerpf(general, specific, 0.8)
