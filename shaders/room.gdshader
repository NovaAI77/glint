shader_type canvas_item;
// Gives a still picture depth: the edges of the room sit nearer than the middle,
// so they slide further when the view moves.
uniform vec2 cam = vec2(0.0);
uniform float depth = 0.03;
void fragment() {
	vec2 c = UV - 0.5;
	float near = smoothstep(0.05, 0.75, length(c * vec2(1.0, 1.15)));
	COLOR = texture(TEXTURE, clamp(UV - cam * depth * (near - 0.35), 0.001, 0.999));
}
