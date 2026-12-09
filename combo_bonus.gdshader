shader_type canvas_item;

uniform float taper_length : hint_range(0.0, 0.5) = 0.12;
uniform float min_height : hint_range(0.0, 0.5) = 0.04;
uniform float bg_alpha : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	float taper = smoothstep(0.0, taper_length, UV.x) * smoothstep(0.0, taper_length, 1.0 - UV.x);
	float half_h = mix(min_height, 0.5, taper);
	float shape = smoothstep(half_h, half_h - 0.04, abs(UV.y - 0.5));
	vec4 glyph = COLOR;
	float a = max(glyph.a, shape * bg_alpha);
	vec3 rgb = mix(vec3(0.0), glyph.rgb, glyph.a / max(a, 0.0001));
	COLOR = vec4(rgb, a);
}
