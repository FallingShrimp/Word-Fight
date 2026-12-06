shader_type canvas_item;
uniform float inner=0.5;
uniform float outer=0.75;
uniform float angle=3.14;
void fragment() {
	vec2 c=vec2(0.5,0.5);
	float d=distance(UV,c)*2.0;
	COLOR.a=float(d<=outer&&d>=inner&&dot(UV-c,vec2(0,-1))/length(UV-c)<angle);
}
