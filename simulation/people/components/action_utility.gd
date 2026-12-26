extends RefCounted

# Declarative estimates, separate from physical action execution.
# [effort, danger, expected future benefit]

const DEFINITIONS := {
	"drink": [0.02, 0.0, 0.0],
	"eat": [0.03, 0.0, 0.0],
	"rest": [0.0, 0.0, 0.0],
	"warm": [0.01, 0.0, 0.0],
	"gather": [0.35, 0.0, 0.12],
	"fuel": [0.10, 0.0, 0.10],
	"dry": [0.20, 0.0, 0.15],
	"fish": [0.15, 0.02, 0.0],
	"hunt": [0.75, 0.15, 0.05],
	"butcher": [0.30, 0.03, 0.08]
}

static func evaluate(h: Human, candidate: Dictionary) -> float:
	var base := float(candidate.get("score", 0.0))

	if not is_finite(base):
		return 0.0

	if base <= 0.0:
		return base

	var verb := str(candidate.get("verb", ""))
	var definition: Array = DEFINITIONS.get(verb, [0.0, 0.0, 0.0])

	var effort := float(definition[0])
	var danger := float(definition[1])
	var future := float(definition[2])

	var fatigue := clampf(1.0 - h.energy / 100.0, 0.0, 1.0)
	var injury := clampf(1.0 - h.health / 100.0, 0.0, 1.0)

	var target := str(candidate.get("target_kind", ""))
	var experience := h.experience.estimate(verb, target)
	var learned := (experience - 0.5) * 0.36

	var lowest := minf(
		minf(h.food, h.thirst),
		minf(h.energy, h.warmth)
	)

	var freedom := clampf((lowest - 10.0) / 30.0, 0.0, 1.0)

	var cost := effort * fatigue * 0.18
	cost += danger * (0.5 + injury) * 0.20

	cost += danger * h.emotion.fear * 0.30
	cost += effort * h.emotion.stress * 0.15
	var modifier := learned + future * 0.5 - cost
	var ti := int(candidate.get("thing_index", -1))
	if ti >= 0:
		var mkey := str(candidate.get("need", "")) + ":" + str(ti)
		var mconf := h.memory.confidence(mkey, h.age_ticks)
		modifier -= (1.0 - mconf) * 0.20
	var social := float(candidate.get("social", 0.0))
	modifier += social * 0.15
	modifier = clampf(modifier, -0.30, 0.30)

	candidate["experience"] = experience
	candidate["estimated_cost"] = cost
	candidate["future_value"] = future

	return base * (1.0 + modifier * freedom)