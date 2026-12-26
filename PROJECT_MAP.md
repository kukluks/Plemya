# ASTRASIM: где что лежит

Главное правило одно: **`simulation/` решает, что происходит, `presentation/` показывает, `models/` хранит модели из Blender.** Симуляция про картинки не знает, картинка решения не принимает.

## Хочу изменить — открываю файл

| Что менять | Файл |
|---|---|
| Человек: данные и ход одного тика | `simulation/people/human.gd` |
| Тело: голод, жажда, тепло, усталость, неудобство | `simulation/people/body.gd` |
| Привычки: что получалось, то и делает снова | `simulation/people/habits.gd` |
| Выбор дела: нужда сильнее привычки — меняет дело | `simulation/people/choice.gd` |
| Исполнение дела: дойти и сделать | `simulation/people/actions.gd` |
| Река, берега, высоты земли | `simulation/world/land/terrain.gd` |
| Размер карты, уровень воды | числа `SIZE`, `HALF`, `WATER_LEVEL` в `terrain.gd` |
| Клетка карты (2 м), куда нельзя ступить | `simulation/world/land/map_grid.gd` |
| Дорога: обойти препятствие, дойти до куста | `simulation/world/land/pathfinder.gd` |
| Лес, кусты, камни: гуще, реже, поляна | `simulation/world/land/forest.gd` (`TREE_GAP`, `CLEARING`) |
| Что предмет умеет: Kind → свойства (еда, вода, тепло…) | `simulation/world/land/thing_properties.gd` |
| Один предмет на карте (данные) | `simulation/world/land/world_thing.gd` |
| Карта целиком (собирает кусочки выше) | `simulation/world/land.gd` |
| Сколько ягод в кустах сейчас, запасы мира | `simulation/world/world_state.gd` |
| Уровень каждого костра (0..1), зажечь/подбросить | `simulation/world/world_state.gd` (`fire_at`, `add_fire`), распад — `simulation/simulation.gd` |
| Хижина: укрытие от ветра, место сна | `simulation/world/land.gd` (`from_hut`, `nearest_hut`), модель — узел в `world.tscn` |
| Точные числа в сохранении | `simulation/exact_numbers.gd` |
| Календарь, сезон 90 дней | `simulation/world/world_time.gd` |
| Погода и плодородие по сезонам | `simulation/world/environment.gd` |
| Звери: данные одного зверя и виды | `simulation/animals/animal.gd` |
| Звери: стаи, побег, волки, потомство, туши | `simulation/animals/animals.gd` |
| Звери на экране: клипы Blender — поза по состоянию, код только играет и двигает от метров | `presentation/animals/animal_view.gd` |
| Анимации зверей кишмя: клипы `idle/walk/run/eat/drink/sleep/dead` на пивотах, экспорт в GLB | генератор `../blender_build/build_animals.py`, сцены `models/blender/<вид>.blend` |
| Один тик мира, сохранение-всё | `simulation/simulation.gd` |
| Журнал событий | `simulation/history/event_journal.gd`, `sim_event.gd` |
| Тело человека: модель, позы, перекраска | `presentation/people/human_body.gd` (+ `human.blend` в Blender) |
| Какое движение показать под дело человека | `presentation/human_view.gd` |
| Земля и вода на экране | `presentation/world/ground_view.gd`, шейдеры в `presentation/shaders/` |
| Лес, кусты, камни, трава на экране | `presentation/world/plants_view.gd` |
| Модели из Blender превращаются в игровые (импорт: материалы, листья) | `presentation/world/model_dresser.gd` + `presentation/import_model.gd` |
| Модели в игре: склеить в сетку, картинки | `presentation/world/model_shelf.gd` |
| Своя модель на карте мышью | `world.tscn` (узел Things) — см. README |
| Свет по часам и сезонам | `presentation/world/day_light.gd`, таблица `KEYS` |
| Свет, дым и размер пламени костра по уровню огня | `campfire.tscn`, `presentation/world/fire_light.gd` (`amount`), `WorldView.set_fire` в `presentation/world/world_view.gd` |
| Камера | `presentation/camera_control.gd` |
| Пиксельная картинка | `presentation/pixel_view.gd` (`PIXEL_ROWS`) |
| Панель скорости и кнопок | `presentation/ui/speed_panel.gd` / `.tscn` |
| Точка входа: время гонит, склеивает части | `main.gd` |
| Сохранить и загрузить (файл) | `presentation/game_save.gd` |
| Просвет в листве над человеком | `presentation/leaf_peek.gd` |
| Проверки (F6) | `tests/tests.gd` |
| Годы без окна | `tools/run_headless.gd` |

## Как устроена карта

`land.gd` сам ничего не считает — он собирает карту из шести файлов папки `land/`:

```text
Land
├─ Terrain        река и высоты
├─ Forest         лес и берег (что где растёт)
├─ MapGrid        клетки: вода, "нельзя ступить", откуда пользоваться предметом
└─ MapPathfinder  дорога по клеткам
```

Предметы с карты (`world.tscn`, узел Things) Land получает списком и раздаёт:
свойства из `thing_properties.gd`, места вокруг — в `map_grid.gd`, через лес они
не растут (`forest.gd` спрашивает `is_taken`).

## Потом: C++ и скорость (чтобы не было больно)

- `simulation/` уже не знает про картинку (это стережёт тест в `tests/tests.gd`), поэтому ядро потом можно переписать на C++ куском, не трогая `presentation/`.
- Первыми на C++ просятся горячие места: `pathfinder.gd` вместе с `map_grid.gd` (поиск по клеткам) и выбор дела в `simulation/people/choice.gd`. Они специально лежат отдельно и работают простыми числами и массивами — интерфейс при переносе не расползётся.
- Дорогое не делается каждый тик: поиск дороги запускается только когда человек выбирает дело, и останавливается на ближайшем месте.
- Правило для следующих правок: дело выросло — новый файл по делу или новый раздел с заголовком, а не дописывание в случайное место.

## Порядок чтения кода новичку

1. `GAME_RULES.md` — что за игра и по каким правилам.
2. `main.gd` — дверь в игру.
3. `simulation/simulation.gd` — один тик мира.
4. `simulation/people/human.gd` — голова человека, рядом `body.gd`, `choice.gd`, `actions.gd`, `habits.gd`.
5. `simulation/world/land.gd`, затем папка `land/` сверху вниз по таблице выше.
6. `presentation/` — только после этого: как всё показывается.
