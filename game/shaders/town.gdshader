shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nra : filter_linear_mipmap, repeat_enable;
global uniform float wet;
global uniform float night;
varying flat vec2 lay;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	lay = UV2;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = abs(NORMAL.y) > 0.92 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	TANGENT = t;
	BINORMAL = cross(NORMAL, t);
	wn = NORMAL;
}
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1, 0), vec2(12.99, 78.23)), dot(i + vec2(0, 1), vec2(12.99, 78.23)), dot(i + vec2(1, 1), vec2(12.99, 78.23)))) * 437.58);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
void fragment() {
	vec3 uv = vec3(UV, floor(lay.x + 0.5));
	vec4 a = texture(alb, uv);
	vec4 n = texture(nra, uv);
	vec3 c = a.rgb * COLOR.rgb * 1.25;
	float up = smoothstep(0.75, 0.95, wn.y);
	float big = vn(wp.xz * 0.07) * 0.6 + vn(wp.xz * 0.31) * 0.4;
	c *= mix(1.0, 0.74 + 0.52 * big, up);
	float st = vn(vec2(wp.x + wp.z, wp.y * 0.6) * 0.45) * 0.6 + vn(vec2((wp.x + wp.z) * 1.3, wp.y * 0.35)) * 0.4;
	c *= mix(0.80 + 0.36 * st, 1.0, up);
	float puddle = up * wet * smoothstep(0.52, 0.72, vn(wp.xz * 0.23)) * step(uv.z, 2.5);
	float w = wet * (0.35 + 0.65 * up);
	c *= 1.0 - 0.42 * w * step(0.4, n.b);
	ALBEDO = c;
	ROUGHNESS = mix(mix(n.b, n.b * 0.45, w), 0.04, puddle);
	METALLIC = 0.0;
	SPECULAR = n.b < 0.2 ? 0.9 : 0.4;
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), puddle);
	NORMAL_MAP_DEPTH = 1.0;
	float lit = step(0.52, lay.y) * night;
	vec3 warm = mix(vec3(1.0, 0.72, 0.38), vec3(0.95, 0.9, 0.8), fract(lay.y * 17.3));
	EMISSION = n.a * lit * (a.rgb * 0.8 + 0.25) * warm * 1.25;
}
