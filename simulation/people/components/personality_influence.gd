extends RefCounted

# Personality modifies preferences, not physical capabilities.
# Factors are provisional gameplay parameters.

const MAX_INFLUENCE := 0.25

# [preparation, risk]
const FEATURES := {
	"gather": [0.8, 0.0],
	"fuel": [0.6, 0.0],
	"dry": [1.0, 0.0],
	"hunt": [0.0, 0.7],
	"fish": [0.0, 0.1],
	"butcher": [0.3, 0.1]
}

static func evaluate(h: Human, candidate: Dictionary) -> float:
	var base := float(candidate.get("score", 0.0))

	if base <= 0.0:
		return base

	var person := h.personality
	var verb := str(candidate.get("verb", ""))
	var influence := 0.0

	if FEATURES.has(verb):
		var features: Array = FEATURES[verb]
		var preparation := float(features[0])
		var risk := float(features[1])

		if verb == "hunt" and str(candidate.get("target_kind", "")) == "boar":
			risk = 1.0

		influence += preparation * person.conscientiousness * 0.20
		influence -= risk * person.neuroticism * 0.22

	if h.habit_count > 0 and verb == h.habit_verb:
		influence -= person.openness * 0.10

	var lowest := minf(
		minf(h.food, h.thirst),
		minf(h.energy, h.warmth)
	)

	# Critical survival needs suppress personality preferences.
	var freedom := clampf((lowest - 10.0) / 25.0, 0.0, 1.0)

	influence = clampf(
		influence, -MAX_INFLUENCE, MAX_INFLUENCE
	)

	return base * (1.0 + influence * freedom)