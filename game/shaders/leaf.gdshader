shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
global uniform float wind;
varying vec3 tintc;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xyz;
	float k = UV2.x;
	float t = TIME * 1.6 + o.x * 0.3 + o.z * 0.2;
	VERTEX.x += (sin(t + VERTEX.y * 0.7) * 0.05 + sin(t * 2.7 + VERTEX.z * 2.0) * 0.025) * k * wind;
	VERTEX.z += cos(t * 1.3 + VERTEX.y) * 0.05 * k * wind;
	tintc = COLOR.rgb * mix(vec3(0.85, 0.95, 0.75), vec3(1.18, 1.08, 0.9), fract(o.x * 0.137 + o.z * 0.071));
}
void fragment() {
	vec4 a = texture(tex, UV);
	ALPHA = a.a; ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = a.rgb * tintc;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.85; SPECULAR = 0.2;
	BACKLIGHT = vec3(0.18, 0.24, 0.06) * UV2.x;
}
