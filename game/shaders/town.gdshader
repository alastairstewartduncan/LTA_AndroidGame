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
// a pretend room behind every pane of glass
vec3 room(vec2 uv, vec3 rd, float seed, bool shop, out float lum) {
	vec2 n = shop ? vec2(2.0, 1.0) : vec2(1.0); vec2 c = floor(uv * n); vec3 o = vec3(fract(uv * n), 0.0); float dep = shop ? 1.5 : 1.1;
	rd.x *= n.x * 0.5; vec3 t3 = vec3((step(0.0, rd.x) - o.x) / (abs(rd.x) < 1e-3 ? 1e-3 : rd.x), (step(0.0, rd.y) - o.y) / (abs(rd.y) < 1e-3 ? 1e-3 : rd.y), dep / max(-rd.z, 1e-3));
	float t = min(t3.x, min(t3.y, t3.z)); vec3 h = o + rd * t; float d = clamp(-h.z / dep, 0.0, 1.0); float r1 = fract(seed * 7.31 + c.x * 0.37), r2 = fract(seed * 13.7 + c.x * 0.71);
	vec3 wall = mix(vec3(0.42, 0.36, 0.28), mix(vec3(0.24, 0.32, 0.34), vec3(0.42, 0.24, 0.20), r2), r1); vec3 col;
	if (t == t3.z) { col = wall; vec2 q = h.xy;
		if (shop) { float sh = step(0.12, fract(q.y * 4.0)); vec2 k = floor(vec2(q.x * 11.0, q.y * 4.0)); float g = fract(sin(dot(k, vec2(12.9, 78.2)) + seed * 40.0) * 437.5); col = mix(vec3(0.16, 0.10, 0.06), mix(vec3(0.5, 0.2, 0.12), mix(vec3(0.15, 0.32, 0.4), vec3(0.6, 0.5, 0.2), fract(g * 5.0)), step(0.4, g)) * step(fract(q.y * 4.0), 0.35 + g * 0.55), sh); }
		else { float p = step(abs(q.x - 0.3 - r2 * 0.4), 0.13) * step(abs(q.y - 0.62), 0.12); col = mix(col, vec3(0.10, 0.16, 0.2) + r1 * 0.2, p); col = mix(col, vec3(0.13, 0.09, 0.07), step(q.y, 0.30) * step(abs(q.x - 0.5), 0.36)); } }
	else if (t == t3.y) col = rd.y < 0.0 ? vec3(0.17, 0.11, 0.07) * (0.8 + 0.4 * step(0.5, fract(h.x * 5.0))) : vec3(0.55);
	else col = wall * 0.72;
	lum = 1.0 - 0.55 * d; return col * lum;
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
	c *= 0.86 + 0.24 * vn(wp.xz * 0.006 + TIME * vec2(0.021, 0.013));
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
	bool shop = uv.z > 21.5 && uv.z < 23.5; float gl = 0.0; vec3 rm = vec3(0.0);
	if ((uv.z > 16.5 && uv.z < 19.5) || (uv.z > 21.5 && uv.z < 24.5)) {
		gl = smoothstep(0.13, 0.08, n.b) * smoothstep(0.17, 0.09, dot(a.rgb, vec3(0.33)));
		if (gl > 0.01 && VERTEX.z > -70.0) { vec3 vd = -VIEW; vec3 rd = vec3(dot(vd, TANGENT), dot(vd, BINORMAL), dot(vd, NORMAL)); float lm; rm = room(vec2(UV.x, 1.0 - fract(UV.y)), rd, lay.y, shop, lm); }
		float fre = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); ALBEDO = mix(ALBEDO, vec3(0.012), gl); float on = step(0.52, lay.y);
		rm *= gl * (1.0 - fre * 0.8) * (mix(0.34, 0.0, night) + on * mix(shop ? 0.35 : 0.0, 1.5, night)) * (shop ? 1.25 : 1.0);
	}
	EMISSION = rm * warm + (1.0 - gl) * n.a * lit * (a.rgb * 0.8 + 0.25) * warm * 1.25;
}
