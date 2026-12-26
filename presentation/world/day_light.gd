@tool
class_name DayLight extends Node3D
# Солнце, луна, цвет теней и неба по времени суток. Краски года тоже здесь.

# час: [цвет света, сила света, цвет теней, сила теней, цвет неба]
const KEYS := [
	[0.0, Color(0.60, 0.72, 0.96), 0.42, Color(0.36, 0.43, 0.63), 0.42, Color(0.10, 0.13, 0.22)],
	[4.6, Color(0.60, 0.72, 0.96), 0.36, Color(0.38, 0.43, 0.63), 0.45, Color(0.13, 0.15, 0.25)],
	[5.7, Color(0.90, 0.60, 0.55), 0.05, Color(0.54, 0.50, 0.70), 0.60, Color(0.46, 0.40, 0.52)],
	[6.3, Color(1.0, 0.60, 0.40), 1.00, Color(0.58, 0.54, 0.74), 0.64, Color(0.64, 0.54, 0.62)],
	[7.2, Color(1.0, 0.78, 0.54), 1.25, Color(0.58, 0.60, 0.76), 0.60, Color(0.72, 0.70, 0.74)],
	[10.0, Color(1.0, 0.94, 0.82), 0.92, Color(0.56, 0.65, 0.80), 0.50, Color(0.66, 0.78, 0.84)],
	[14.5, Color(1.0, 0.95, 0.84), 0.92, Color(0.56, 0.65, 0.80), 0.50, Color(0.66, 0.78, 0.84)],
	[17.3, Color(1.0, 0.76, 0.46), 1.20, Color(0.57, 0.56, 0.74), 0.60, Color(0.72, 0.66, 0.68)],
	[18.7, Color(1.0, 0.50, 0.30), 1.15, Color(0.56, 0.48, 0.72), 0.66, Color(0.62, 0.46, 0.56)],
	[19.6, Color(0.90, 0.50, 0.50), 0.05, Color(0.44, 0.44, 0.70), 0.60, Color(0.32, 0.28, 0.44)],
	[21.0, Color(0.60, 0.72, 0.96), 0.42, Color(0.36, 0.43, 0.63), 0.42, Color(0.10, 0.13, 0.22)],
	[24.0, Color(0.60, 0.72, 0.96), 0.42, Color(0.36, 0.43, 0.63), 0.42, Color(0.10, 0.13, 0.22)],
]
const SUNRISE := 5.7
const SUNSET := 19.0
const CALM_HOUR := 9.5           # свет на скоростях x64 и x256, где сутки мелькали бы как вспышки

var sun: DirectionalLight3D
var air := Environment.new()
var calm := 0.0                  # 0 = настоящее время суток, 1 = ровный дневной свет
var clouds := Vector2.ZERO

func _ready() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	air.background_mode = Environment.BG_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var holder := WorldEnvironment.new()
	holder.environment = air
	add_child(holder)

# hour 0..24, year 0..4 (0 весна, 1 лето, 2 осень, 3 зима), fast — мир на x64 или x256.
func refresh(hour: float, year: float, fast: bool, delta: float) -> float:
	calm = move_toward(calm, 1.0 if fast else 0.0, delta * 1.5)
	var now := mix_keys(hour).lerp_to(mix_keys(CALM_HOUR), calm)
	sun.light_color = now.sun
	sun.light_energy = now.sun_power
	air.ambient_light_color = now.shade
	air.ambient_light_energy = now.shade_power
	air.background_color = now.sky
	RenderingServer.global_shader_parameter_set("sky_color", Vector3(now.sky.r, now.sky.g, now.sky.b))
	place_sun(lerpf(hour, CALM_HOUR, calm), year)
	paint_season(year)
	clouds += delta * Vector2(0.0022, 0.0013)
	RenderingServer.global_shader_parameter_set("cloud_shift", clouds)
	return clampf(1.0 - (now.sky.get_luminance() - 0.15) / 0.5, 0.0, 1.0)   # насколько темно

class Shade extends RefCounted:
	var sun: Color
	var sun_power: float
	var shade: Color
	var shade_power: float
	var sky: Color
	func lerp_to(other: Shade, t: float) -> Shade:
		var out := Shade.new()
		out.sun = sun.lerp(other.sun, t)
		out.sun_power = lerpf(sun_power, other.sun_power, t)
		out.shade = shade.lerp(other.shade, t)
		out.shade_power = lerpf(shade_power, other.shade_power, t)
		out.sky = sky.lerp(other.sky, t)
		return out

func mix_keys(hour: float) -> Shade:
	var i := 0
	while i < KEYS.size() - 2 and hour >= KEYS[i + 1][0]:
		i += 1
	var t := inverse_lerp(KEYS[i][0], KEYS[i + 1][0], hour)
	return read_key(KEYS[i]).lerp_to(read_key(KEYS[i + 1]), clampf(t, 0.0, 1.0))

func read_key(key: Array) -> Shade:
	var out := Shade.new()
	out.sun = key[1]
	out.sun_power = key[2]
	out.shade = key[3]
	out.shade_power = key[4]
	out.sky = key[5]
	return out

func place_sun(hour: float, year: float) -> void:
	var day := hour > SUNRISE and hour < SUNSET + 0.6
	var path := inverse_lerp(SUNRISE, SUNSET, hour) if day else fposmod(hour - SUNSET - 0.6, 24.0) / (24.0 - SUNSET - 0.6 + SUNRISE)
	path = clampf(path, 0.0, 1.0)
	var top := 58.0 if day else 48.0
	if day:                      # зимой солнце ниже, тени длиннее
		top -= 24.0 * smoothstep(2.6, 3.2, year) * (1.0 - smoothstep(3.8, 4.0, year))
	var high := deg_to_rad(maxf(13.0, sin(path * PI) * top))
	var turn := deg_to_rad(lerpf(75.0, -105.0, path))
	sun.rotation = Vector3(-high, turn, 0)

func paint_season(year: float) -> void:
	var fall := smoothstep(1.8, 2.35, year) * (1.0 - smoothstep(3.3, 3.6, year))   # уходит под снегом
	var foliage := (1.0 - smoothstep(2.45, 3.0, year)) + smoothstep(3.86, 3.99, year)
	var white := smoothstep(2.95, 3.25, year) * (1.0 - smoothstep(3.72, 3.92, year))
	var fresh := maxf(1.0 - smoothstep(0.8, 1.2, year), smoothstep(3.86, 3.99, year))
	RenderingServer.global_shader_parameter_set("autumn", fall)
	RenderingServer.global_shader_parameter_set("leaves", foliage)
	RenderingServer.global_shader_parameter_set("snow", white)
	RenderingServer.global_shader_parameter_set("spring", fresh)
