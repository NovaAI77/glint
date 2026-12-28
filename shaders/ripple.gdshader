shader_type canvas_item;
// Bends what's behind it as a shockwave goes by. Computers only.
uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear;
uniform float size = 784.0;
uniform vec4 waves[3]; // centre x and y, radius, strength in pixels
varying vec2 at;
void vertex() { at = UV * size; }
void fragment() {
	vec2 push = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		if (waves[i].w <= 0.01) { continue; }
		vec2 p = at - waves[i].xy;
		float r = max(length(p), 0.001);
		float d = (r - waves[i].z) / 34.0;
		push -= p / r * exp(-d * d) * waves[i].w * sin(clamp(d, -1.6, 1.6) + 1.2);
	}
	float px = 1.0 / max(fwidth(at.x), 0.0001); // board pixels to screen pixels
	vec2 o = push * px * SCREEN_PIXEL_SIZE;
	vec3 c = textureLod(behind, SCREEN_UV + o, 0.0).rgb;
	c.r = textureLod(behind, SCREEN_UV + o * 1.18, 0.0).r;
	c.b = textureLod(behind, SCREEN_UV + o * 0.84, 0.0).b;
	COLOR = vec4(c, clamp(length(push) * 2.0, 0.0, 1.0));
}
