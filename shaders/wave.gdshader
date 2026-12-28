shader_type canvas_item;
render_mode blend_add;
// A shockwave: a crisp leading edge with light trailing inside it, and a flash in the middle.
uniform vec4 tint : source_color = vec4(1.0, 0.75, 0.35, 1.0);
uniform float size = 500.0;   // quad width in board pixels
uniform float radius = 0.0;
uniform float trail = 60.0;
uniform float strength = 1.0;
uniform float flash = 0.0;    // the glow in the middle
uniform float flash_size = 90.0;
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = length(p);
	float a = atan(p.y, p.x);
	float d = radius - r;
	float rays = 0.82 + 0.18 * sin(a * 9.0 + radius * 0.01) * sin(a * 5.0 - 1.3);
	float line = exp(-d * d / 26.0);
	float body = (d > 0.0 ? exp(-d / trail) : exp(d / 5.0)) * rays;
	float open = smoothstep(0.0, 30.0, radius);
	vec3 col = vec3(1.0, 0.97, 0.9) * line * 0.85 + tint.rgb * body * 0.6;
	col *= strength * open;
	float f = exp(-r * r / (flash_size * flash_size));
	col += (tint.rgb * f + vec3(1.0, 0.95, 0.88) * pow(f, 6.0) * 0.8) * flash;
	col *= 1.0 - smoothstep(0.43, 0.5, length(UV - 0.5));
	COLOR = vec4(col, 1.0);
}
