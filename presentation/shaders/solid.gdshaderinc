#include "look.gdshaderinc"
// Любая обычная модель. Цвет и картинка приходят из материала в Blender.

uniform sampler2D noise : filter_nearest, repeat_enable;
uniform sampler2D noise_soft : filter_linear, repeat_enable;
uniform sampler2D picture : filter_nearest_mipmap, repeat_enable, hint_default_white;
uniform vec3 paint = vec3(1.0);
uniform vec3 glow = vec3(0.0);      // светится само (Emission в Blender)
uniform float grain = 0.22;         // насколько заметна фактура
uniform float gets_snow = 1.0;
varying vec3 world;
varying vec3 local;
varying float up;

void vertex() {
	local = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	float speck = texture(noise, vec2(local.x + local.z * 0.7, local.y * 0.6) * 0.23).r;
	vec4 drawn = texture(picture, UV);
#ifdef CUT
	if (drawn.a < 0.5) { discard; }
#endif
	vec3 c = drawn.rgb * COLOR.rgb * paint * (1.0 - grain + 2.0 * grain * floor(speck * 5.0) / 4.0);
	c = mix(c, SNOW_COLOR, gets_snow * step(0.55, up) * step(0.35 + 0.3 * speck, snow));
	ALBEDO = c;
	EMISSION = glow;
	ROUGHNESS = 0.8;
	SPECULAR = 0.0;
}

void light() {
	float v = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) { v *= cloud_light(noise_soft, world); }
	float lit = LIGHT_IS_DIRECTIONAL ? stepped(v, FRAGCOORD.xy) : fire_steps(v, FRAGCOORD.xy);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
}
