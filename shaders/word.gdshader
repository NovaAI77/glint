shader_type canvas_item;
// Big words: a gradient from top to bottom, with a line of light that crosses once.
uniform vec4 tint : source_color = vec4(1.0, 0.4, 0.65, 1.0);
uniform vec2 size = vec2(400.0, 140.0);
uniform float sweep = 0.0;
varying vec2 at;
void vertex() { at = VERTEX / size; }
void fragment() {
	float white = smoothstep(0.5, 0.9, COLOR.r); // leaves the dark outline alone
	vec3 c = mix(vec3(1.0, 0.98, 0.95), tint.rgb, smoothstep(0.30, 0.78, at.y));
	float s = at.x + at.y * 0.18 - mix(-0.3, 1.4, sweep);
	c += vec3(0.7) * exp(-s * s * 160.0);
	COLOR.rgb = mix(COLOR.rgb, c, white);
}
