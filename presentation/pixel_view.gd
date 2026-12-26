class_name PixelView extends CanvasLayer
# Рисует мир в маленькую картинку и растягивает её без сглаживания.
# Размер пикселя на экране постоянный, поэтому при приближении предмет
# занимает больше пикселей и становится подробнее.
#
# Чтобы зум не рябил, во время движения мир НЕ перерисовывается под каждый
# промежуточный масштаб. Готовая картинка плавно растягивается, как фотография,
# а новая, с другой подробностью, один раз мягко проступает поверх.
#
# look_at_world() разложен на шаги: fit_viewports (размер), place_camera
# (куда смотрит камера), push_globals (шейдеры), layout_screens (картинка).

const PIXEL_ROWS := 400          # примерно столько строк пикселей на весь экран
const FADE := 0.22               # секунд, за сколько новая картинка сменяет старую
const MAX_STRETCH := 1.8         # сильнее не растягиваем, рисуем новую

var pixel := 2                   # сторона одного пикселя картинки в точках экрана
var drawn_tall := 0.0            # для какой высоты обзора (в метрах) нарисована картинка
var stretch := 1.0               # во сколько раз она сейчас растянута, в покое 1
var view := SubViewport.new()
var mirror := SubViewport.new()  # то же самое, увиденное из-под воды: отражение
var camera := Camera3D.new()
var mirror_camera := Camera3D.new()
var outline := MeshInstance3D.new()
var screen := TextureRect.new()
var old_screen := TextureRect.new()   # снимок прежней картинки, пока она тает
var old_center := Vector2.ZERO        # где был центр снимка, в метрах вдоль экрана
var old_meters := 1.0                 # метров в одном его пикселе
var center := Vector2.ZERO            # то же для живой картинки
var meters := 1.0
var last_turn := 0.0
var fade := 0.0                       # 1 = виден только снимок, 0 = только живая картинка

func _init() -> void:
	layer = -1
	for port: SubViewport in [view, mirror]:
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		port.positional_shadow_atlas_size = 2048
		port.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
		port.handle_input_locally = false
	view.own_world_3d = true
	view.mesh_lod_threshold = 0.0    # картинка маленькая, упрощать модели не нужно
	mirror.mesh_lod_threshold = 0.0
	view.audio_listener_enable_3d = true
	for eye: Camera3D in [camera, mirror_camera]:
		eye.projection = Camera3D.PROJECTION_ORTHOGONAL
		eye.near = 0.5
	mirror_camera.cull_mask = 1
	camera.cull_mask = 1 | 2 | 4
	var quad := QuadMesh.new()
	quad.material = Look.material("outline")
	(quad.material as ShaderMaterial).render_priority = 100
	outline.mesh = quad
	outline.layers = 4
	outline.extra_cull_margin = 16000.0
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.position.z = -2.0
	screen = make_sheet()
	old_screen = make_sheet()
	old_screen.visible = false

# Один лист картинки на экране: без сглаживания, со своим шейдером.
func make_sheet() -> TextureRect:
	var sheet := TextureRect.new()
	sheet.stretch_mode = TextureRect.STRETCH_SCALE
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://presentation/shaders/pixel_post.gdshader")
	sheet.material = paint
	return sheet

func _ready() -> void:
	add_child(view)
	view.add_child(mirror)
	view.add_child(camera)
	mirror.add_child(mirror_camera)
	camera.add_child(outline)
	camera.make_current()
	mirror_camera.make_current()
	add_child(screen)
	add_child(old_screen)
	screen.texture = view.get_texture()
	Look.material("water").set_shader_parameter("mirror", mirror.get_texture())

# Ставит камеры и картинку на экране — четыре шага по порядку.
# focus — точка, на которую смотрим, tall — сколько метров видно по высоте сейчас,
# goal_tall — сколько будет видно, когда зум закончится.
func look_at_world(focus: Vector3, turn: float, tilt: float, tall: float, goal_tall: float, delta: float) -> void:
	var window := Vector2(get_window().size)
	var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -tilt)
	var spot := Vector2(focus.dot(basis.x), focus.dot(basis.y))
	fade = maxf(0.0, fade - delta / FADE)

	fit_viewports(window, turn)

	var new_tall := choose_drawn_tall(tall, goal_tall)
	if new_tall != drawn_tall:
		if drawn_tall > 0.0:
			keep_old_picture()
		drawn_tall = new_tall
	stretch = drawn_tall / tall
	meters = drawn_tall / (window.y / pixel)

	var placed: Dictionary = place_camera(basis, focus, spot)
	place_mirror(basis, placed.place)
	push_globals(basis)
	layout_screens(spot, window, tall, placed.dots)

# Шаг 1: размер маленьких видовых экранов под окно. Если размер или поворот
# сменились, старая картинка уже не совпадёт с миром — гасим её.
func fit_viewports(window: Vector2, turn: float) -> void:
	pixel = maxi(2, roundi(window.y / PIXEL_ROWS))
	var size := Vector2i((window / pixel).ceil()) + Vector2i(4, 4)
	if view.size != size or turn != last_turn:
		fade = 0.0
	if view.size != size:
		view.size = size
		mirror.size = size
	last_turn = turn

# Шаг 2: камера движется строго по сетке пикселей, иначе картинка дрожит.
# Остаток меньше пикселя добираем сдвигом готовой картинки.
# Возвращает место камеры и сдвиг узора точек.
func place_camera(basis: Basis, focus: Vector3, spot: Vector2) -> Dictionary:
	var cell := (spot / meters).round()
	center = cell * meters
	var distance := drawn_tall * 1.3 + 40.0
	var shift := center - spot
	var place := focus + basis.z * distance + basis.x * shift.x + basis.y * shift.y
	camera.global_transform = Transform3D(basis, place)
	camera.size = meters * view.size.y
	camera.far = distance * 2.0 + 40.0
	# Узор из точек прибит к миру, а не к экрану, поэтому не мельтешит при движении.
	var dots := Vector2(posmod(int(cell.x), 4), posmod(int(cell.y), 4))
	RenderingServer.global_shader_parameter_set("dot_shift", dots)
	return {place = place, dots = dots}

# Шаг 3: общие числа для шейдеров (куда смотрит свет, толщина контура).
func push_globals(basis: Basis) -> void:
	RenderingServer.global_shader_parameter_set("gaze", -Vector2(basis.z.x, basis.z.z).normalized())
	Look.material("outline").set_shader_parameter("gap", 1.2 + meters * 3.5)

# Шаг 4: картинка на экране, старая поверх неё, пока тает.
func layout_screens(spot: Vector2, window: Vector2, tall: float, dots: Vector2) -> void:
	transform = get_viewport().get_final_transform().affine_inverse()
	lay_out(screen, center, meters, spot, window, tall)
	(screen.material as ShaderMaterial).set_shader_parameter("dots", dots)
	old_screen.visible = fade > 0.0
	if fade > 0.0:
		lay_out(old_screen, old_center, old_meters, spot, window, tall)
		(old_screen.material as ShaderMaterial).set_shader_parameter("alpha", smoothstep(0.0, 1.0, fade))

# Для какой высоты обзора рисовать мир. Картинка должна закрывать весь экран,
# поэтому рисуем не меньше, чем видно сейчас. Меняем как можно реже.
func choose_drawn_tall(tall: float, goal_tall: float) -> float:
	if tall == goal_tall:
		return goal_tall
	if tall > drawn_tall:                    # отдаляемся: сразу берём конечный вид
		return clampf(goal_tall, tall, tall * MAX_STRETCH)
	if drawn_tall > tall * MAX_STRETCH:      # приближаемся: слишком растянуто
		return tall
	return drawn_tall

func keep_old_picture() -> void:
	old_screen.texture = ImageTexture.create_from_image(view.get_texture().get_image())
	old_center = center
	old_meters = meters
	(old_screen.material as ShaderMaterial).set_shader_parameter("dots",
		(screen.material as ShaderMaterial).get_shader_parameter("dots"))
	fade = 1.0

# Кладёт картинку на экран так, чтобы мир на ней оказался на своём месте.
func lay_out(sheet: TextureRect, middle: Vector2, sheet_meters: float, spot: Vector2, window: Vector2, tall: float) -> void:
	var per_meter := window.y / tall
	var scale_now := sheet_meters * per_meter
	var size := sheet.texture.get_size() * scale_now
	var shift := (middle - spot) * per_meter
	var corner := window / 2.0 + Vector2(shift.x, -shift.y) - size / 2.0
	var still := absf(scale_now - roundf(scale_now)) < 0.001
	sheet.position = corner.round() if still else corner
	sheet.size = size
	(sheet.material as ShaderMaterial).set_shader_parameter("zoom", scale_now)

# Отражение: камера, перевёрнутая относительно поверхности воды.
func place_mirror(basis: Basis, place: Vector3) -> void:
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	mirror_camera.global_transform = Transform3D(
		Basis(basis.x, -flip.call(basis.y), flip.call(basis.z)),
		Vector3(place.x, 2.0 * Land.WATER_LEVEL - place.y, place.z))
	mirror_camera.size = camera.size
	mirror_camera.far = camera.far
	var close := drawn_tall < 130.0
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if close else SubViewport.UPDATE_DISABLED
	Look.material("water").set_shader_parameter("mirror_on", close)

# Луч из точки экрана в мир. Пересечение с землёй на высоте y.
func point_on_ground(mouse: Vector2, y := 0.0) -> Vector3:
	var at := (get_viewport().get_final_transform() * mouse - screen.position) / (pixel * stretch)
	var from := camera.project_ray_origin(at)
	var ray := camera.project_ray_normal(at)
	return from + ray * ((y - from.y) / ray.y)
