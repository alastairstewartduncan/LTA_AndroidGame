shader_type sky;
// Photographed skies (CC0: ambientCG, Poly Haven), turned so their light side follows the game's sun
uniform sampler2D ta : filter_linear, repeat_enable;
uniform sampler2D tb : filter_linear, repeat_enable;
uniform sampler2D ts : filter_linear, repeat_enable;
uniform float mixab = 0.0;
uniform float cloud = 0.45;
uniform float off = 0.0;
uniform float dusk = 0.0;
uniform float dark = 0.0;
uniform vec3 sund = vec3(0, 1, 0);
uniform vec3 haze = vec3(0.68, 0.75, 0.82);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 pic(sampler2D t, vec2 uv) { vec3 v = textureLod(t, uv, 0.0).rgb; return v * v * 1.6; }
void sky() {
	vec3 d = EYEDIR; float y = clamp(d.y, 0.0, 1.0);
	float az = (atan(d.z, d.x) - atan(sund.z, sund.x)) / TAU + 0.5; vec2 uv = vec2(az + off, clamp(1.0 - asin(y) / (PI * 0.5), 0.002, 0.996));
	vec3 c = mix(pic(ta, uv), pic(tb, uv), mixab);
	float se = clamp(sund.y, 0.0, 1.0); c *= mix(vec3(1.0), vec3(1.02, 0.80, 0.66), dusk * 0.7);
	vec3 q = pic(ts, vec2(az, uv.y)); c = mix(c, q * 1.1, smoothstep(0.35, 0.95, dusk) * (1.0 - cloud * 0.4));
	float grey = dot(c, vec3(0.33));
	float sd = max(dot(d, sund), 0.0); float clear = (1.0 - smoothstep(0.55, 1.0, cloud)) * (1.0 - dark);
	vec3 sc = mix(vec3(1.0, 0.93, 0.80), vec3(1.0, 0.55, 0.25), dusk);
	c += sc * (smoothstep(0.99985, 0.99996, sd) * 9.0 + pow(sd, 900.0) * 2.2 + pow(sd, 60.0) * 0.28 + pow(sd, 9.0) * 0.10) * clear;
	vec3 nt = mix(vec3(0.010, 0.015, 0.032), vec3(0.045, 0.045, 0.06), pow(1.0 - y, 6.0)) + c * vec3(0.022, 0.026, 0.036); 
	if (d.y > 0.0) nt += step(0.9975, h(floor(d.xz / (d.y + 0.3) * 190.0))) * (1.0 - smoothstep(0.25, 0.6, grey)) * 0.7;
	c = mix(c, nt, dark);
	COLOR = mix(c, haze, smoothstep(0.10, 0.0, d.y) * 0.72);
}
