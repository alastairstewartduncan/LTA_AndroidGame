// Baked sky light, streamed round the player: rgb = open sky seen at ankle, first floor and eaves; a = how near the closest wall is.
global uniform sampler2D lv : filter_linear, repeat_disable;
global uniform sampler2D lh : filter_linear, repeat_disable;
global uniform vec4 lo;      // window corner x, z, 1 / size, height datum
global uniform vec3 sunc;    // sunlight coming down on level ground
// returns: x open sky 0..1, y metres above the ground, z metres to the nearest wall
vec3 skylight(vec3 p, vec3 n) {
	vec2 u = (p.xz + n.xz * 1.15 - lo.xy) * lo.z; vec2 e = min(u, 1.0 - u); float k = smoothstep(0.0, 0.05, min(e.x, e.y));
	if (k <= 0.0) return vec3(1.0, 3.0, 8.0);
	vec4 s = textureLod(lv, u, 0.0); float h = p.y - textureLod(lh, u, 0.0).r - lo.w;
	float v = h < 4.0 ? mix(s.r, s.g, clamp(h * 0.25, 0.0, 1.0)) : mix(mix(s.g, s.b, clamp((h - 4.0) * 0.2, 0.0, 1.0)), 1.0, smoothstep(10.0, 20.0, h));
	return vec3(mix(1.0, v, k), h, mix(8.0, s.a * 8.0, k));
}
