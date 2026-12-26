class_name Habits extends RefCounted
# Привычки человека. Что он уже делал и у него получалось, то он и склонен
# делать снова — без причины он ничего не меняет.
# Привычка слабеет, когда человеку неудобно, больно или холодно:
# тогда он скорее передохнёт или согреется, чем будет делать как всегда.
# А ленивый человек (см. Human.is_lazy) держится за привычку дольше всех.

# Дело закончилось удачно — запомним его как привычку.
static func remember(h: Human, act: String) -> void:
	if act not in ["drink", "eat", "warm", "rest", "hunt", "butcher", "fish", "gather", "fuel", "dry"]:
		return
	if h.habit_verb == act:
		h.habit_count = mini(h.habit_count + 1, 12)
	else:
		h.habit_verb = act
		h.habit_count = 1

# Сколько очков привычка добавляет к оценке дела, когда человек выбирает.
# Чем больше раз дело получалось, тем крепче привычка. Неудобство её разъедает.
static func loyalty(h: Human) -> float:
	if h.habit_count == 0:
		return 0.0
	var bonus := mini(h.habit_count, 8) * 0.8
	if h.is_lazy():
		bonus *= 1.6
	bonus *= 1.0 - BodyNeeds.discomfort(h) * 0.8
	return bonus
