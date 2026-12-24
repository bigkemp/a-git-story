shader_type canvas_item;
// The Forgetting: slow banks of fog that fill the gaps between the islands. `top` is the world
// height where it starts and `depth` how far down until it is at its thickest.

uniform vec4 tint : source_color = vec4(0.35, 0.32, 0.5, 1.0);
uniform float top = 236.0;
uniform float depth = 40.0;
uniform float speed = 6.0;
uniform float strength = 0.9;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = floor(world);
	vec2 q = vec2(p.x + TIME * speed, p.y * 2.4) / 34.0 + 64.0;
	float n = noise(q) * 0.65 + noise(q * 2.3 - vec2(TIME * speed * 0.02, 0.0)) * 0.35;
	float a = clamp((p.y - top) / depth + (n - 0.62) * 1.5, 0.0, 1.0);
	a = floor(a * 5.0 + bayer(p + vec2(4096.0))) / 5.0;
	// Crests catch the light.
	COLOR = vec4(tint.rgb * (0.82 + 0.4 * n), a * strength * tint.a);
}
