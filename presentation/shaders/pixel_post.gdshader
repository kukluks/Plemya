shader_type canvas_item;
// Последний шаг: сокращает число красок, как в пиксельной графике,
// и растягивает картинку так, чтобы пиксели оставались чёткими квадратами.

uniform float shades = 28.0;        // оттенков на канал, меньше = грубее
uniform float dither = 0.55;
uniform float zoom = 2.0;           // сторона пикселя картинки в точках экрана, бывает дробной
uniform float alpha = 1.0;
uniform vec2 dots;                  // сдвиг узора вместе с миром

float bayer(vec2 frag) {
	ivec2 p = ivec2(frag) & ivec2(3);
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[p.y * 4 + p.x]) + 0.5) / 16.0;
}

vec3 cell_color(sampler2D picture, vec2 cell, vec2 texel) {
	vec3 c = texture(picture, (cell + 0.5) * texel).rgb;
	vec2 grid = vec2(cell.x + dots.x, cell.y + 4.0 - dots.y);
	return floor(c * shades + 0.5 + (bayer(grid) - 0.5) * dither) / shades;
}

void fragment() {
	// Смешиваем соседние пиксели только на самой границе между ними.
	// Без этого при дробном растяжении квадраты были бы разной ширины и «ползли».
	vec2 p = UV / TEXTURE_PIXEL_SIZE - 0.5;
	vec2 cell = floor(p);
	vec2 edge = clamp((p - cell - 0.5) * zoom + 0.5, 0.0, 1.0);
	vec3 top = mix(cell_color(TEXTURE, cell, TEXTURE_PIXEL_SIZE), cell_color(TEXTURE, cell + vec2(1.0, 0.0), TEXTURE_PIXEL_SIZE), edge.x);
	vec3 low = mix(cell_color(TEXTURE, cell + vec2(0.0, 1.0), TEXTURE_PIXEL_SIZE), cell_color(TEXTURE, cell + vec2(1.0, 1.0), TEXTURE_PIXEL_SIZE), edge.x);
	COLOR = vec4(mix(top, low, edge.y), alpha);
}
