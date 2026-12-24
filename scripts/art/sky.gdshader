shader_type canvas_item;
// The night sky: six colours from top to horizon with ordered dithering between them.

uniform vec3 bands[6] : source_color;
uniform float height = 272.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = floor(at);
	// Four shades between each pair of colours: smooth, but still drawn with a small palette.
	float t = clamp(p.y / height, 0.0, 1.0) * 20.0;
	float s = min(floor(t + (bayer(p) - 0.5) * 0.9 + 0.5), 20.0) / 4.0;
	int i = min(int(floor(s)), 4);
	COLOR = vec4(mix(bands[i], bands[i + 1], s - float(i)), 1.0);
}
