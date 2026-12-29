shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://shaders/light.gdshaderinc"
global uniform float wind;
global uniform float wet;
varying vec3 tintc; varying vec3 sk;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xyz; float k = clamp(VERTEX.y * 0.12, 0.0, 1.0); float t = TIME * 1.1 + o.x * 0.3 + o.z * 0.2;
	float gust = 0.55 + 0.45 * sin(TIME * 0.45 + o.x * 0.02 + o.z * 0.031);
	VERTEX.xz += vec2(sin(t), cos(t * 0.83)) * 0.045 * k * k * wind * gust;                                     // the whole crown leans
	float f = VERTEX.x * 1.9 + VERTEX.z * 2.3 + VERTEX.y * 1.7; VERTEX += vec3(sin(t * 3.1 + f), sin(t * 3.9 + f * 1.3) * 0.6, cos(t * 2.7 + f)) * 0.022 * k * wind * gust;   // sprays flutter
	tintc = COLOR.rgb * mix(vec3(0.82, 0.93, 0.80), vec3(1.16, 1.06, 0.88), fract(o.x * 0.137 + o.z * 0.071)); vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; sk = skylight(w, vec3(0.0));
}
void fragment() {
	vec4 a = texture(tex, UV); vec2 dx = dFdx(UV * vec2(4096.0, 2048.0)), dy = dFdy(UV * vec2(4096.0, 2048.0)); float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy)) + 1e-6));
	ALPHA = clamp(a.a * (1.0 + mip * 0.22), 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.45;       // keep crowns full as they shrink
	vec3 c = a.rgb * tintc * 1.15; ALBEDO = c;
	if (!FRONT_FACING) NORMAL = normalize(NORMAL + VIEW * 0.15);
	ROUGHNESS = 0.62 - wet * 0.25; SPECULAR = 0.22; AO = clamp(tintc.g * 0.95, 0.25, 1.0) * mix(0.75, 1.0, sk.x); AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = c * vec3(1.05, 1.15, 0.45) * 0.75;
}
