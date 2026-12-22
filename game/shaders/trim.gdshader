shader_type spatial;
render_mode specular_schlick_ggx;
global uniform float night;
instance uniform float lights : instance_index(4) = 0.0;  // 0 off, 1 on
instance uniform float brake : instance_index(5) = 0.0;
instance uniform float siren : instance_index(6) = 0.0;
instance uniform float burnt : instance_index(7) = 0.0;
varying flat float em;
void vertex() { em = UV.x; }
void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(0.02), burnt); ROUGHNESS = mix(UV2.x, 0.9, burnt); METALLIC = UV2.y * (1.0 - burnt);
	float e = floor(em + 0.5); vec3 gl = vec3(0.0);
	if (e == 1.0) gl = vec3(1.0, 0.97, 0.9) * (0.15 + lights * 5.0);
	else if (e == 2.0) gl = vec3(1.0, 0.02, 0.01) * (0.12 + lights * 0.7 + brake * 3.5);
	else if (e == 3.0) gl = vec3(0.05, 0.2, 1.0) * siren * step(0.0, sin(TIME * 22.0)) * step(0.0, sin(TIME * 5.0)) * 9.0;
	else if (e == 4.0) gl = vec3(0.05, 0.2, 1.0) * siren * step(0.0, sin(TIME * 22.0)) * step(sin(TIME * 5.0), 0.0) * 9.0;
	else if (e == 5.0) gl = COLOR.rgb * 1.6;
	EMISSION = gl * (1.0 - burnt);
}
