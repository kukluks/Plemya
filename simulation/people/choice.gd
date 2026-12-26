class_name ActionChoice extends RefCounted

const ActionUtility = preload("res://simulation/people/components/action_utility.gd")

const PersonalityInfluence = preload("res://simulation/people/components/personality_influence.gd")
const Balance = preload("res://simulation/balance.gd")
const CauseExplainer = preload("res://simulation/people/cause_explainer.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
# Выбор дела. Человек смотрит на свои нужды и выбирает то, что сейчас нужнее
# и выгоднее. Просто так, без причины, он ничего не меняет: старое дело
# получает прибавку за привычку. Причина поменять дело — нужда стала сильнее,
# идти далеко дорого, а если устал, замёрз или болит, то и вовсе не до дел.

# Свободный человек думает, что ему делать. Сюда же приходит намерение игрока:
# оно исполняется точно так же, как собственное решение человека.
static func decide(h: Human, land: Land, view: AgentView, rng: RandomNumberGenerator, season := 0, fish_factor := 1.0) -> void:
	var world: WorldState = view.world
	var forced := h.pending_command.duplicate()
	h.pending_command = {}
	if not forced.is_empty() and HumanActions.start_forced(h, forced, land, world, rng, season):
		return
	# Обычный поиск — недалеко. Когда какая-то нужда совсем острая, смотрим шире:
	# на большой карте до воды может быть далеко, а умирать от жажды нельзя.
	# Сезон сюда же: осенью под дубом жёлуди, в остальное время дубы поиском пропускаются.
	var worst := minf(minf(h.thirst, h.food), minf(h.warmth, h.energy))
	var wanted: Array[String] = ["thirst", "warmth"]
	if h.food < BodyNeeds.threshold_of("food"):
		wanted.append("food")
	if h.wood < Balance.WOOD_TARGET:
		wanted.append("wood")   # дрова ищем всегда, пока охапка не полная
	# Широкий поиск (нужда острая, а рядом ничего) дорогой стоит; повторяем его,
	# только когда человек ушёл далеко от прошлого места или прошли сутки.
	# Широкий поиск: очень голодно/холодно — или огонь гаснет и дров нет поблизости.
	var fire_now := view.known_fire_at(land.fire_indices[0]) if not land.fire_indices.is_empty() else 0.0
	var wide_ok := (worst < Balance.WIDE_SEARCH_URGENT or (fire_now < Balance.FIRE_LOW and h.wood < Balance.WOOD_LOW)) and (h.age_ticks - h.wide_search_at > WorldTime.TICKS_PER_DAY or h.pos.distance_squared_to(h.wide_search_pos) > Balance.WIDE_SEARCH_RETURN_DIST_SQ)
	var perception := h.memory.observe.bind(h.pos, h.age_ticks, land, world)

	var reach := land.reachable_from(
		h.pos, wanted, [], -1,
		Balance.WIDE_SEARCH_STEPS if wide_ok else Balance.NORMAL_SEARCH_STEPS,
		season, {}, perception
	)
	reach["subjective"] = true
	if wide_ok:
		h.wide_search_at = h.age_ticks
		h.wide_search_pos = h.pos
	var amounts: Array = []
	var candidates: Array[Dictionary] = []
	for pair: Array in [["drink", "thirst"], ["eat", "food"], ["warm", "warmth"]]:
		var cand := make_candidate(h, reach, str(pair[0]), str(pair[1]), land, world, false, amounts)
		if not cand.is_empty():
			candidates.append(cand)
	# Костёр может погаснуть: у погасшего греться бессмысленно, дело — дрова.
	var fire_i := -1
	var fire_d := INF
	for i in land.fire_indices:
		var d_fire := h.pos.distance_to(land.things[i].pos)
		if d_fire < fire_d:
			fire_d = d_fire
			fire_i = i
	var fire_level := view.known_fire_at(fire_i) if fire_i >= 0 else 0.0
	if fire_level < Balance.FIRE_OUT:
		for c in candidates.duplicate():
			if str(c.get("verb", "")) == "warm":
				candidates.erase(c)
	if h.energy < BodyNeeds.threshold_of("energy"):
		var rest := {
			verb = "rest", need = "energy", cell = -1, thing_index = -1, target_kind = "",
			target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0,
			benefit = clampf((Balance.REST_ENERGY_TOP - h.energy) / Balance.REST_ENERGY_SPAN, Balance.REST_BENEFIT_MIN, 1.0),
		}
		rest["score"] = score_for(h, rest)
		candidates.append(rest)
		var hut_pos := land.nearest_hut(h.pos)
		if hut_pos != Vector2.INF and h.pos.distance_to(hut_pos) < Balance.HUT_SEARCH_RADIUS:
			var hut_stand := hut_pos + (h.pos - hut_pos).normalized() * 3.4 if h.pos.distance_to(hut_pos) > 0.5 else hut_pos + Vector2(3.4, 0)
			var hut_rest := {verb = "rest", need = "energy", cell = -1, thing_index = -1, target_kind = "hut", target_pos = hut_pos, stand_pos = hut_stand, dist_m = h.pos.distance_to(hut_stand), benefit = float(rest.benefit) * Balance.HUT_BENEFIT_BOOST, hut = true}
			hut_rest["score"] = score_for(h, hut_rest)
			var hut_social := 0.0
			for other in view.nearby_people(hut_pos, Balance.HUT_SOCIAL_RADIUS):
						if other.id == h.id:
									continue
						if other.pos.distance_to(hut_pos) < Balance.HUT_SOCIAL_RADIUS:
									var rel := h.relationships.get_relation(other.id)
									hut_social += float(rel.get("attachment", 0.0)) * Balance.HUT_SOCIAL_FACTOR
									hut_social -= float(rel.get("resentment", 0.0)) * Balance.HUT_SOCIAL_FACTOR
			hut_rest["social"] = clampf(hut_social, -1.0, 1.0)
			candidates.append(hut_rest)
	# Еда бывает разная, и зимой выбор другой: ягод нет, а зверь и рыба — есть.
	# Несёное мясо съедается сразу, тушу рядом — разделать, зверя — догнать.
	var hungry := h.food < BodyNeeds.threshold_of("food")
	if hungry and h.meat > Balance.CARRIED_FOOD_MIN:
		var carried := {verb = "eat", need = "food", cell = -1, thing_index = -1, item_id = "meat", target_kind = "meat", target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0, benefit = clampf(h.meat / Balance.CARRIED_FOOD_SPAN, Balance.CARRIED_BENEFIT_MIN, 1.0)}
		carried["score"] = score_for(h, carried)
		candidates.append(carried)
	elif hungry and h.dry_meat > Balance.CARRIED_FOOD_MIN:
		var stored := {verb = "eat", need = "food", cell = -1, thing_index = -1, item_id = "dry_meat", target_kind = "dry_meat", target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0, benefit = clampf(h.dry_meat / Balance.CARRIED_FOOD_SPAN, Balance.CARRIED_BENEFIT_MIN, 1.0)}
		stored["score"] = score_for(h, stored)
		candidates.append(stored)
	if h.meat < Balance.MEAT_FOR_BUTCHER:
		var carcass := view.known_carcass(Balance.CARCASS_SEARCH_RADIUS)
		if carcass != null and same_bank(land, h.pos, carcass.pos):
			var cut := {verb = "butcher", need = "food", cell = -1, thing_index = -1, target_kind = carcass.species, target_pos = carcass.pos, stand_pos = carcass.pos, dist_m = h.pos.distance_to(carcass.pos), benefit = clampf(carcass.carcass / Balance.CARCASS_MEAT_DIVISOR, Balance.BUTCHER_BENEFIT_MIN, 1.0), animal_id = carcass.id}
			cut["score"] = score_for(h, cut)
			candidates.append(cut)
	if h.food < Balance.HUNT_HUNGRY:
		for prey in view.known_prey():
			var hunt := {
				verb = "hunt",
				need = "food",
				cell = -1,
				thing_index = -1,
				target_kind = prey.species,
				target_pos = prey.pos,
				stand_pos = prey.pos,
				dist_m = h.pos.distance_to(prey.pos),
				benefit = clampf(
					prey.stat("meat") / Balance.PREY_MEAT_DIVISOR, Balance.HUNT_BENEFIT_MIN, 1.0
				) * Balance.HUNT_BENEFIT_SCALE,
				animal_id = prey.id
			}

			hunt["score"] = score_for(h, hunt)
			candidates.append(hunt)
	if hungry:
		var found_all: Dictionary = reach.get("found", {})
		if found_all.has("thirst"):
			var fish_cell := int(found_all.thirst)
			var fish_steps := land.dist_of(reach, fish_cell)
			if fish_steps >= 0:
				var fishing := {verb = "fish", need = "food", cell = fish_cell, thing_index = -1, target_kind = "water", target_pos = reach.get("water_point", h.pos), stand_pos = land.cell_center(land.index_cell(fish_cell)), dist_m = float(fish_steps) * Land.CELL, benefit = Balance.FISH_BENEFIT * fish_factor}
				fishing["score"] = score_for(h, fishing)
				candidates.append(fishing)
	# Дела запаса у костра: дрова, топливо и сушка. Без острой нужды они
	# проигрывают еде и теплу, а когда сыт и тёплый — выгоднее бродить просто так.
	if fire_i >= 0:
		if h.wood < Balance.WOOD_FOR_FUEL and fire_level < Balance.FIRE_TARGET_TOP:
			var gc := make_candidate(h, reach, "gather", "wood", land, world, true, amounts)
			if not gc.is_empty():
				# Чем ниже огонь, тем нужнее дрова; почти пустое дерево рядом не повод
				# смотреть мимо: сама нехватка огня важнее остатка на дереве.
				var gc_benefit := float(gc.get("benefit", 0.5))
				var gc_score := (Balance.FIRE_TARGET_TOP - fire_level) * Balance.GATHER_FIRE_WEIGHT + gc_benefit * Balance.GATHER_BENEFIT_WEIGHT - float(gc.get("dist_m", 0.0)) / Human.STEP * Balance.DISTANCE_PENALTY
				gc_score = minf(gc_score, Balance.GATHER_CAP_HALF if fire_level >= Balance.WOOD_LOW else Balance.GATHER_CAP_LOW)   # дрова важны, но не важнее еды и тепла, пока огонь не гаснет
				if h.warmth < Balance.WIDE_SEARCH_URGENT or fire_level < Balance.FIRE_OUT * 2.0:
					gc_score = maxf(gc_score, Balance.GATHER_EMERGENCY_SCORE)   # замерзает или огонь умирает — костёр это жизнь
				elif h.food < Balance.FOOD_STARVING:
					gc_score *= Balance.GATHER_STARVING_MULT   # голоден сильнее, чем холодно: сначала еда
				gc["score"] = gc_score
				candidates.append(gc)
		if h.wood >= Balance.WOOD_FOR_FUEL and fire_level < Balance.FIRE_FUEL_LIMIT:
			var fc := make_candidate(h, reach, "warm", "warmth", land, world, true, amounts)
			if not fc.is_empty():
				fc["verb"] = "fuel"
				fc["score"] = (Balance.FIRE_FUEL_LIMIT - fire_level) * Balance.FUEL_BASE_WEIGHT + BodyNeeds.urgency_of(h, "warmth") * Balance.FUEL_URGENCY_WEIGHT - float(fc.get("dist_m", 0.0)) / Human.STEP * Balance.DISTANCE_PENALTY
				candidates.append(fc)
		if h.meat >= Balance.MEAT_FOR_DRY and h.dry_meat < Balance.DRY_MEAT_CAP and fire_level > Balance.FIRE_FOR_DRY:
			var dc := make_candidate(h, reach, "warm", "warmth", land, world, true, amounts)
			if not dc.is_empty() and view.known_fire_at(int(dc.thing_index)) > 0.05:
				dc["verb"] = "dry"
				var plan := float([0.7, 0.9, 1.5, 0.8][clampi(season, 0, 3)])
				dc["score"] = 14.0 * float(plan) + h.meat * Balance.CARCASS_MEAT_DIVISOR - float(dc.get("dist_m", 0.0)) / Human.STEP * Balance.DISTANCE_PENALTY
				candidates.append(dc)
	for option in candidates:
		option["base_score"] = float(option.get("score", 0.0))
		option["score"] = PersonalityInfluence.evaluate(h, option)
		option["personality_score"] = option["score"]
		option["score"] = ActionUtility.evaluate(h, option)

	var preserve_routes := false
	for option in candidates:
		if option.get("verb", "") == "butcher" or option.get("hut", false):
			preserve_routes = true
			break
	if preserve_routes:
		for option in candidates:
			var route_cell := int(option.get("cell", -1))
			if route_cell >= 0 and not option.has("path"):
				option["path"] = land.build_path(reach, route_cell, h.pos)
	var started := false
	while not started:
		var best: Dictionary = {}
		for cand in candidates:
			if best.is_empty() or float(cand.score) > float(best.score):
				best = cand
		if best.is_empty() or float(best.get("score", 0.0)) < Balance.MIN_MEANINGFUL_SCORE:
			var cause := "всё не так плохо, можно просто побродить"
			if BodyNeeds.discomfort(h) > Balance.DISCOMFORT_THRESHOLD:
				cause = "устал или замёрз: далеко идти не будет"
			HumanActions.start_wander(h, land, rng, "ai", cause)
			started = true
		elif str(best.get("verb", "")) == "butcher":
			var animal := view.animal_by_id(int(best.get("animal_id", -1)))
			if animal != null and HumanActions.start_at_animal(h, animal, "butcher", land, "ai", CauseExplainer.cause_for(h, best), float(best.get("score", 0.0)), float(best.get("benefit", 0.8))):
				started = true
			else:
				candidates.erase(best)   # туша пропала или до неё не дойти — следующее дело
		elif str(best.get("verb", "")) == "rest" and bool(best.get("hut", false)):
			if HumanActions.start_at_point(h, best.stand_pos, best.target_pos, "rest", "energy", land, "ai", CauseExplainer.cause_for(h, best), float(best.get("score", 0.0)), float(best.get("benefit", 1.0))):
				started = true
			else:
				candidates.erase(best)
		else:
			HumanActions.start_candidate(h, best, reach, land, "ai", CauseExplainer.cause_for(h, best))
			started = true

# Ближайшее достижимое место под нужду: у воды, у куста со ягодами, у костра.
# Если куст уже пустой, дела «есть» тут просто не появится — это и есть причина
# пойти куда-то ещё, а не упрямо стоять у пустого куста.
static func make_candidate(h: Human, reach: Dictionary, act: String, need: String, land: Land, world: WorldState, ignore_threshold: bool, amounts: Array = []) -> Dictionary:
	if not ignore_threshold and h.get_need(need) >= BodyNeeds.threshold_of(need):
		return {}
	var found: Dictionary = reach.get("found", {})
	if not found.has(need):
		return {}
	var cell := int(found[need])
	var steps := land.dist_of(reach, cell)
	if steps < 0:
		return {}
	var thing_index := -1
	var target := h.pos
	var target_kind := "water" if act == "drink" else ""
	var benefit := 1.0
	var stands: Dictionary = land.stands_by_need.get(need, {})
	if stands.has(cell):
		thing_index = int(stands[cell])
		var thing := land.things[thing_index]
		target_kind = thing.kind
		target = thing.pos
		benefit = float(thing.props.get({"drink": "water", "eat": "food", "warm": "heat", "gather": "wood"}[act], 0.0))
		var have := 1.0

		if act == "eat" or act == "gather":
			if reach.get("subjective", false):
				have = h.memory.observe(
					thing_index, need, h.pos, h.age_ticks, land, world
				)
			elif act == "eat":
				have = world.food_at(land, thing_index)
			else:
				have = world.amount_at(thing_index, thing.amount)
		if act == "gather":
			benefit = clampf(have / 2.0, 0.1, 1.0)   # полное дерево лучше огрызка
		if (act == "eat" or act == "gather") and have <= 0.05:
			return {}
	elif act == "drink":
		target = reach.get("water_point", h.pos)
	var cand := {
		verb = act, need = need, cell = cell, thing_index = thing_index, target_kind = target_kind,
		target_pos = target, stand_pos = land.cell_center(land.index_cell(cell)),
		dist_m = float(steps) * Land.CELL, benefit = benefit,
	}
	cand["score"] = score_for(h, cand)
	return cand

# Оценка дела: острота нужды умноженная на пользу, минус дорога.
# Плюс маленькая прибавка за привычку и за то, что только что этим занимался, —
# чтобы человек не метался между двумя почти одинаковыми делами.
# А если болит, холодно или устал, дальняя дорога оценивается хуже.
static func score_for(h: Human, cand: Dictionary) -> float:
	var act := str(cand.get("verb", ""))
	var benefit := float(cand.get("benefit", 0.0))
	var fraction := 0.0
	match act:
		"drink": fraction = benefit * 0.75
		"eat": fraction = benefit * 0.55
		"warm": fraction = benefit * 0.65
		"rest", "butcher", "fish", "hunt": fraction = benefit   # у этих benefit уже с нужным коэффициентом
	var score := BodyNeeds.urgency_of(h, str(cand.get("need", ""))) * fraction * Balance.SCORE_SCALE
	var dist := float(cand.get("dist_m", 0.0))
	score -= dist / Human.STEP * Balance.DISTANCE_PENALTY
	if act == h.last_verb:
		score += Balance.HABIT_LAST_BONUS
	if act == h.habit_verb:
		score += Habits.loyalty(h)
	if h.health < Balance.INJURED_HEALTH and dist > Balance.INJURED_DIST:
		score -= Balance.INJURED_PENALTY    # больно далеко идти
	if h.warmth < Balance.COLD_WARMTH and act != "warm" and dist > Balance.COLD_DIST:
		score -= Balance.COLD_PENALTY    # холодно: сначала согреться, а не топать за тридевять земель
	if h.energy < Balance.TIRED_ENERGY and act != "rest" and dist > Balance.TIRED_DIST:
		score -= Balance.TIRED_PENALTY    # устал: выберет ближнее или передохнёт
	if act == "hunt" and str(cand.get("target_kind", "")) == "boar":
		score -= Balance.BOAR_DANGER_PENALTY   # кабан опасен: бьёт в ответ
	if act == "rest" and h.warmth < Balance.REST_FREEZING_WARMTH:
		score *= Balance.REST_FREEZING_MULT    # замерзающему не до сна: сначала тепло
	if act == "rest" and h.food < Balance.REST_STARVING_FOOD:
		score *= Balance.REST_STARVING_MULT   # голодному не до сна: сначала поесть, потом спать
	return score

static func same_bank(land: Land, a: Vector2, b: Vector2) -> bool:
	return signf(a.x - land.river_x(a.y)) == signf(b.x - land.river_x(b.y))
