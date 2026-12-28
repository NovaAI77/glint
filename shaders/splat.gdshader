shader_type canvas_item;
// One wet patch: blobs that melt together, with drips running down, lit like liquid.
uniform float seed = 0.0;
uniform float age = 0.0;
uniform float fade = 1.0;
float h(float n) { return fract(sin(n * 91.345 + seed * 17.13) * 43758.5453); }
float melt(float a, float b, float k) { float t = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, t) - k * t * (1.0 - t); }
float shape(vec2 p) {
	float grow = 1.0 - pow(1.0 - clamp(age / 0.16, 0.0, 1.0), 3.0);
	float d = length(p * vec2(1.0, 1.12)) - 27.0 * grow;
	for (int i = 0; i < 7; i++) { // ragged edge
		float f = float(i);
		float a = f * 0.897 + h(f) * 0.7;
		float reach = (22.0 + 20.0 * h(f + 20.0)) * grow;
		d = melt(d, length(p - vec2(cos(a), sin(a) * 0.85) * reach) - (5.0 + 8.0 * h(f + 40.0)) * grow, 11.0);
	}
	for (int i = 0; i < 4; i++) { // drips
		float f = float(i);
		float x = (f - 1.5) * 15.0 + (h(f + 60.0) - 0.5) * 9.0;
		float run = (18.0 + 88.0 * h(f + 70.0)) * (1.0 - exp(-max(0.0, age - 0.08 - 0.15 * h(f + 80.0)) * 2.4));
		vec2 q = p - vec2(x, 12.0);
		float t = clamp(q.y, 0.0, run);
		float w = mix(5.0, 2.4, t / max(run, 1.0));
		d = melt(d, length(q - vec2(sin(t * 0.09 + f) * 1.6, t)) - w * grow, 7.0);
		d = melt(d, length(q - vec2(sin(run * 0.09 + f) * 1.6, run)) - (3.0 + 3.2 * h(f + 90.0)) * grow, 4.0);
	}
	return d;
}
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.33)) * vec2(150.0, 220.0);
	float d = shape(p);
	vec2 e = vec2(1.2, 0.0);
	vec2 g = vec2(shape(p + e.xy) - shape(p - e.xy), shape(p + e.yx) - shape(p - e.yx)) / 2.4;
	float in_ = clamp(-d / 9.0, 0.0, 1.0);
	float z = sqrt(1.0 - (1.0 - in_) * (1.0 - in_));
	vec3 n = normalize(vec3(g * (1.0 - z) * 1.4, z + 0.12));
	n.xy += 0.10 * vec2(sin(p.y * 0.21 + age * 9.0 + seed), cos(p.x * 0.24 - age * 8.0));
	n = normalize(n);
	vec3 col = mix(vec3(0.60, 0.33, 0.01), vec3(1.0, 0.86, 0.22), smoothstep(0.0, 0.75, z));
	col += vec3(0.35, 0.30, 0.12) * smoothstep(0.1, 0.9, dot(n.xy, vec2(0.35, 0.75))); // light gathers low
	col += vec3(1.0, 0.98, 0.9) * (pow(max(dot(n, normalize(vec3(-0.45, -0.62, 0.62))), 0.0), 34.0) * 1.25 + pow(max(dot(n, normalize(vec3(0.5, 0.45, 0.6))), 0.0), 26.0) * 0.4);
	float edge = smoothstep(0.8, -0.8, d);
	float shade = smoothstep(7.0, -1.0, shape(p - vec2(2.5, 4.0))) * 0.28 * (1.0 - edge);
	COLOR = vec4(mix(vec3(0.05, 0.02, 0.0), col, edge), max(edge * mix(0.95, 0.66, z), shade) * fade);
}
