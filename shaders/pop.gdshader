shader_type canvas_item;
render_mode blend_premul_alpha;
// A cleared tile: it flares, zoom-blurs outward and burns away into light.
uniform vec4 rim : source_color = vec4(1.0, 0.2, 0.5, 1.0);
uniform float k = 0.0;     // 0 to 1
uniform float seed = 0.0;
uniform float room = 2.6;  // how much bigger the quad is than the tile
uniform int taps = 7;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1)) + seed) * 45758.5); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float box(vec2 p, float h, float r) {
	vec2 q = abs(p) - (h - r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = (UV - 0.5) * room;
	float grow = 1.05 + 0.16 * (1.0 - pow(1.0 - k, 3.0));
	vec2 q = p / grow;
	vec3 pic = vec3(0.0);
	float mask = 0.0;
	for (int i = 0; i < taps; i++) {
		vec2 c = q * (1.0 - 0.30 * k * float(i) / float(taps));
		float m = 1.0 - smoothstep(-0.012, 0.012, box(c, 0.43, 0.085));
		pic += textureLod(TEXTURE, clamp(c / 0.86 + 0.5, 0.0, 1.0), 0.5 + k * 2.0).rgb * m;
		mask += m;
	}
	pic /= max(mask, 0.001);
	float rd = box(q, 0.43, 0.085); // the tile's own frame
	pic = mix(pic * (1.0 - 0.45 * smoothstep(-0.10, 0.0, rd)), rim.rgb * 1.05 + 0.08, smoothstep(-0.045, -0.028, rd));
	mask /= float(taps);
	// Burn away from the middle out, with a glowing edge.
	float n = noise(q * 7.0) * 0.6 + noise(q * 15.0) * 0.4;
	float th = smoothstep(0.02, 0.62, k) * 1.75;
	float front = n * 0.46 + length(q) * 1.45 + 0.10 - th;
	float keep = smoothstep(0.0, 0.14, front);
	float ember = smoothstep(-0.07, 0.02, front) * (1.0 - smoothstep(0.02, 0.20, front));
	float heat = 1.0 - smoothstep(0.0, 0.30, k);
	vec3 hot = mix(rim.rgb, vec3(1.0, 0.96, 0.9), 0.55);
	vec3 col = pic * (1.15 + 0.75 * heat) + hot * heat * 0.10;
	float a = mask * keep;
	float r2 = dot(p, p);
	float fade = (1.0 - k) * (1.0 - k);
	vec3 light = hot * ember * mask * 0.95;
	light += rim.rgb * exp(-r2 * 3.0) * 0.55 * fade * smoothstep(0.0, 0.08, k);
	light += hot * exp(-r2 * 14.0) * 0.55 * fade * smoothstep(0.0, 0.10, k);
	float edge = 1.0 - smoothstep(0.6, 1.0, length(UV - 0.5) * 2.0);
	COLOR = vec4(col * a + light * edge, a);
}
