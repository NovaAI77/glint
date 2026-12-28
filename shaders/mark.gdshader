shader_type canvas_item;
render_mode blend_premul_alpha;
// The moving marks on special tiles.
uniform int kind = 1; // 1 row, 2 column, 3 blast, 4 bomb
float chevron(vec2 p) { // points right, tip at the origin
	p.y = abs(p.y);
	vec2 e = vec2(-0.105, 0.15);
	float h = clamp(dot(p, e) / dot(e, e), 0.0, 1.0);
	return length(p - e * h) - 0.026;
}
float star(vec2 p, float s) {
	p = abs(p) / s;
	return exp(-(p.x * 3.2 + p.y * 36.0)) + exp(-(p.y * 3.2 + p.x * 36.0)) + exp(-dot(p, p) * 40.0);
}
void fragment() {
	vec2 p = UV - 0.5;
	float aa = fwidth(p.x) * 1.1;
	vec3 light = vec3(0.0);
	float dark = 0.0;
	float solid = 0.0;
	if (kind <= 2) {
		if (kind == 2) { p = p.yx; }
		float t = TIME * 0.75;
		float x = abs(p.x);
		float ends = 1.0 - smoothstep(0.24, 0.42, x);
		float run = pow(0.5 + 0.5 * cos((x * 2.6 - t) * 6.2832), 6.0);
		float band = exp(-p.y * p.y * 900.0);
		float soft = exp(-p.y * p.y * 90.0);
		light += (vec3(1.0, 0.93, 0.80) * band * (0.35 + 0.65 * run) + vec3(1.0, 0.45, 0.65) * soft * (0.10 + 0.22 * run)) * ends;
		float push = 0.012 * sin(TIME * 3.6);
		float d = chevron(vec2(x - 0.395 - push, p.y));
		solid = 1.0 - smoothstep(-aa, aa, d);
		dark = exp(-max(d, 0.0) * 34.0) * 0.72;
		light += vec3(1.0, 0.30, 0.58) * exp(-max(d, 0.0) * 26.0) * 0.35;
	} else if (kind == 3) {
		float r = length(p);
		float a = atan(p.y, p.x);
		float beat = 0.5 + 0.5 * sin(TIME * 3.6);
		float R = 0.335 + 0.010 * beat;
		float d = abs(r - R) - 0.013;
		float sweep = pow(0.5 + 0.5 * cos(a * 2.0 - TIME * 3.2), 3.0);
		solid = (1.0 - smoothstep(-aa, aa, d)) * (0.55 + 0.45 * sweep);
		dark = exp(-max(d, 0.0) * 34.0) * 0.6;
		light += mix(vec3(1.0, 0.55, 0.20), vec3(1.0, 0.86, 0.50), sweep) * exp(-max(d, 0.0) * 22.0) * (0.35 + 0.55 * sweep);
		float s = abs(fract((a / 6.2832 + TIME * 0.05) * 8.0) - 0.5) / 8.0 * 6.2832 * r; // eight small ticks inside
		float tick = max(s - 0.008, abs(r - 0.245 - 0.012 * beat) - 0.026);
		solid = max(solid, 1.0 - smoothstep(-aa, aa, tick));
		dark = max(dark, exp(-max(tick, 0.0) * 40.0) * 0.5);
	} else {
		for (int i = 0; i < 4; i++) {
			float f = float(i);
			float ph = TIME * 0.55 + f * 0.27;
			float n = floor(ph);
			float w = sin(fract(ph) * 3.1416);
			vec2 at = vec2(fract(sin(n * 12.9 + f * 78.2) * 43758.5), fract(sin(n * 39.3 + f * 11.1) * 24634.6)) * 0.5 - 0.25;
			light += vec3(1.0, 0.96, 0.90) * star(p - at, 0.24 * w * w + 0.001) * w;
		}
		float r = length(p);
		light += vec3(1.0, 0.75, 0.9) * exp(-pow((r - 0.40) * 26.0, 2.0)) * (0.22 + 0.16 * sin(TIME * 2.6));
	}
	light *= 1.0 - smoothstep(0.44, 0.5, max(abs(p.x), abs(p.y)));
	COLOR = vec4(vec3(1.0, 0.99, 0.96) * solid + light * (1.0 - solid), max(solid, dark * (1.0 - solid)));
}
