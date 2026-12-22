shader_type sky;
uniform float cloud = 0.45;
uniform float off = 0.0;
uniform float dusk = 0.0;
uniform float dark = 0.0;
uniform vec3 sund = vec3(0, 1, 0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++) { s += a * n(p); p = p * 2.13 + 7.7; a *= 0.5; } return s; }
void sky() {
	vec3 d = EYEDIR; float y = max(d.y, 0.0);
	vec3 zen = mix(vec3(0.16, 0.33, 0.66), vec3(0.10, 0.13, 0.30), dusk);
	vec3 hor = mix(vec3(0.66, 0.76, 0.86), vec3(0.95, 0.55, 0.32), dusk * (0.35 + 0.65 * pow(max(dot(normalize(vec3(d.x, 0.0, d.z) + 1e-4), normalize(vec3(sund.x, 0.0, sund.z) + 1e-4)) * 0.5 + 0.5, 0.0), 2.0)));
	vec3 c = mix(hor, zen, pow(y, 0.5));
	c = mix(c, mix(vec3(0.012, 0.017, 0.035), vec3(0.05, 0.05, 0.07), pow(1.0 - y, 6.0)), dark);
	float sd = max(dot(d, sund), 0.0);
	c += vec3(1.0, 0.8, 0.55) * (pow(sd, 350.0) * 6.0 + pow(sd, 12.0) * 0.22) * (1.0 - cloud * 0.9) * (1.0 - dark);
	if (d.y > 0.0) {
		vec2 p = d.xz / (d.y + 0.12) * 0.9 + off;
		float f = fbm(p), g = fbm(p + normalize(sund.xz + 0.001) * 0.18);
		float k = smoothstep(0.62 - cloud * 0.45, 0.95 - cloud * 0.45, f) * smoothstep(0.0, 0.12, d.y);
		float sh = clamp(0.62 + (f - g) * 2.4, 0.0, 1.0);
		vec3 lit = mix(vec3(1.02, 1.0, 0.97), vec3(1.1, 0.62, 0.42), dusk); vec3 sha = mix(vec3(0.50, 0.55, 0.62), vec3(0.32, 0.26, 0.34), dusk);
		vec3 cc = mix(sha, lit, sh) * mix(1.0, 0.62, smoothstep(0.6, 1.0, cloud)); cc = mix(cc, vec3(0.035, 0.035, 0.045), dark);
		c = mix(c, cc, k * 0.96);
		c += step(0.9975, h(floor(d.xz / (d.y + 0.3) * 190.0))) * dark * (1.0 - k) * 0.7;
	}
	COLOR = c;
}
