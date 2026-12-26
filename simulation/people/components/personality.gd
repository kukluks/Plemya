extends RefCounted

# Five-factor personality model.
# Independent of temporary emotions, needs and acquired knowledge.

const INITIAL_SPREAD := 0.38
const LAZY_THRESHOLD := -0.32

var openness := 0.0
var conscientiousness := 0.0
var extraversion := 0.0
var agreeableness := 0.0
var neuroticism := 0.0

func generate(world_seed: int, person_id: int) -> void:
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = hash(
		"personality:v1:%s:%s" % [world_seed, person_id]
	)

	openness = sample_trait(local_rng)
	conscientiousness = sample_trait(local_rng)
	extraversion = sample_trait(local_rng)
	agreeableness = sample_trait(local_rng)
	neuroticism = sample_trait(local_rng)

static func sample_trait(random: RandomNumberGenerator) -> float:
	return clampf(
		random.randfn(0.0, INITIAL_SPREAD),
		-1.0,
		1.0
	)

static func clean(value: float) -> float:
	if not is_finite(value):
		return 0.0
	return clampf(value, -1.0, 1.0)

func is_lazy() -> bool:
	return conscientiousness < LAZY_THRESHOLD

func to_dict() -> Dictionary:
	return {
		o = ExactNumbers.encode(openness),
		c = ExactNumbers.encode(conscientiousness),
		e = ExactNumbers.encode(extraversion),
		a = ExactNumbers.encode(agreeableness),
		n = ExactNumbers.encode(neuroticism)
	}

func load_dict(data: Dictionary) -> void:
	openness = clean(ExactNumbers.decode(data.get("o", 0.0)))
	conscientiousness = clean(ExactNumbers.decode(data.get("c", 0.0)))
	extraversion = clean(ExactNumbers.decode(data.get("e", 0.0)))
	agreeableness = clean(ExactNumbers.decode(data.get("a", 0.0)))
	neuroticism = clean(ExactNumbers.decode(data.get("n", 0.0)))