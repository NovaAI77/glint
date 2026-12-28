shader_type canvas_item;
// A chunky key covered in little mirror squares, like the disco ball.
uniform vec2 size = vec2(200.0, 60.0);
uniform vec3 tint : source_color = vec3(1.0, 0.24, 0.57);
uniform float cell = 12.0;
uniform float seed = 0.0;
uniform float glow = 0.0;  // pointed at
uniform float down = 0.0;  // pressed
uniform float off = 0.0;   // unavailable
float hash(vec2 p) { return fract(sin(dot(p + seed, vec2(127.1, 311.7))) * 43758.5453); }
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	float u = cell / 12.0;
	vec2 px = UV * size;
	float lip = mix(5.0, 1.5, down) * u;
	float r = min(15.0 * u, size.y * 0.36);
	vec2 mid = size * 0.5;
	float outer = box(px - mid, mid - 1.0, r);
	vec2 top = vec2(px.x, px.y - (down * 3.5 * u)) - vec2(mid.x, mid.y - 2.5 * u);
	float face = box(top, mid - vec2(2.0, 1.0 + 2.5 * u) , r);
	vec3 c = mix(tint, vec3(dot(tint, vec3(0.33))) * 0.8, off * 0.85);
	// the mirrors
	vec2 g = px / cell;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(id);
	float h2 = hash(id + 40.0);
	float shine = h < 0.42 ? 0.05 + 0.16 * h2 : (h < 0.76 ? 0.26 + 0.22 * h2 : (h < 0.85 ? 0.80 : -0.30 * h2));
	// a slow band of light crosses, and each mirror catches it at its own moment
	float band = (px.x + px.y * 0.7) / (90.0 * u) - TIME * 0.55 + h * 1.3 + seed;
	float hit = pow(max(0.0, cos(band * 0.75)), 26.0) * step(0.4, h2);
	shine += hit * (0.55 + 0.35 * glow) * (1.0 - off);
	shine += (f.x + f.y) * -0.16; // each one leans a little
	vec3 m = shine > 0.0 ? mix(c, vec3(1.0), clamp(shine, 0.0, 0.95)) : c * (1.0 + shine);
	float grout = smoothstep(0.43, 0.47, max(abs(f.x), abs(f.y)));
	m = mix(m, c * 0.78, grout);
	// light from above, and a calm patch behind the words
	m += vec3(0.26) * smoothstep(0.9, 0.0, length((px - vec2(size.x * 0.24, 0.0)) / vec2(size.x * 0.5, size.y * 0.8)));
	float calm = smoothstep(4.0 * u, -12.0 * u, box(px - mid, vec2(size.x * 0.5 - min(13.0 * u, size.x * 0.12), min(size.y * 0.30, 24.0 * u)), 10.0 * u));
	m = mix(m, c * 0.46, calm * 0.74);
	m *= 1.0 + 0.20 * glow - 0.16 * down - 0.25 * off;
	float rim = smoothstep(-3.2 * u, -1.6 * u, face);
	m = mix(m, mix(c, vec3(1.0), 0.68), rim * 0.9);
	vec3 key = c * 0.42;
	float aa = 0.9;
	float on_face = smoothstep(aa, -aa, face);
	float on_key = smoothstep(aa, -aa, outer);
	COLOR = vec4(mix(key, m, on_face), on_key);
}
