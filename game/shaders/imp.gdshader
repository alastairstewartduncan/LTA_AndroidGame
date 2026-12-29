shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;
// Far trees: a picture of the same tree that always turns to face you
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 tintc; varying vec2 q; varying vec3 rt; varying vec3 fw;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0); vec3 d = CAMERA_POSITION_WORLD - o; d.y = 0.0; d = normalize(d + vec3(1e-4, 0.0, 0.0)); rt = vec3(d.z, 0.0, -d.x); fw = d;
	float flip = fract(o.x * 0.37 + o.z * 0.73) < 0.5 ? -1.0 : 1.0;
	vec3 w = o + rt * VERTEX.x * s.x * flip + vec3(0.0, VERTEX.y * s.y, 0.0); q = vec2(VERTEX.x * flip / 4.0, UV2.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; tintc = mix(vec3(0.82, 0.93, 0.80), vec3(1.16, 1.06, 0.88), fract(o.x * 0.137 + o.z * 0.071));
}
void fragment() {
	vec4 a = texture(tex, UV); vec2 dx = dFdx(UV * vec2(4096.0, 2048.0)), dy = dFdy(UV * vec2(4096.0, 2048.0)); float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy)) + 1e-6));
	ALPHA = clamp(a.a * (1.0 + mip * 0.28), 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.42; float l = dot(a.rgb, vec3(0.33));
	vec3 n = normalize(rt * clamp(q.x, -1.0, 1.0) * 0.9 + vec3(0.0, 0.25 + (q.y - 0.5) * 1.1, 0.0) + fw * 0.55); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = a.rgb * tintc * 1.05; ROUGHNESS = 1.0; AO = clamp(0.45 + q.y * 0.6, 0.0, 1.0); BACKLIGHT = a.rgb * tintc * vec3(0.7, 0.8, 0.35) * 0.6;
}
