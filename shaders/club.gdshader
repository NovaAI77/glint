shader_type canvas_item;
render_mode blend_add;
// Nightclub lights: sweeping beams, drifting bokeh and a glowing floor.
uniform float energy = 0.0;
uniform float aspect = 1.78;
uniform float dim = 1.0;
uniform int beams = 6;   // phones draw fewer of each to save battery
uniform int bokeh = 22;
uniform float haze = 1.0;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	vec3 c = vec3(0.0);
	vec3 pink = vec3(1.0, 0.10, 0.42), gold = vec3(1.0, 0.62, 0.18), wine = vec3(0.55, 0.05, 0.30);
	for (int i = 0; i < 6; i++) {
		if (i >= beams) { break; }
		float f = float(i);
		vec2 o = vec2((f + 0.5) / 6.0 * aspect, -0.12);
		float a = sin(TIME * (0.22 + 0.05 * f) + f * 1.9) * 0.55;
		vec2 q = p - o;
		float along = q.y * cos(a) + q.x * sin(a);
		float off = q.x * cos(a) - q.y * sin(a);
		float w = 0.02 + along * 0.11;
		float b = exp(-off * off / (w * w)) * smoothstep(1.35, 0.0, along) * step(0.0, along);
		c += b * (i % 3 == 1 ? gold : (i % 3 == 0 ? pink : wine)) * (0.17 + 0.22 * energy);
	}
	for (int i = 0; i < 22; i++) {
		if (i >= bokeh) { break; }
		float f = float(i);
		vec2 o = vec2(fract(hash(f) + TIME * 0.006 * (hash(f + 9.0) - 0.5)) * aspect,
			fract(hash(f + 3.0) - TIME * (0.008 + 0.012 * hash(f + 5.0))));
		float r = 0.012 + 0.034 * hash(f + 7.0);
		float d = length(p - o);
		float disc = smoothstep(r, r * 0.82, d) * 0.5 + smoothstep(r * 0.16, 0.0, abs(d - r * 0.9)) * 0.4;
		c += disc * (hash(f + 11.0) > 0.6 ? gold : pink) * (0.10 + 0.08 * sin(TIME * 0.8 + f * 2.0)) * (1.0 + energy);
	}
	if (haze > 0.0) {
		vec2 q = p * vec2(1.6, 2.4) + vec2(TIME * 0.05, TIME * 0.015);
		float n = noise(q) * 0.6 + noise(q * 2.3 - TIME * 0.04) * 0.3 + noise(q * 5.1) * 0.1;
		c += vec3(0.75, 0.30, 0.50) * smoothstep(0.45, 0.95, n) * (0.20 + 0.10 * energy) * haze;
	}
	c += pink * 0.20 * smoothstep(0.72, 1.1, UV.y) * (1.0 + energy);
	COLOR = vec4(c * dim, 1.0);
}
