shader_type spatial;
#include "look.gdshaderinc"
// Река. Отражение рисует вторая камера, которая смотрит на мир «из-под воды».

uniform sampler2D noise_soft : filter_linear, repeat_enable;
uniform bool mirror_on = true;       // издалека отражений не видно, рисуем только небо
uniform sampler2D mirror : filter_nearest, repeat_disable;
varying vec3 world;
varying float glint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// COLOR.r глубина 0..1, UV.x вдоль реки в метрах, UV.y поперёк
	vec2 flow = vec2(UV.x - TIME * 0.9, UV.y);
	float w1 = texture(noise_soft, flow * vec2(0.022, 0.075)).r;
	float w2 = texture(noise_soft, flow * vec2(0.05, 0.13) + vec2(TIME * 0.012, 0.4)).r;
	float wave = w1 + w2 - 1.0;
	float deep = COLOR.r;

	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	uv += vec2(wave * 0.012, wave * 0.05);
	vec3 seen = (mirror_on ? texture(mirror, uv).rgb : sky_color) * vec3(0.70, 0.88, 1.04);   // вода холоднее неба
	vec3 body = (mix(vec3(0.28, 0.44, 0.44), vec3(0.09, 0.22, 0.36), floor(deep * 4.0 + 0.5) / 4.0));

	// Пена у берега и светлые гребни, ползут по течению.
	float foam = step(deep + (w2 - 0.5) * 0.5, 0.10);
	float crest = step(0.27, wave) * step(0.25, deep);
	// Зимой от берегов нарастает лёд, посередине остаётся вода.
	float ice = snow > 0.05 ? step(deep + (texture(noise_soft, world.xz * 0.04).r - 0.5) * 0.35, snow * 0.75) : 0.0;

	ALBEDO = mix(body, vec3(0.82, 0.90, 0.92), max(foam * 0.55, crest * 0.16));
	ALBEDO = mix(ALBEDO, vec3(0.58, 0.68, 0.76), ice);
	float mirror_power = 0.42 * (1.0 - 0.8 * ice) * (1.0 - 0.6 * foam);
	EMISSION = seen * mirror_power;
	ALBEDO *= 1.0 - mirror_power * 0.5;
	// Мелкая рябь, вытянутая поперёк взгляда. Её вершинки и сверкают.
	vec2 fine = vec2(UV.x - TIME * 0.7, UV.y) * vec2(0.17, 0.42);
	glint = texture(noise_soft, fine).r * 0.6 + w1 * 0.4 + 0.08 * sin(TIME * 2.3 + world.x * 1.7 + world.z * 2.9) - ice;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.3;
	SPECULAR = 0.0;
}

void light() {
	float v = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { v *= cloud_light(noise_soft, world); }
	vec3 tint = LIGHT_IS_DIRECTIONAL ? mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.33))), 0.6) : LIGHT_COLOR;
	DIFFUSE_LIGHT += stepped(v, FRAGCOORD.xy) * tint / PI;
	// Блики: солнце, луна и костёр сверкают на гребнях. Чем ниже солнце, тем их больше.
	float low = 1.0 - clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float need = LIGHT_IS_DIRECTIONAL ? mix(0.83, 0.68, low) : 0.60;
	SPECULAR_LIGHT += step(need, glint) * ATTENUATION * LIGHT_COLOR / PI * 0.8;
}
