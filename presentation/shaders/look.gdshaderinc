// Общий вид всех поверхностей: ступеньки света, тени облаков, краски сезонов.
// Правишь здесь — меняется весь мир сразу.

global uniform float autumn;        // 0..1, сколько осени в красках
global uniform float leaves;        // 0..1, сколько листвы на деревьях
global uniform float snow;          // 0..1, сколько снега лежит
global uniform float spring;        // 0..1, свежая зелень и цветы
global uniform vec3 sky_color;       // цвет неба, его видно в воде
global uniform vec2 dot_shift;       // сдвиг точечного узора вместе с миром
global uniform vec2 cloud_shift;    // куда уплыли облака
global uniform vec2 gaze;            // в какую сторону смотрит камера
global uniform vec4 peek;            // человек под кронами: где он и радиус просвета

const float LIGHT_STEPS = 5.0;      // меньше ступеней = грубее свет

float bayer(vec2 frag) {            // узор 4x4, даёт «пиксельный» переход между ступенями
	ivec2 p = ivec2(frag + vec2(dot_shift.x, 4.0 - dot_shift.y)) & ivec2(3);
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[p.y * 4 + p.x]) + 0.5) / 16.0;
}

float stepped(float v, vec2 frag) {
	return clamp(floor(v * LIGHT_STEPS + 0.5 + (bayer(frag) - 0.5) * 0.55) / LIGHT_STEPS, 0.0, 1.0);
}

// Свет костра: больше ступеней и плавный край, иначе круг света обрывается.
float fire_steps(float v, vec2 frag) {
	return clamp(floor(sqrt(v) * 9.0 + (bayer(frag) - 0.5) * 0.7 + 0.35) / 9.0, 0.0, 1.0) * mix(sqrt(v), 1.0, 0.45);
}

float cloud_light(sampler2D noise, vec3 world) {
	float n = texture(noise, world.xz * 0.0035 + cloud_shift).r;
	return mix(1.0, 0.5, smoothstep(0.55, 0.68, n));
}

// Цвет травы в точке. Им красятся и земля, и сами травинки, поэтому они сливаются.
vec3 grass_color(sampler2D noise, vec2 p) {
	float big = texture(noise, p * 0.011).r;
	float small = texture(noise, p * 0.09 + 0.37).r;
	float t = clamp((big - 0.5) * 1.5 + (small - 0.5) * 1.1 + 0.5, 0.0, 1.0);
	t = floor(t * 5.0 + 0.5) / 5.0;
	vec3 summer = mix(vec3(0.25, 0.36, 0.17), vec3(0.45, 0.50, 0.25), t);
	vec3 fresh = mix(vec3(0.25, 0.40, 0.19), vec3(0.45, 0.55, 0.26), t);
	vec3 dry = mix(vec3(0.47, 0.40, 0.21), vec3(0.71, 0.58, 0.31), t);
	return mix(mix(summer, fresh, spring), dry, autumn * 0.85);
}

float snow_here(sampler2D noise, vec2 p, float up) {
	float n = texture(noise, p * 0.05).r * 0.7 + texture(noise, p * 0.21).r * 0.3;
	return step(1.0 - snow * 1.15, n * 0.5 + 0.3) * step(0.45, up);
}

const vec3 SNOW_COLOR = vec3(0.70, 0.75, 0.83);
