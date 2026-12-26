shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
#include "look.gdshaderinc"
// Крона собрана из карточек с пучком листьев. Они всегда повёрнуты к зрителю,
// а освещаются так, будто крона — круглый объём.

uniform sampler2D noise_soft : filter_linear, repeat_enable;
uniform sampler2D picture : filter_nearest, repeat_disable;
uniform vec3 dark = vec3(0.20, 0.34, 0.17);
uniform vec3 bright = vec3(0.45, 0.57, 0.25);
uniform float falls = 1.0;          // 1 = желтеет и опадает, 0 = хвоя
varying vec3 world;
varying float tone;
varying float turned;
varying float up;
varying float for_eye;              // 1 = рисуем для глаза, 0 = для тени или отражения

void vertex() {
	// UV угол карточки, UV2.x случайное число карточки, UV2.y её размер
	vec4 center = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float grow = length(MODEL_MATRIX[1].xyz);
	float look = fract(dot(MODEL_MATRIX[3].xz, vec2(0.731, 0.417)));   // у каждого дерева свой оттенок
	float sway = sin(TIME * 1.1 + center.x * 0.35 + center.z * 0.2 + UV2.x * 2.0);
	center.x += sway * 0.07 * center.y * 0.15;
	float left = mix(1.0, clamp(leaves * 1.5 - look * 0.5, 0.0, 1.0), falls);
	float keep = step(UV2.x, left * 1.001 - 0.0005);
	vec4 v = VIEW_MATRIX * center;
	float a = UV2.x * 6.283;
	vec2 corner = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (UV - 0.5);
	v.xy += corner * UV2.y * grow * keep;
	VERTEX = v.xyz;
	world = center.xyz;
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	for_eye = step(0.999, dot(normalize(ahead.xz), normalize(gaze + vec2(0.00001)))) * step(ahead.y, -0.5) * step(-0.6, ahead.y);
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	up = n.y;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	tone = fract(UV2.x * 7.31) * 0.6 + look * 0.4;
	turned = falls * smoothstep(0.0, 1.0, clamp(autumn * 1.6 - fract(look * 5.17) * 0.6, 0.0, 1.0));
}

// Листва между камерой и человеком редеет, чтобы его было видно.
bool peeks_through(vec3 at, vec2 frag, mat4 view) {
	vec3 leaf = (view * vec4(at, 1.0)).xyz;
	vec3 man = (view * vec4(peek.xyz, 1.0)).xyz;
	float near = 1.0 - smoothstep(0.55, 1.0, distance(leaf.xy, man.xy) / max(peek.w, 0.01));
	return for_eye > 0.5 && peek.w > 0.1 && leaf.z > man.z + 1.5 && bayer(frag) < near * 0.9;
}

void fragment() {
	vec2 uv = UV;
	vec4 drawn = texture(picture, uv);
	if (drawn.a < 0.5 || peeks_through(world, FRAGCOORD.xy, VIEW_MATRIX)) { discard; }
	vec3 c = mix(dark, bright, floor(tone * 4.0) / 3.0);
	vec3 gold = mix(vec3(0.62, 0.30, 0.14), vec3(0.80, 0.60, 0.24), floor(tone * 4.0) / 3.0);
	c = mix(c, gold, turned) * drawn.rgb * 1.14;
	c = mix(c, SNOW_COLOR, step(mix(0.76, 0.3, falls), up) * step(0.55 + 0.6 * fract(tone * 9.0), snow));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }   // движок перевернул нормаль, возвращаем
}

void light() {
	float v = clamp(dot(NORMAL, LIGHT) * 0.85 + 0.2, 0.0, 1.0) * mix(0.42, 1.0, ATTENUATION);
	if (!LIGHT_IS_DIRECTIONAL) { v = clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0) * ATTENUATION; }
	else { v *= cloud_light(noise_soft, world); }
	float lit = LIGHT_IS_DIRECTIONAL ? stepped(v, FRAGCOORD.xy) : fire_steps(v, FRAGCOORD.xy);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
