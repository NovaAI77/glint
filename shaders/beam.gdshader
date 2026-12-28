shader_type canvas_item;
render_mode blend_add;
// A row or column blaster: two bright heads race out from the middle and leave a cooling trail.
uniform vec4 tint : source_color = vec4(1.0, 0.3, 0.6, 1.0);
uniform vec2 size = vec2(784.0, 170.0); // in board pixels
uniform float origin = 392.0;
uniform float reach = 0.0; // how far the heads have got
uniform float cool = 0.0;  // 0 to 1, the whole thing fading
float hash(float n) { return fract(sin(n * 127.1) * 43758.5); }
float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}
void fragment() {
	vec2 p = UV * size;
	float d = abs(p.x - origin);
	float y = p.y - size.y * 0.5;
	float behind = reach - d;               // pixels since the head went by
	float on = smoothstep(-26.0, 6.0, behind);
	float age = clamp(behind / 620.0 + cool * 1.1, 0.0, 1.0);
	float drift = noise(d * 0.012 - TIME * 7.0) * 0.6 + noise(d * 0.034 - TIME * 13.0) * 0.4;
	float thick = mix(15.0, 3.0, age) * (0.72 + 0.56 * drift);
	float core = exp(-y * y / (thick * thick * 0.32));
	float halo = exp(-abs(y) / (thick * 1.6 + 9.0));
	float fade = pow(1.0 - age, 1.6) * on;
	vec3 col = mix(tint.rgb, vec3(1.0, 0.97, 0.92), 0.78) * core * 1.15 * fade;
	col += tint.rgb * halo * 0.62 * fade * (0.8 + 0.4 * drift);
	// The head: a flare drawn out along its path.
	float h = behind;
	float stretch = h > 0.0 ? 92.0 : 15.0;
	float head = exp(-(h * h) / (stretch * stretch) - y * y / 330.0);
	float wide = exp(-(h * h) / (stretch * stretch * 1.7) - y * y / 2100.0);
	float live = 1.0 - smoothstep(0.0, 0.7, cool);
	col += (vec3(1.0, 0.97, 0.93) * head * 1.2 + tint.rgb * wide * 0.7) * live;
	col *= smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.88, UV.y);
	COLOR = vec4(col, 1.0);
}
