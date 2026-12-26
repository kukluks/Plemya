class_name WorldTime extends RefCounted
# Календарь мира. Хранит одно число, номер тика. Остальное считается из него.

const MINUTES_PER_TICK := 6
const TICKS_PER_DAY := 240
const DAYS_PER_SEASON := 90
const SEASONS := ["весна", "лето", "осень", "зима"]
const DAYS_PER_YEAR := 360       # 4 сезона по 90 дней
const TICKS_PER_YEAR := TICKS_PER_DAY * DAYS_PER_YEAR
const START_TICK := 70           # мир начинается в 7 утра

var tick := 0

func day() -> int:               # дней с начала мира, первый день = 0
	@warning_ignore("integer_division")
	return tick / TICKS_PER_DAY

func year() -> int:              # первый год = 1
	@warning_ignore("integer_division")
	return day() / DAYS_PER_YEAR + 1

func season() -> int:            # 0 весна, 1 лето, 2 осень, 3 зима
	@warning_ignore("integer_division")
	return day() % DAYS_PER_YEAR / DAYS_PER_SEASON

# Точный час 0..24. part — доля следующего тика, нужна для плавного солнца.
func hour(part := 0.0) -> float:
	return (tick % TICKS_PER_DAY + part) * 24.0 / TICKS_PER_DAY

# Где мы в году: 0 весна, 1 лето, 2 осень, 3 зима, дробная часть — сколько сезона прошло.
func year_part(part := 0.0) -> float:
	return (tick % TICKS_PER_YEAR + part) / (TICKS_PER_DAY * DAYS_PER_SEASON)

func is_season_start() -> bool:
	return tick % (TICKS_PER_DAY * DAYS_PER_SEASON) == 0

func text() -> String:
	var minutes := tick % TICKS_PER_DAY * MINUTES_PER_TICK
	@warning_ignore("integer_division")
	return "Год %d, %s, день %d, %02d:%02d" % [
		year(), SEASONS[season()], day() % DAYS_PER_SEASON + 1, minutes / 60, minutes % 60]
