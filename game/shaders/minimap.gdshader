shader_type canvas_item;
uniform sampler2D map : filter_linear;
uniform vec2 pos = vec2(0.5);
uniform float ang = 0.0;
uniform float zoom = 0.06;
void fragment() {
	vec2 p = UV - 0.5; float r = length(p) * 2.0; float c = cos(ang), s = sin(ang);
	vec2 q = vec2(c * p.x - s * p.y, s * p.x + c * p.y) * zoom * 2.0 + pos;
	vec3 col = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? vec3(0.2, 0.24, 0.19) : texture(map, q).rgb;
	col = mix(col, vec3(0.02), smoothstep(0.945, 0.96, r));
	COLOR = vec4(col, 0.92 * (1.0 - smoothstep(0.985, 1.0, r)));
}
