shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
global uniform float wind;
varying float h; varying vec3 tn;
void vertex() {
	h = UV.y; vec3 o = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xyz; float t = TIME * 1.7 + o.x * 0.5 + o.z * 0.35;
	VERTEX.xz += vec2(sin(t), cos(t * 0.8)) * 0.05 * h * h * wind; tn = INSTANCE_CUSTOM.rgb; NORMAL = vec3(0, 1, 0);
}
void fragment() { ALBEDO = mix(vec3(0.045, 0.062, 0.018), vec3(0.17, 0.20, 0.065), h) * (0.75 + tn.r * 0.55); ROUGHNESS = 0.9; BACKLIGHT = vec3(0.05, 0.07, 0.015) * h; }
