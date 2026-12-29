// The photographed sky overhead, for paint and glass to mirror
global uniform sampler2D skyt : filter_linear_mipmap, repeat_enable;
global uniform vec4 skyp;   // turn, brightness, dusk, -
vec3 skyref(vec3 r, float lod) { float y = clamp(r.y, 0.0, 1.0); vec3 v = textureLod(skyt, vec2(atan(r.z, r.x) / 6.2831853 + skyp.x, clamp(1.0 - asin(y) / 1.5707963, 0.02, 0.97)), lod).rgb; return v * v * 1.6 * skyp.y * mix(vec3(1.0), vec3(1.15, 0.72, 0.52), skyp.z); }
