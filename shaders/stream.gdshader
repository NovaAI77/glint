shader_type canvas_item;
// A glossy golden liquid jet: round and solid at the start, rippling along its length
// and breaking into beads by the end.
uniform float len = 400.0;
uniform float speed = 1100.0;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float along = UV.x * len;
	float y = (UV.y - 0.5) * 2.0;
	float run = along - TIME * speed + seed * 97.0;
	float swell = noise(vec2(run * 0.022, seed)) * 0.6 + noise(vec2(run * 0.06, seed + 5.0)) * 0.4;
	float broken = smoothstep(0.45, 1.0, UV.x);
	float r = mix(0.50 + 0.22 * swell, 0.30 + 1.05 * (swell - 0.36), broken);
	y += (noise(vec2(run * 0.015, seed + 9.0)) - 0.5) * 0.45 * UV.x;
	float soft = fwidth(y) * 1.3;
	float body = smoothstep(r + soft, r - soft, abs(y)) * step(0.03, r);
	float n = clamp(y / max(r, 0.03), -1.0, 1.0);
	float nz = sqrt(1.0 - n * n);
	// ripples bend the surface, so the light on it dances
	float rip = (noise(vec2(run * 0.09, y * 3.0 + seed)) - 0.5) + 0.5 * (noise(vec2(run * 0.21, y * 5.0)) - 0.5);
	vec3 nrm = normalize(vec3(rip * 0.9, n + rip * 0.35, nz + 0.15));
	vec3 col = mix(vec3(0.62, 0.34, 0.01), vec3(1.0, 0.80, 0.16), pow(nz, 0.8));
	col = mix(col, vec3(1.0, 0.93, 0.52), smoothstep(0.1, 0.8, n + rip) * 0.65); // light gathered on the far side
	float spec = pow(max(dot(nrm, normalize(vec3(0.15, -0.62, 0.72))), 0.0), 38.0);
	float glint = pow(max(dot(nrm, normalize(vec3(-0.35, 0.55, 0.6))), 0.0), 22.0) * 0.45;
	col += vec3(1.0, 0.98, 0.88) * (spec * 1.3 + glint);
	COLOR = vec4(col, body * mix(0.80, 0.97, 1.0 - nz + spec));
}
