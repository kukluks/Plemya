extends RefCounted

# Причина, по которой выбрано именно это дело, простыми словами.
# Пишется в журнал отладки, чтобы потом можно было ответить «почему он так сделал».
static func cause_for(h: Human, cand: Dictionary) -> String:
	var act := str(cand.get("verb", ""))
	var need := str(cand.get("need", "none"))
	var uncomfortable := BodyNeeds.discomfort(h) > 0.45
	if uncomfortable and act in ["rest", "warm"]:
		return "неудобно: устал или холодно, надо передохнуть"
	if act == "gather":
		return "костёр гаснет, а дров нет: собрать хворост"
	if act == "fuel":
		return "костёр гаснет: подложить дров" if h.warmth >= 35.0 else "холодно: сначала подложить дров в костёр"
	if act == "dry":
		return "мясо испортится: высушить у костра про запас"
	if act == "rest" and str(cand.get("target_kind", "")) == "hut":
		return "устал: в хижине отдых крепче"
	if act == "eat" and str(cand.get("item_id", "")) == "dry_meat":
		return "сушёное мясо из запаса: зима близко"
	if act == "hunt":
		if h.habit_verb == "hunt" and h.habit_count >= 2:
			return "по привычке: охота раньше получалась"
		return "голод: зверь рядом, мясо сытнее ягод"
	if act == "butcher":
		return "нашёл тушу: мясо, пока не испортилось"
	if act == "fish":
		return "рыба у берега: хоть понемногу, зато круглый год"
	if act == "eat" and str(cand.get("item_id", "")) == "meat":
		return "несёное мясо: своё при себе"
	if act == h.habit_verb and h.habit_count >= 2:
		return "по привычке: раньше так делал и получалось"
	if h.habit_count >= 2 and act != h.habit_verb:
		return "привычка больше не помогает: " + word_for(need) + " сильнее"
	if need != "none" and h.get_need(need) < 25.0:
		return word_for(need) + " совсем плохо, надо срочно"
	return word_for(need) + " беспокоит"

static func word_for(need: String) -> String:
	match need:
		"thirst": return "жажда"
		"food": return "голод"
		"warmth": return "холод"
		"energy": return "усталость"
	return "дело"


# Один ли берег реки: река широкая, брода нет, через неё ни человек, ни зверь не пройдут.