shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2DArray atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 skin : source_color = vec4(1.0);          // tint, near white
instance uniform vec4 shirt : source_color = vec4(0.5, 0.5, 0.5, 1);
instance uniform vec4 trou : source_color = vec4(1.0);          // tint
instance uniform vec4 shoe : source_color = vec4(1.0);          // tint
instance uniform vec4 hair : source_color = vec4(1.0);          // tint
instance uniform float style = 0.0;   // 0 plain 1 chest stripe 2 hi-vis 3 check 4 stripes
instance uniform float seed = 0.0;
instance uniform float talk = 0.0;
global uniform float wet;
varying vec3 op; varying flat float rg; varying float sk;
#include "res://shaders/light.gdshaderinc"
void vertex() {
	op = CUSTOM0.xyz; rg = CUSTOM0.w; sk = skylight((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0)).x;
	if (CUSTOM1.w > 0.5) {           // eyelids and mouth
		float t = TIME + seed * 91.7; float per = 2.6 + fract(seed * 7.31) * 2.8; float k = mod(t, per);
		float bl = smoothstep(0.0, 0.06, k) * (1.0 - smoothstep(0.10, 0.20, k));
		float mo = talk * clamp(0.45 + 0.55 * sin(t * 13.0) * sin(t * 5.3 + 1.0) + 0.25 * sin(t * 21.0), 0.0, 1.0);
		float a = CUSTOM1.w < 1.5 ? bl : mo;
		VERTEX += (TANGENT * CUSTOM1.x + BINORMAL * CUSTOM1.y + NORMAL * CUSTOM1.z) * a;
	}
}
void fragment() {
	float r = mod(floor(rg + 0.5), 16.0); float la = floor((rg + 0.5) / 16.0);
	vec4 t = texture(atlas, vec3(UV, la)); vec3 c = t.rgb; float ro = 0.9; float sp = 0.3; float bump = 0.0; float l = dot(c, vec3(0.3, 0.5, 0.2));
	float near = smoothstep(9.0, 2.5, -VERTEX.z);
	if (r < 0.5) { c *= skin.rgb * 0.80; ro = 0.56 - 0.10 * smoothstep(1.45, 1.6, op.y); sp = 0.42; bump = 0.0035;
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); c = mix(c, c * vec3(1.12, 0.86, 0.78), 0.35 + edge * 0.3); BACKLIGHT = vec3(0.10, 0.028, 0.018); }
	else if (r == 1.0 || r == 9.0) {
		if (r == 9.0) { c = shirt.rgb * l * 3.1;
			if (style == 1.0) c = mix(c, vec3(0.75) * l * 3.1, step(1.26, op.y) * step(op.y, 1.33));
			else if (style == 3.0) c *= 0.62 + 0.38 * step(0.5, fract(op.y * 13.0)) + 0.3 * step(0.5, fract((op.x + op.z * 0.6) * 13.0));
			else if (style == 4.0) c = mix(c, vec3(0.72) * l * 3.1, step(0.62, fract(op.y * 16.0))); }
		else c *= mix(vec3(1.0), shirt.rgb * 2.0, 0.35);
		if (style == 2.0) { float b = step(1.06, op.y) * step(op.y, 1.12) + step(1.22, op.y) * step(op.y, 1.28); c = mix(vec3(0.50, 0.78, 0.02) * (0.55 + l * 4.0), vec3(0.62), b); ro = mix(0.8, 0.3, b); }
		bump = 0.006; RIM = 0.25; RIM_TINT = 0.7; ro = min(ro, 0.92) - wet * 0.25; c *= 1.0 - wet * 0.25; }
	else if (r == 2.0) { c *= trou.rgb; bump = 0.006; ro = 0.93 - wet * 0.25; c *= 1.0 - wet * 0.25; }
	else if (r == 3.0) { c *= shoe.rgb; ro = 0.45; bump = 0.004; }
	else if (r == 4.0) { if (t.a < 0.38) discard; c *= hair.rgb; ro = 0.48; sp = 0.35; bump = 0.004; if (!FRONT_FACING) c *= 0.45; }
	else if (r == 5.0) { ro = 0.06; sp = 0.6; c *= 0.86; }
	else if (r == 6.0) { ro = 0.75; bump = 0.004; }
	else { if (t.a < (r == 8.0 ? 0.30 : 0.42)) discard; c *= r == 7.0 ? hair.rgb * 0.8 : vec3(0.5); ro = 0.8; }
	if (!FRONT_FACING) NORMAL = -NORMAL;
	if (bump > 0.0 && near > 0.0) {   // light and dark in the photograph read as fine relief: pores, folds, stitching
		vec2 px = vec2(1.0 / 1024.0, 0.0); float h1 = dot(texture(atlas, vec3(UV + px.xy, la)).rgb, vec3(0.33)) - dot(texture(atlas, vec3(UV - px.xy, la)).rgb, vec3(0.33)); float h2 = dot(texture(atlas, vec3(UV + px.yx, la)).rgb, vec3(0.33)) - dot(texture(atlas, vec3(UV - px.yx, la)).rgb, vec3(0.33));
		vec3 p1 = dFdx(VERTEX); vec3 p2 = dFdy(VERTEX); vec2 u1 = dFdx(UV); vec2 u2 = dFdy(UV); vec3 a1 = cross(p2, NORMAL); vec3 a2 = cross(NORMAL, p1); vec3 T = a1 * u1.x + a2 * u2.x; vec3 B = a1 * u1.y + a2 * u2.y; float iv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
		NORMAL = normalize(NORMAL - (T * h1 + B * h2) * iv * bump * 380.0 * near);
	}
	ALBEDO = c; ROUGHNESS = ro; SPECULAR = sp; AO = sk * (r == 4.0 ? mix(0.55, 1.0, smoothstep(0.1, 0.45, l * 2.0)) : 1.0) * (op.y > 1.38 && op.y < 1.50 ? 0.82 : 1.0); AO_LIGHT_AFFECT = 0.1; if (r == 4.0) { RIM = 0.35; RIM_TINT = 0.8; }
}
