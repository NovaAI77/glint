shader_type canvas_item;
// Rounded picture tile: coloured rim, outer glow, gloss, a shine that sweeps the board,
// and motion blur along whichever way the tile is moving.
uniform vec4 rim : source_color = vec4(1.0, 0.2, 0.5, 1.0);
uniform bool record = false; // the built-in record, which can spin
uniform int taps = 13;       // blur quality
varying vec2 wp;
varying float ghost;
varying float spin; // how far round the record is, passed in through the vertex colour
varying vec2 blur;  // length of the blur, as a share of the tile
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	spin = COLOR.r;
	ghost = COLOR.g;
	blur = vec2(COLOR.b, COLOR.a - 1.0);
}
float box(vec2 p, float h, float r) {
	vec2 q = abs(p) - (h - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec2 rot(vec2 v, float a) { return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a)); }
void fragment() {
	const float H = 0.43;
	vec2 at = UV - 0.5;
	// Ask for detail by the tile's size, not the turned picture, or the record's edge gets specks.
	vec2 gx = dFdx(at) / (H * 2.0);
	vec2 gy = dFdy(at) / (H * 2.0);
	float aa = fwidth(at.x) * 0.9;
	float w = (wp.x + wp.y) / 500.0 - fract(TIME * 0.08) * 14.0 + 1.5;
	vec3 shine = vec3(0.30, 0.26, 0.24) * exp(-w * w * 14.0);
	int n = dot(blur, blur) > 0.0004 ? taps : 1;
	if (n > 1) { // soften each step by the gap between them, so the smear is smooth
		vec2 gap = blur / float(n - 1);
		aa += length(gap) * 0.6;
		if (abs(gap.x) > abs(gap.y)) { gx += gap * 1.1; } else { gy += gap * 1.1; }
	}
	vec4 sum = vec4(0.0);
	for (int i = 0; i < n; i++) {
		float s = n > 1 ? float(i) / float(n - 1) - 0.5 : 0.0;
		vec2 p = at + blur * s;
		float d = box(p, H, 0.085);
		if (d > 0.08) { continue; }
		vec2 c = p / (H * 2.0);
		if (record) {
			vec2 mid = vec2(-0.003, -0.007);
			if (length(c - mid) < 0.452) { c = mid + rot(c - mid, -12.566 * spin); }
		}
		vec3 col = textureGrad(TEXTURE, clamp(c + 0.5, 0.0, 1.0), gx, gy).rgb;
		col *= 1.0 - 0.45 * smoothstep(-0.10, 0.0, d);
		col += vec3(0.13) * smoothstep(0.0, -0.42, p.y + 0.05) * step(p.y, 0.0);
		col += shine;
		float edge = smoothstep(-0.034 - aa, -0.034 + aa, d);
		vec3 rc = mix(rim.rgb * 1.15 + 0.12, rim.rgb * 0.62, clamp(p.y + 0.5, 0.0, 1.0));
		col = mix(col, rc, edge);
		float inside = 1.0 - smoothstep(-aa, aa, d);
		float glow = exp(-max(d, 0.0) * 42.0) * 0.45 * (1.0 - smoothstep(0.045, 0.07, d));
		// Over an uncovered spot the glow turns into a dark shadow, which lifts the tile off the picture.
		float shadow = exp(-max(d, 0.0) * 30.0) * 0.8 * (1.0 - smoothstep(0.045, 0.07, d));
		float a = max(inside, mix(glow, shadow, ghost));
		sum += vec4(mix(mix(rim.rgb, vec3(0.03, 0.0, 0.015), ghost), col, inside) * a, a);
	}
	COLOR = vec4(sum.rgb / max(sum.a, 0.001), sum.a / float(n));
}
