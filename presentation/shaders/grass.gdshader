shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
#include "look.gdshaderinc"
// Пучок травы. Цвет и свет как у земли под ним, поэтому трава не рябит.

uniform sampler2D noise_soft : filter_linear, repeat_enable;
uniform sampler2D picture : filter_nearest, repeat_disable;
uniform float is_reed = 0.0;
varying vec3 world;
varying float flower;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float grow = length(MODEL_MATRIX[1].xyz);
	float gust = texture(noise_soft, root.xz * 0.012 + vec2(TIME * 0.03, 0.0)).r - 0.5;
	vec4 v = VIEW_MATRIX * vec4(root, 1.0);
	vec3 up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float high = VERTEX.y * grow * mix(1.0 - 0.75 * snow, 1.0, is_reed);
	v.x += VERTEX.x * grow + gust * high * mix(0.7, 0.37, is_reed);
	v.xyz += up_view * high;
	VERTEX = v.xyz;
	NORMAL = normalize(up_view);
	world = root;
	flower = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec4 drawn = texture(picture, UV);
	if (drawn.a < 0.5) { discard; }
	vec3 c = grass_color(noise_soft, world.xz) * mix(0.80, 1.22, floor((1.0 - UV.y) * 4.0) / 3.0);
	c = mix(c, mix(vec3(0.44, 0.50, 0.24), vec3(0.66, 0.54, 0.30), max(autumn, snow)), is_reed);
	if (min(drawn.r, min(drawn.g, drawn.b)) < 0.8) {
		c *= drawn.rgb * 2.0;       // серый 50% = обычный цвет, темнее и светлее = оттенок
	} else {                  // белое на картинке: цветок или початок камыша
		vec3 petal = flower < 0.45 ? vec3(0.93, 0.90, 0.80) : (flower < 0.75 ? vec3(0.90, 0.74, 0.30) : vec3(0.72, 0.55, 0.82));
		c = is_reed > 0.5 ? vec3(0.38, 0.25, 0.16) : mix(c, petal, step(0.86, fract(flower * 13.7)) * step(0.3, spring));
	}
	c = mix(c, SNOW_COLOR, snow_here(noise_soft, world.xz, 1.0) * 0.85 * (1.0 - is_reed));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float v = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { v *= cloud_light(noise_soft, world); }
	float lit = LIGHT_IS_DIRECTIONAL ? stepped(v, FRAGCOORD.xy) : fire_steps(v, FRAGCOORD.xy);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
