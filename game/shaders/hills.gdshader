shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
float lum(float l, vec2 p) { return dot(texture(alb, vec3(p, l)).rgb, vec3(0.33)); }
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.71, 31.17))) * 4375.5); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = VERTEX; }
void fragment() {
	mat2 r = mat2(vec2(0.81, 0.58), vec2(-0.58, 0.81)); vec2 p = r * wp.xz / vec2(170.0, 230.0); vec2 id = floor(p); vec2 f = fract(p);
	float e = min(min(f.x, 1.0 - f.x) * 170.0, min(f.y, 1.0 - f.y) * 230.0);
	vec3 a = mix(vec3(0.15, 0.20, 0.065), vec3(0.25, 0.255, 0.10), h(id)); a = mix(a, vec3(0.06, 0.09, 0.035), smoothstep(5.0, 2.0, e) * 0.8);
	float moor = smoothstep(190.0, 270.0, wp.y + n(wp.xz * 0.004) * 60.0); a = mix(a, mix(vec3(0.20, 0.17, 0.09), vec3(0.13, 0.10, 0.08), n(wp.xz * 0.02)), moor);
	a = mix(a, mix(vec3(0.030, 0.052, 0.022), vec3(0.075, 0.095, 0.032), n(wp.xz * 0.09)), smoothstep(0.60, 0.68, n(wp.xz * 0.006 + 4.0) * 0.62 + n(wp.xz * 0.019) * 0.24 + n(wp.xz * 0.06) * 0.18) * (1.0 - moor * 0.7));
	float tf = lum(4.0, wp.xz * 0.0073) * 0.5 + lum(4.0, wp.xz * 0.023) * 0.5; float cr = lum(36.0, wp.xz * 0.0045); a *= mix(1.0, clamp(mix(tf * 7.0, cr * 6.4, moor * 0.6), 0.4, 1.8), 0.7);
	ALBEDO = a * (0.8 + 0.4 * n(wp.xz * 0.05)); ROUGHNESS = 1.0;
}
