shader_type canvas_item;

uniform float speed : hint_range(0.0, 5.0) = 0.5;
uniform float band_count : hint_range(1.0, 16.0) = 7.0;
uniform float angle : hint_range(-3.14159, 3.14159) = -0.52359;
uniform float band_softness : hint_range(0.0, 0.5) = 0.05;
uniform float palette_size : hint_range(2.0, 16.0) = 7.0;
uniform sampler2D palette : source_color, filter_nearest;

void fragment() {
	vec2 c = UV - 0.5;
	float x = c.x * cos(angle) + c.y * sin(angle) + 0.5;
	float p = x * band_count + TIME * speed;
	float blend = smoothstep(0.5 - band_softness, 0.5 + band_softness, fract(p));
	float c0 = mod(floor(p), palette_size) / (palette_size - 1.0);
	float c1 = mod(floor(p) + 1.0, palette_size) / (palette_size - 1.0);
	vec3 marquee = mix(texture(palette, vec2(c0, 0.5)).rgb, texture(palette, vec2(c1, 0.5)).rgb, blend);
	COLOR = vec4(marquee, COLOR.a);
}
