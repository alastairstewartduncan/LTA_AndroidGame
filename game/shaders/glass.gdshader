shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
global uniform float night;
instance uniform float broken : instance_index(8) = 0.0;
instance uniform vec4 dent0 : instance_index(10) = vec4(0.0);
instance uniform vec4 dent1 : instance_index(11) = vec4(0.0);
instance uniform vec4 dent2 : instance_index(12) = vec4(0.0);
vec3 crush(vec3 v, vec4 d) { float k = d.w * smoothstep(1.15, 0.0, distance(v, d.xyz)); vec3 cr = vec3(sin(v.y * 23.0 + v.z * 9.0), sin(v.x * 19.0 + v.z * 13.0), sin(v.x * 17.0 + v.y * 21.0)); return v - normalize(d.xyz - vec3(0.0, 0.55, 0.0) + 1e-4) * k + cr * k * 0.11; }
vec3 bent(vec3 v) { if (dent0.w + dent1.w + dent2.w < 0.001) return v; return crush(crush(crush(v, dent0), dent1), dent2); }
void vertex() { VERTEX = bent(VERTEX); }
float h1(float x) { return fract(sin(x * 91.7) * 4375.5); }
float n1(float x) { float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h1(floor(x)), h1(floor(x) + 1.0), f); }
void fragment() {
	vec3 N = FRONT_FACING ? NORMAL : -NORMAL; float nv = clamp(abs(dot(N, VIEW)), 0.0, 1.0); float fr = 0.07 + 0.85 * pow(1.0 - nv, 4.0);
	vec3 r = reflect(-normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), normalize((INV_VIEW_MATRIX * vec4(N, 0.0)).xyz)); float az = atan(r.z, r.x); float top = 0.10 + 0.08 * n1(az * 3.0) + 0.05 * n1(az * 11.0);
	vec3 sky = mix(vec3(0.95, 0.97, 1.0), vec3(0.32, 0.47, 0.72), smoothstep(0.05, 0.75, r.y)); vec3 env = mix(vec3(0.16, 0.155, 0.15), sky, smoothstep(top - 0.02, top + 0.02, r.y)) * mix(1.0, 0.04, night);
	ALBEDO = vec3(0.012, 0.018, 0.018); ROUGHNESS = 0.05; SPECULAR = 0.5; METALLIC = 0.0; EMISSION = env * fr * (1.0 - broken);
	ALPHA = mix(clamp(0.40 + fr * 0.75, 0.0, 0.97), 0.12, broken);
}
