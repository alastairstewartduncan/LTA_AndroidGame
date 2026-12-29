shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_always;
global uniform float night;
varying vec3 wp;
global uniform float raining;
global uniform float wind;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; NORMAL = vec3(0, 1, 0); }
float h1(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
vec3 nd(vec2 p) { // value noise with its slope
	vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
	float a = h1(i), b = h1(i + vec2(1, 0)), c = h1(i + vec2(0, 1)), d = h1(i + vec2(1, 1));
	return vec3(a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y, du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx));
}
void fragment() {
	vec2 p = wp.xz; float far = length(VERTEX); float deep = 0.75;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)); float lod = clamp(45.0 / far, 0.0, 1.0);
	vec2 s = nd(p * vec2(0.42, 0.25) + TIME * vec2(0.22, 0.31)).yz * 0.085 + nd(r * p * 0.95 - TIME * vec2(0.42, 0.18)).yz * 0.075 + (nd(p * 2.6 + TIME * vec2(-0.7, 0.9)).yz * 0.07 + nd(r * p * 6.1 + TIME * vec2(1.3, 0.8)).yz * 0.05) * lod;
	float lull = smoothstep(0.42, 0.70, nd(p * vec2(0.011, 0.007) - TIME * vec2(0.010, 0.016)).x); s *= mix(0.42, 1.0, lull) * clamp(0.55 + 0.35 * wind, 0.6, 1.6);          // calm slicks between the cat's-paws
	if (raining > 0.05 && far < 40.0) s += (nd(p * 14.0 + TIME * 9.0).yz) * 0.05 * raining;
	s *= mix(0.35, 1.0, deep) * (0.30 + 0.70 * clamp(260.0 / far, 0.0, 1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// wind lanes drifting over the open lake
	float lane = smoothstep(0.35, 0.65, nd(p * vec2(0.006, 0.019) + TIME * vec2(0.012, 0.02)).x);
	float edge = smoothstep(0.17, 0.05, deep + 0.03 * sin(TIME * 0.9 + p.x * 0.3 + p.y * 0.24));
	ALBEDO = mix(mix(vec3(0.05, 0.085, 0.075), vec3(0.018, 0.048, 0.062), deep), vec3(0.10, 0.15, 0.18), fr) * (0.85 + 0.3 * lane) + edge * vec3(0.16, 0.17, 0.17) * (1.0 - night * 0.9);
	ALPHA = clamp(mix(0.30, 0.985, sqrt(deep)) + fr * 0.5 + edge * 0.15, 0.0, 1.0);
	ROUGHNESS = mix(0.04, 0.17, lane * deep) + 0.10 * smoothstep(80.0, 900.0, far); SPECULAR = 0.62; METALLIC = 0.0;
}
