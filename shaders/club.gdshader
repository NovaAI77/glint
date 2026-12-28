shader_type canvas_item;
render_mode blend_add;
// Nightclub lights: sweeping beams, drifting bokeh and a glowing floor.
uniform float energy = 0.0;
uniform float aspect = 1.78;
uniform float dim = 1.0;
uniform int beams = 6;   // phones draw fewer of each to save battery
uniform int bokeh = 22;
uniform float haze = 1.0;
uniform int detail = 3;      // layers in the smoke
uniform float spots = 1.0;   // mirror ball reflections
uniform float club = 1.0;    // 0 for daylight scenes: only warm drifting specks
uniform float flash = 0.0;   // jumps up on a combo and fades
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
		if (i >= beams || club < 0.5) { break; }
		float f = float(i);
		vec2 o = vec2((f + 0.5) / 6.0 * aspect, -0.12);
		float a = sin(TIME * (0.22 + 0.05 * f) + f * 1.9) * 0.55;
		vec2 q = p - o;
		float along = q.y * cos(a) + q.x * sin(a);
		float off = q.x * cos(a) - q.y * sin(a);
		float w = 0.02 + along * 0.11;
		float b = exp(-off * off / (w * w)) * smoothstep(1.35, 0.0, along) * step(0.0, along);
		c += b * (i % 3 == 1 ? gold : (i % 3 == 0 ? pink : wine)) * (0.17 + 0.26 * energy + 0.3 * flash);
	}
	for (int i = 0; i < 22; i++) {
		if (i >= bokeh) { break; }
		float f = float(i);
		vec2 o = vec2(fract(hash(f) + TIME * 0.006 * (hash(f + 9.0) - 0.5)) * aspect,
			fract(hash(f + 3.0) - TIME * (0.008 + 0.012 * hash(f + 5.0))));
		float r = 0.012 + 0.034 * hash(f + 7.0);
		float d = length(p - o);
		float disc = smoothstep(r, r * 0.82, d) * 0.5 + smoothstep(r * 0.16, 0.0, abs(d - r * 0.9)) * 0.4;
		c += disc * (hash(f + 11.0) > 0.6 || club < 0.5 ? gold : pink) * (0.10 + 0.08 * sin(TIME * 0.8 + f * 2.0)) * (1.0 + energy);
	}
	// Smoke: thick along the floor, thin higher up, always rolling.
	if (haze * club > 0.0) {
		vec2 q = p * vec2(1.5, 2.6) + vec2(TIME * 0.07, TIME * 0.02);
		float n = 0.0, amp = 0.55;
		for (int i = 0; i < 3; i++) {
			if (i >= detail) { break; }
			n += noise(q) * amp;
			q = q * 2.2 + vec2(-TIME * 0.05, TIME * 0.03) + 7.3;
			amp *= 0.5;
		}
		float low = smoothstep(0.35, 1.0, UV.y);
		vec3 tint = mix(vec3(0.75, 0.28, 0.50), vec3(0.85, 0.45, 0.35), noise(p * 1.3 - TIME * 0.05));
		c += tint * smoothstep(0.32, 0.85, n) * (0.10 + 0.42 * low) * (1.0 + 0.6 * energy) * haze;
	}
	// Mirror ball: squares of light sweeping round the room, spreading out from the ball.
	if (spots * club > 0.0) {
		vec2 o = p - vec2(aspect * 0.5, 0.06);
		float r = length(o) + 0.001;
		vec2 cell = vec2(atan(o.x, o.y) * 5.5 + TIME * 0.30, log(r) * 4.2 + 0.4 * sin(TIME * 0.11));
		vec2 id = floor(cell);
		cell.x += 0.5 * mod(id.y, 2.0);
		id = floor(cell);
		vec2 f = abs(fract(cell) - 0.5);
		float k = hash2(id);
		float spot = smoothstep(0.20, 0.10, max(f.x, f.y * 1.2)) * step(0.35, k);
		vec3 tone = k > 0.8 ? gold : (k > 0.6 ? vec3(0.45, 0.65, 1.0) : vec3(1.0, 0.55, 0.8));
		c += tone * spot * smoothstep(0.12, 0.4, r) * (0.10 + 0.05 * sin(TIME * 2.0 + k * 40.0) + 0.16 * energy) * spots;
	}
	c += mix(pink, gold, club > 0.5 ? 0.4 : 0.9) * flash * (0.22 + 0.25 * (1.0 - UV.y));
	c += club * pink * 0.20 * smoothstep(0.72, 1.1, UV.y) * (1.0 + energy);
	COLOR = vec4(c * dim, 1.0);
}
