class_name EnvironmentProvider extends RefCounted
# Погода и плодородие одного года. Симуляция спрашивает тут, а не знает
# про сезоны сама. Варианты MODE — для проверки стыка:
#   "seasons"  своя погода по сезонам (обычный режим)
#   "constant" всегда одно и то же, без зимы
#   "hist"     сюда позже встанет запись из HistSim, пока как seasons
# Порядок сезонов: 0 весна, 1 лето, 2 осень, 3 зима.

const MODE := "seasons"

# Рационов на собирателя в день по сезонам (1.5 / 2.4 / 3.4 / 0.8), осень = 1.
const GROWTH := [0.44, 0.71, 1.0, 0.24]
# Сколько живности держит земля.
const GAME := [1.0, 1.05, 1.15, 0.8]
# Рыба в реке: понемногу круглый год.
const FISH := [0.8, 1.0, 0.9, 0.7]
# Насколько злее холод остывает тело.
const COLD := [0.9, 1.0, 1.15, 1.55]

# Коэффициент среды для сезона 0..3.
func factor_of(table: Array, season: int) -> float:
	if MODE == "constant":
		return 1.0
	return float(table[clampi(season, 0, 3)])

func growth(season: int) -> float:
	return factor_of(GROWTH, season)

func game(season: int) -> float:
	return factor_of(GAME, season)

func fish(season: int) -> float:
	return factor_of(FISH, season)

func cold(season: int) -> float:
	return factor_of(COLD, season)
