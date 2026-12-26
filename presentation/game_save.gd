class_name GameSave extends RefCounted
# Файл сохранения: одно место на весь проект. Кто открывает файл и пишет
# JSON — только здесь; main.gd только показывает игроку, что получилось.

const PATH := "user://save.json"

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

static func save(sim: Simulation) -> bool:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return false
	return file.store_string(sim.to_json())

# Нет сохранения или оно битое — возвращает null, игра не падает.
static func load_sim() -> Simulation:
	if not exists():
		return null
	return Simulation.from_json(FileAccess.get_file_as_string(PATH))
