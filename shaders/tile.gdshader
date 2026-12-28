shader_type canvas_item;
// Rounded picture tile: coloured rim, outer glow, gloss and a shine that sweeps the board.
uniform vec4 rim : source_color = vec4(1.0, 0.2, 0.5, 1.0);
varying vec2 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
float box(vec2 p, float h, float r) {
	vec2 q = abs(p) - (h - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	const float H = 0.43;
	vec2 p = UV - 0.5;
	float d = box(p, H, 0.085);
	float aa = fwidth(d);
	vec2 uv = clamp(p / (H * 2.0) + 0.5, 0.0, 1.0);
	vec3 col = texture(TEXTURE, uv).rgb;
	col *= 1.0 - 0.45 * smoothstep(-0.10, 0.0, d);
	col += vec3(0.13) * smoothstep(0.0, -0.42, p.y + 0.05) * step(p.y, 0.0);
	float s = (wp.x + wp.y) / 500.0 - fract(TIME * 0.13) * 9.0 + 1.5;
	col += vec3(0.30, 0.26, 0.24) * exp(-s * s * 14.0);
	float edge = smoothstep(-0.034 - aa, -0.034 + aa, d);
	vec3 rc = mix(rim.rgb * 1.15 + 0.12, rim.rgb * 0.62, UV.y);
	col = mix(col, rc, edge);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float glow = exp(-max(d, 0.0) * 42.0) * 0.45 * (1.0 - smoothstep(0.045, 0.07, d));
	COLOR = vec4(mix(rim.rgb, col, inside), max(inside, glow));
}
