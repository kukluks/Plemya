shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
// Язык пламени: карточка, повёрнутая к зрителю, с бегущим вверх шумом.

uniform sampler2D noise_soft : filter_linear, repeat_enable;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(root, 1.0);
	vec3 up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	v.x += VERTEX.x;
	v.xyz += up_view * VERTEX.y;
	v.z += 0.5;
	VERTEX = v.xyz;
}

void fragment() {
	vec2 p = floor(UV * vec2(20.0, 28.0)) / vec2(20.0, 28.0);
	float high = 1.0 - p.y;
	float t = floor(TIME * 12.0) / 12.0;
	float n = texture(noise_soft, vec2(p.x * 0.16, p.y * 0.13 + t * 0.17)).r;
	float side = abs(p.x - 0.5 + (n - 0.5) * 0.35 * high) * 2.0;
	float heat = (1.0 - side * 1.25) * (1.15 - high) + (n - 0.5) * 1.1 * high - pow(high, 4.0) * 0.55;
	if (heat < 0.16) { discard; }
	vec3 c = vec3(0.80, 0.22, 0.05);
	if (heat > 0.30) { c = vec3(0.96, 0.46, 0.08); }
	if (heat > 0.48) { c = vec3(1.0, 0.76, 0.24); }
	if (heat > 0.70) { c = vec3(1.0, 0.95, 0.68); }
	ALBEDO = c;
}
