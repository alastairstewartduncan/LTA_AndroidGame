shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
instance uniform vec4 paint : source_color, instance_index(0) = vec4(0.6, 0.05, 0.05, 1.0);
instance uniform float metal : instance_index(1) = 0.5;
instance uniform float dmg : instance_index(2) = 0.0;
instance uniform float dirt : instance_index(3) = 0.15;
global uniform float wet;
varying vec3 op;
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.5); }
float n3(vec3 p) { vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(p), h(p + vec3(1, 0, 0)), f.x), mix(h(p + vec3(0, 1, 0)), h(p + vec3(1, 1, 0)), f.x), f.y), mix(mix(h(p + vec3(0, 0, 1)), h(p + vec3(1, 0, 1)), f.x), mix(h(p + vec3(0, 1, 1)), h(p + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() {
	op = VERTEX;
	if (dmg > 0.01) {
		float k = n3(VERTEX * 2.6 + 3.0) - 0.35;
		VERTEX -= NORMAL * max(k, 0.0) * dmg * 0.22;
		NORMAL = normalize(NORMAL + (vec3(n3(VERTEX * 5.0), n3(VERTEX * 5.0 + 9.0), n3(VERTEX * 5.0 + 17.0)) - 0.5) * dmg * 0.9);
	}
}
void fragment() {
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float fl = h(op * 420.0) * metal;
	vec3 c = paint.rgb * (1.0 + fl * 0.22) * mix(1.0, 0.72, fr * metal);
	float d = dirt * smoothstep(0.75, 0.15, op.y) * (0.4 + 0.6 * n3(op * 6.0)) + dirt * 0.12;
	float sc = smoothstep(0.62, 0.7, n3(op * vec3(3.0, 14.0, 3.0))) * dmg;
	c = mix(c, vec3(0.16, 0.13, 0.10), clamp(d, 0.0, 0.85));
	ALBEDO = mix(c, vec3(0.32), sc * 0.7);
	METALLIC = metal * 0.55 * (1.0 - d);
	ROUGHNESS = mix(0.30, 0.8, clamp(d + sc * 0.5, 0.0, 1.0));
	CLEARCOAT = 1.0 - clamp(d * 1.2 + dmg * 0.4, 0.0, 1.0); CLEARCOAT_ROUGHNESS = 0.03;
	SPECULAR = 0.5;
}
