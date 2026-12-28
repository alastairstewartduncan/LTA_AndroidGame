shader_type spatial;
render_mode specular_schlick_ggx;
// Wheels: as trim, but with no per-instance settings, which phones have little room for.
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = UV2.x; METALLIC = UV2.y; }
