shader_type spatial;
#include "look.gdshaderinc"

uniform sampler2D noise : filter_nearest, repeat_enable;
uniform sampler2D noise_soft : filter_linear, repeat_enable;
varying vec3 world;
varying vec3 world_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	// COLOR.r песок у воды, COLOR.g вытоптанная земля, COLOR.b срез края карты
	float speck = texture(noise, world.xz * 0.19).r;
	vec3 c = grass_color(noise_soft, world.xz);
	c *= 0.93 + 0.14 * step(0.52, speck);
	vec3 dirt = mix(vec3(0.42, 0.33, 0.23), vec3(0.56, 0.45, 0.31), floor(speck * 4.0) / 3.0);
	vec3 sand = mix(vec3(0.58, 0.52, 0.38), vec3(0.74, 0.67, 0.50), floor(speck * 4.0) / 3.0);
	float edge = (speck - 0.5) * 0.9;
	c = mix(c, dirt, step(0.5, COLOR.g + edge * 0.7));
	float bank = COLOR.r + edge * 0.6;
	c = mix(c, dirt * 0.8, step(0.32, bank));          // земляной обрыв между травой и песком
	c = mix(c, sand, step(0.5 + 0.5 * step(0.55, texture(noise_soft, world.xz * 0.02).r), bank));
	c = mix(c, vec3(0.45, 0.43, 0.40) * (0.85 + 0.3 * speck), step(world_normal.y, 0.80));
	float cover = snow_here(noise_soft, world.xz, world_normal.y) * step(COLOR.g, 0.75) * step(-0.42, world.y);
	c = mix(c, SNOW_COLOR * (0.95 + 0.05 * step(0.5, speck)), cover);
	vec3 layers = mix(vec3(0.36, 0.27, 0.20), vec3(0.25, 0.20, 0.18), step(0.5, fract(world.y * 0.16 + speck * 0.25)));
	c = mix(c, layers, COLOR.b);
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
