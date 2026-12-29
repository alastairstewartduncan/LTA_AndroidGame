shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
#include "res://shaders/light.gdshaderinc"
global uniform float wind;
varying float h; varying vec3 tn; varying float sk;
void vertex() {
	h = 1.0 - UV.y; float cell = floor(INSTANCE_CUSTOM.g * 8.0 + 0.5); vec3 o = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xyz; float t = TIME * 1.7 + o.x * 0.35 + o.z * 0.27;
	float gust = 0.5 + 0.5 * sin(TIME * 0.8 - o.x * 0.09 - o.z * 0.06); VERTEX.xz += vec2(sin(t) + 0.8 * gust, cos(t * 0.8) + 0.4 * gust) * 0.05 * h * h * wind;
	UV = vec2((mod(cell, 4.0) + 0.004 + UV.x * 0.992) * 0.25, (floor(cell / 4.0) + 0.006 + UV.y * 0.99) * 0.5); tn = mix(vec3(0.80, 0.90, 0.78), vec3(1.22, 1.10, 0.92), INSTANCE_CUSTOM.r); NORMAL = normalize(vec3(0, 1, 0) + NORMAL * 0.18); sk = skylight(o + vec3(0, 0.2, 0), vec3(0.0)).x;
}
void fragment() {
	vec4 a = texture(tex, UV, -0.8); vec2 dx = dFdx(UV * vec2(1024.0, 512.0)), dy = dFdy(UV * vec2(1024.0, 512.0)); float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy)) + 1e-6));
	ALPHA = clamp(a.a * (1.0 + mip * 0.08), 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.5; vec3 c = a.rgb * tn * mix(1.25, 1.55, h); ALBEDO = c; ROUGHNESS = 0.9; AO = sk * mix(0.75, 1.0, h); BACKLIGHT = c * vec3(0.9, 1.0, 0.4) * 0.6 * h; if (!FRONT_FACING) NORMAL = -NORMAL;
}
