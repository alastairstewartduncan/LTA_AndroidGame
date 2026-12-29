shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
instance uniform vec4 paint : source_color, instance_index(0) = vec4(0.6, 0.05, 0.05, 1.0);
instance uniform float metal : instance_index(1) = 0.5;
instance uniform float dmg : instance_index(2) = 0.0;
instance uniform float dirt : instance_index(3) = 0.15;
global uniform float wet;
global uniform float night;
instance uniform vec4 dent0 : instance_index(10) = vec4(0.0);
instance uniform vec4 dent1 : instance_index(11) = vec4(0.0);
instance uniform vec4 dent2 : instance_index(12) = vec4(0.0);
vec3 crush(vec3 v, vec4 d) { float k = d.w * smoothstep(1.15, 0.0, distance(v, d.xyz)); vec3 cr = vec3(sin(v.y * 23.0 + v.z * 9.0), sin(v.x * 19.0 + v.z * 13.0), sin(v.x * 17.0 + v.y * 21.0)); return v - normalize(d.xyz - vec3(0.0, 0.55, 0.0) + 1e-4) * k + cr * k * 0.11; }
vec3 bent(vec3 v) { if (dent0.w + dent1.w + dent2.w < 0.001) return v; return crush(crush(crush(v, dent0), dent1), dent2); }
varying vec3 op; varying float sk;
#include "res://shaders/light.gdshaderinc"
#include "res://shaders/refl.gdshaderinc"
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.5); }
float n3(vec3 p) { vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(p), h(p + vec3(1, 0, 0)), f.x), mix(h(p + vec3(0, 1, 0)), h(p + vec3(1, 1, 0)), f.x), f.y), mix(mix(h(p + vec3(0, 0, 1)), h(p + vec3(1, 0, 1)), f.x), mix(h(p + vec3(0, 1, 1)), h(p + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() {
	op = VERTEX; sk = skylight((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0)).x;
	if (dent0.w + dent1.w + dent2.w > 0.001) { vec3 q = bent(VERTEX); float e = 0.03; vec3 t1 = normalize(cross(NORMAL, vec3(0.13, 0.9, 0.41))); vec3 t2 = cross(NORMAL, t1); NORMAL = normalize(mix(NORMAL, cross(bent(VERTEX + t1 * e) - q, bent(VERTEX + t2 * e) - q) / (e * e), 0.8)); VERTEX = q; }
	if (dmg > 0.01) {
		float k = n3(VERTEX * 2.6 + 3.0) - 0.35;
		VERTEX -= NORMAL * max(k, 0.0) * dmg * 0.22;
		NORMAL = normalize(NORMAL + (vec3(n3(VERTEX * 5.0), n3(VERTEX * 5.0 + 9.0), n3(VERTEX * 5.0 + 17.0)) - 0.5) * dmg * 0.9);
	}
}
// What a polished panel sees round about: sky above, a dark band of buildings and trees at the horizon, tarmac below.
vec3 surround(vec3 r, float so) {
	float az = atan(r.z, r.x); float top = 0.06 + 0.55 * (1.0 - so) + 0.07 * n3(vec3(az * 3.0, 0.0, 2.0)) + 0.05 * n3(vec3(az * 11.0, 4.0, 2.0));
	vec3 sky = skyref(r, 1.0 + 1.5 * (1.0 - so)) * 1.15;
	vec3 town = mix(vec3(0.20, 0.19, 0.17), vec3(0.42, 0.38, 0.32), n3(vec3(az * 7.0, r.y * 9.0, 1.0))) * mix(0.35, 1.0, so);
	vec3 road = mix(vec3(0.16, 0.16, 0.165), vec3(0.055), smoothstep(-0.02, -0.7, r.y));
	return mix(mix(road, town, smoothstep(-0.03, 0.0, r.y)), sky, smoothstep(top - 0.015, top + 0.015, r.y));
}
void fragment() {
	vec3 N = normalize(NORMAL); float nv = clamp(dot(N, VIEW), 0.0, 1.0);
	float d = dirt * smoothstep(0.75, 0.15, op.y) * (0.4 + 0.6 * n3(op * 6.0)) + dirt * 0.12;
	float sc = smoothstep(0.62, 0.7, n3(op * vec3(3.0, 14.0, 3.0))) * dmg; float near = smoothstep(9.0, 2.0, -VERTEX.z);
	float fl = h(op * 520.0) * metal * near;                                   // metal flake, only seen close to
	vec3 c = paint.rgb * mix(1.0, 0.55 + 0.75 * nv, metal * 0.8) * (0.92 + fl * 0.5);  // metallic paint falls away towards the edges
	c = mix(c, vec3(0.16, 0.13, 0.10), clamp(d, 0.0, 0.85)); ALBEDO = mix(c, vec3(0.32), sc * 0.7);
	float cl = clamp(1.0 - d * 1.1 - sc, 0.0, 1.0); METALLIC = metal * 0.35 * cl; ROUGHNESS = mix(0.42, 0.85, clamp(d + sc * 0.5, 0.0, 1.0)); SPECULAR = 0.35;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(N, 0.0)).xyz + (vec3(n3(op * 26.0), n3(op * 26.0 + 5.0), n3(op * 26.0 + 9.0)) - 0.5) * 0.012); vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 rf = reflect(-wv, wn); float fr = 0.055 + 0.80 * pow(1.0 - nv, 4.6); float day = mix(1.0, 0.05, night); rf = normalize(rf + (vec3(n3(op * 7.0), n3(op * 7.0 + 5.0), n3(op * 7.0 + 9.0)) - 0.5) * 0.03);
	EMISSION = surround(rf, sk) * fr * cl * day * (1.0 - 0.75 * dmg * sc) * mix(vec3(1.0), paint.rgb * 1.6 + 0.25, metal * 0.35);
	AO = sk * mix(0.45, 1.0, smoothstep(0.15, 0.55, op.y + max(N.y, 0.0))); AO_LIGHT_AFFECT = 0.15; float wd = wet * smoothstep(0.35, 0.9, dot(N, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz))); float bd = smoothstep(0.80, 0.92, n3(op * 48.0)) * wd * near; NORMAL = normalize(N + (vec3(n3(op * 48.0 + 3.0), n3(op * 48.0 + 7.0), 0.5) - 0.5) * bd * 1.2); ROUGHNESS = mix(ROUGHNESS, 0.08, bd);
	CLEARCOAT = 0.0; CLEARCOAT_ROUGHNESS = 0.1;
}
