shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
instance uniform float broken : instance_index(8) = 0.0;
void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = vec3(0.02, 0.028, 0.03); ROUGHNESS = 0.03; SPECULAR = 0.9; METALLIC = 0.2;
	ALPHA = mix(mix(0.52, 0.92, fr), 0.12, broken);
}
