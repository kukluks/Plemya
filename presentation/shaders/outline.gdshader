shader_type spatial;
render_mode unshaded, shadows_disabled, depth_test_disabled, depth_draw_never, fog_disabled;
#include "look.gdshaderinc"
// Тёмный контур в один пиксель там, где предмет стоит заметно ближе того, что за ним.

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float gap = 1.2;            // метров разницы, с которых появляется контур
uniform float power = 0.42;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float dist(vec2 uv, mat4 inv) {
	float d = texture(depth_map, uv).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 p = inv * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
	#else
	vec4 p = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	#endif
	return -p.z / p.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float here = dist(SCREEN_UV, INV_PROJECTION_MATRIX);
	float back = 0.0;
	back = max(back, dist(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - here);
	back = max(back, dist(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - here);
	back = max(back, dist(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - here);
	back = max(back, dist(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX) - here);
	ALBEDO = vec3(0.012, 0.014, 0.03);
	ALPHA = step(gap, back) * power;
}
