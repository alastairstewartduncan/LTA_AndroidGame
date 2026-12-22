shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
instance uniform vec4 skin : source_color = vec4(0.78, 0.56, 0.45, 1);
instance uniform vec4 shirt : source_color = vec4(0.15, 0.2, 0.3, 1);
instance uniform vec4 trou : source_color = vec4(0.1, 0.12, 0.17, 1);
instance uniform vec4 shoe : source_color = vec4(0.06, 0.05, 0.05, 1);
instance uniform vec4 hair : source_color = vec4(0.12, 0.08, 0.05, 1);
instance uniform float style = 0.0; // 0 plain 1 hoodie stripe 2 hi-vis 3 check
instance uniform float face = 0.0; // 1 = long hair parted away from the face
varying vec3 op; varying flat float rg;
void vertex() { op = CUSTOM0.xyz; rg = CUSTOM0.w; }
void fragment() {
	float r = floor(rg * 10.0 + 0.5); vec3 k = COLOR.rgb * 2.5; vec3 c = skin.rgb; float ro = 0.55;
	if (face > 0.5 && r == 4.0 && op.z < -0.06 && op.y < 1.578 - op.x * op.x * 7.0 && abs(op.x) < 0.074) discard;
	float weave = 0.94 + 0.12 * step(0.5, fract((op.x + op.z) * 260.0)) * step(0.5, fract(op.y * 260.0));
	if (r == 1.0) { c = shirt.rgb * weave; ro = 0.9;
		if (style == 1.0) c = mix(c, vec3(0.85), step(1.28, op.y) * step(op.y, 1.34));
		else if (style == 2.0) { float b = step(1.10, op.y) * step(op.y, 1.16) + step(1.24, op.y) * step(op.y, 1.30); c = mix(vec3(0.72, 0.9, 0.04), vec3(0.8), b); ro = mix(0.8, 0.25, b); }
		else if (style == 3.0) c *= 0.6 + 0.5 * step(0.5, fract(op.y * 16.0)) + 0.35 * step(0.5, fract((op.x + op.z * 0.6) * 16.0)); }
	else if (r == 2.0) { c = trou.rgb * weave; ro = 0.92; }
	else if (r == 3.0) { c = shoe.rgb; ro = 0.5; }
	else if (r == 4.0) { c = hair.rgb; ro = 0.6; }
	else if (r == 5.0) { c = vec3(1.0); ro = 0.1; }
	else if (r == 6.0) { c = vec3(1.0); ro = 0.6; }
	if (r == 0.0) k = mix(k, vec3(1.0), 0.45);
	if (r == 1.0 || r == 2.0) { float f1 = sin(op.y * 34.0 + sin(op.x * 13.0) * 2.4 + sin(op.z * 11.0) * 1.7) * smoothstep(14.0, 4.0, -VERTEX.z); NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, f1 * 0.10, 0.0, 0.0)).xyz); k *= 0.96 + 0.05 * f1; RIM = 0.3; RIM_TINT = 0.6; }
	if (r == 1.0 && style != 2.0) { k *= mix(1.0, 0.45, smoothstep(0.006, 0.003, abs(op.x)) * step(op.z, 0.0)); }
	ALBEDO = c * k; ROUGHNESS = ro; SPECULAR = 0.35;
	if (r < 0.5) { BACKLIGHT = vec3(0.10, 0.03, 0.02); }
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
