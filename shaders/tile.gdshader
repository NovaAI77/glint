shader_type canvas_item;
// Rounded picture tile: coloured rim, outer glow, gloss, a shine that sweeps the board,
// and a little act of its own for each built-in picture.
uniform vec4 rim : source_color = vec4(1.0, 0.2, 0.5, 1.0);
uniform int act = -1; // 0 heart, 1 crown, 2 cocktail, 3 record, 4 note, 5 bolt, 6 disco ball, -1 the player's own
varying vec2 wp;
varying float ph; // each tile has its own timing, passed in through the vertex colour
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	ph = COLOR.r;
}
float box(vec2 p, float h, float r) {
	vec2 q = abs(p) - (h - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
float hash(float n) { return fract(sin(n * 91.7) * 43758.5453); }
vec2 rot(vec2 v, float a) { return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a)); }
float bump(float x, float at) { float d = (x - at) * 9.0; return exp(-d * d); }
void fragment() {
	const float H = 0.43;
	vec2 p = UV - 0.5;
	float d = box(p, H, 0.085);
	float aa = fwidth(d);
	vec2 c = p / (H * 2.0);
	// A turn comes round every 9 seconds or so and lasts about 2.
	float turn = TIME * 0.11 + ph * 7.0;
	float cyc = fract(turn);
	float on = smoothstep(0.0, 0.03, cyc) * (1.0 - smoothstep(0.17, 0.21, cyc));
	float s = cyc * 9.1;
	float light = 0.0;
	if (act == 0) { // heartbeat
		float b = on * (bump(fract(s * 1.2), 0.2) + 0.6 * bump(fract(s * 1.2), 0.45));
		c *= 0.98 - 0.11 * b;
		light = 0.30 * b;
	} else if (act == 1) { // tips from side to side
		c = rot(c * 0.95, 0.10 * on * sin(s * 7.0));
	} else if (act == 2) { // sloshes
		c *= 0.95;
		c.x += on * 0.030 * sin(s * 8.0 + c.y * 7.0) * smoothstep(0.45, 0.0, abs(c.y));
		c.y += on * 0.012 * sin(s * 8.0 + c.x * 9.0);
	} else if (act == 3) { // spins
		vec2 o = c - vec2(-0.003, -0.007);
		if (length(o) < 0.452) { c = vec2(-0.003, -0.007) + rot(o, -12.566 * smoothstep(0.0, 0.21, cyc)); }
	} else if (act == 4) { // bops along
		c = rot(c * 0.93, 0.09 * on * sin(s * 6.0));
		c.y += on * 0.045 * abs(sin(s * 6.0));
	} else if (act == 5) { // crackles
		float k = hash(floor(TIME * 20.0) + ph * 50.0);
		light = on * step(0.5, k) * 0.7 * k;
		c = c * 0.98 + on * (vec2(hash(k * 7.0), hash(k * 13.0)) - 0.5) * 0.018;
	} else if (act < 0) { // the player's own picture: a slow lean in
		c *= 1.0 - 0.07 * on * sin(clamp(cyc / 0.21, 0.0, 1.0) * PI);
	}
	vec2 uv = clamp(c + 0.5, 0.0, 1.0);
	vec3 col = texture(TEXTURE, uv).rgb;
	col += col * light * 1.6;
	// a star-shaped glint
	float who = floor(turn) + ph * 31.0;
	vec2 g = abs(p - (vec2(hash(who), hash(who + 4.0)) - 0.5) * 0.5);
	float tw = on * sin(clamp(cyc / 0.21, 0.0, 1.0) * PI);
	col += vec3(1.0, 0.95, 0.85) * tw * (exp(-g.x * 95.0 - g.y * 17.0) + exp(-g.y * 95.0 - g.x * 17.0)) * (act < 0 ? 0.6 : 1.0);
	col *= 1.0 - 0.45 * smoothstep(-0.10, 0.0, d);
	col += vec3(0.13) * smoothstep(0.0, -0.42, p.y + 0.05) * step(p.y, 0.0);
	float w = (wp.x + wp.y) / 500.0 - fract(TIME * 0.13) * 9.0 + 1.5;
	col += vec3(0.30, 0.26, 0.24) * exp(-w * w * 14.0);
	float edge = smoothstep(-0.034 - aa, -0.034 + aa, d);
	vec3 rc = mix(rim.rgb * 1.15 + 0.12, rim.rgb * 0.62, UV.y) * (1.0 + 0.5 * tw);
	col = mix(col, rc, edge);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float glow = exp(-max(d, 0.0) * 42.0) * (0.45 + 0.3 * tw) * (1.0 - smoothstep(0.045, 0.07, d));
	COLOR = vec4(mix(rim.rgb, col, inside), max(inside, glow));
}
