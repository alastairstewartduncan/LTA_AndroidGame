shader_type spatial;
render_mode specular_schlick_ggx;
global uniform float night;
instance uniform float lights : instance_index(4) = 0.0;  // 0 off, 1 on
instance uniform float brake : instance_index(5) = 0.0;
instance uniform float siren : instance_index(6) = 0.0;
instance uniform float burnt : instance_index(7) = 0.0;
instance uniform float running : instance_index(9) = 0.0;
instance uniform vec4 dent0 : instance_index(10) = vec4(0.0);
instance uniform vec4 dent1 : instance_index(11) = vec4(0.0);
instance uniform vec4 dent2 : instance_index(12) = vec4(0.0);
vec3 crush(vec3 v, vec4 d) { float k = d.w * smoothstep(1.15, 0.0, distance(v, d.xyz)); vec3 cr = vec3(sin(v.y * 23.0 + v.z * 9.0), sin(v.x * 19.0 + v.z * 13.0), sin(v.x * 17.0 + v.y * 21.0)); return v - normalize(d.xyz - vec3(0.0, 0.55, 0.0) + 1e-4) * k + cr * k * 0.11; }
vec3 bent(vec3 v) { if (dent0.w + dent1.w + dent2.w < 0.001) return v; return crush(crush(crush(v, dent0), dent1), dent2); }
varying flat float em; varying float sk; varying float ly;
#include "res://shaders/light.gdshaderinc"
void vertex() { em = UV.x; ly = VERTEX.y; sk = skylight((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0)).x; VERTEX = bent(VERTEX); }
void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(0.02), burnt); ROUGHNESS = mix(UV2.x, 0.9, burnt); METALLIC = UV2.y * (1.0 - burnt);
	AO = sk * mix(0.35, 1.0, smoothstep(0.1, 0.6, ly)); AO_LIGHT_AFFECT = 0.1;
	float e = floor(em + 0.5); vec3 gl = vec3(0.0);
	if (e == 1.0) gl = vec3(1.0, 0.97, 0.9) * (0.012 + lights * 5.0) * (0.35 + COLOR.r);
	else if (e == 2.0) gl = vec3(1.0, 0.02, 0.01) * (0.03 + lights * 0.8 + brake * 4.5);
	else if (e == 3.0) gl = vec3(0.05, 0.2, 1.0) * siren * step(0.0, sin(TIME * 22.0)) * step(0.0, sin(TIME * 5.0)) * 9.0;
	else if (e == 4.0) gl = vec3(0.05, 0.2, 1.0) * siren * step(0.0, sin(TIME * 22.0)) * step(sin(TIME * 5.0), 0.0) * 9.0;
	else if (e == 5.0) gl = COLOR.rgb * 1.6;
	else if (e == 6.0) gl = vec3(0.95, 0.98, 1.0) * (0.35 + running * 2.2 + lights * 2.0);
	EMISSION = gl * (1.0 - burnt);
}
