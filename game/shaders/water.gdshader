shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
global uniform float night;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; NORMAL = vec3(0, 1, 0); }
vec2 g(vec2 p, vec2 d, float f, float s, float a) { return d * cos(dot(p, d) * f + TIME * s) * a; }
void fragment() {
	vec2 p = wp.xz;
	vec2 s = g(p, vec2(0.8, 0.6), 0.9, 1.1, 0.03) + g(p, vec2(-0.5, 0.86), 1.7, 1.6, 0.03) + g(p, vec2(0.2, -0.98), 3.1, 2.3, 0.03) + g(p, vec2(-0.93, -0.36), 5.3, 3.1, 0.025);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.035, 0.075, 0.085), vec3(0.12, 0.17, 0.2), fr);
	ROUGHNESS = 0.07; SPECULAR = 0.75; METALLIC = 0.1;
}
