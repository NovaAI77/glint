shader_type canvas_item;
// Rounded picture tile: coloured rim, outer glow, gloss and a shine that sweeps the board.
uniform vec4 rim : source_color = vec4(1.0, 0.2, 0.5, 1.0);
uniform bool record = false; // the built-in record, which can spin
varying vec2 wp;
varying float ghost;
varying float spin; // how far round the record is, passed in through the vertex colour
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	spin = COLOR.r;
	ghost = COLOR.g;
}
float box(vec2 p, float h, float r) {
	vec2 q = abs(p) - (h - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec2 rot(vec2 v, float a) { return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a)); }
void fragment() {
	const float H = 0.43;
	vec2 p = UV - 0.5;
	float d = box(p, H, 0.085);
	float aa = fwidth(d);
	vec2 c = p / (H * 2.0);
	if (record) {
		vec2 mid = vec2(-0.003, -0.007);
		if (length(c - mid) < 0.452) { c = mid + rot(c - mid, -12.566 * spin); }
	}
	vec2 uv = clamp(c + 0.5, 0.0, 1.0);
	// Ask for detail by the tile's size, not the turned picture, or the record's edge gets specks.
	vec2 g = p / (H * 2.0);
	vec3 col = textureGrad(TEXTURE, uv, dFdx(g), dFdy(g)).rgb;
	col *= 1.0 - 0.45 * smoothstep(-0.10, 0.0, d);
	col += vec3(0.13) * smoothstep(0.0, -0.42, p.y + 0.05) * step(p.y, 0.0);
	float w = (wp.x + wp.y) / 500.0 - fract(TIME * 0.08) * 14.0 + 1.5;
	col += vec3(0.30, 0.26, 0.24) * exp(-w * w * 14.0);
	float edge = smoothstep(-0.034 - aa, -0.034 + aa, d);
	vec3 rc = mix(rim.rgb * 1.15 + 0.12, rim.rgb * 0.62, UV.y);
	col = mix(col, rc, edge);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float glow = exp(-max(d, 0.0) * 42.0) * 0.45 * (1.0 - smoothstep(0.045, 0.07, d));
	// Over an uncovered spot the glow turns into a dark shadow, which lifts the tile off the picture.
	float shadow = exp(-max(d, 0.0) * 30.0) * 0.8 * (1.0 - smoothstep(0.045, 0.07, d));
	COLOR = vec4(mix(mix(rim.rgb, vec3(0.03, 0.0, 0.015), ghost), col, inside), max(inside, mix(glow, shadow, ghost)));
}
