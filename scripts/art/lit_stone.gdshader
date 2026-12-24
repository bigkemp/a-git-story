shader_type canvas_item;
// Island stone lit by the lamps, spells and staff around it. LightField feeds the lights in; the
// normal map gives each stone its bevel. Light falls in dithered steps so it stays pixel art.

const int MAX_LIGHTS = 14;
uniform sampler2D normals : filter_nearest;
uniform vec4 lights[14];      // world x, y, radius, power
uniform vec4 light_colors[14];
uniform int light_count = 0;
uniform vec3 ambient = vec3(1.0);
varying vec2 world;
varying float ink;   // 1 on the plain outline, which has no texture: light would speckle it

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	ink = step(COLOR.r + COLOR.g + COLOR.b, 0.3);
}

float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec4 albedo = texture(TEXTURE, UV);
	vec4 n = texture(normals, UV);
	vec3 nn = vec3(n.rg * 2.0 - 1.0, 0.55);
	vec2 p = floor(world) + 0.5;
	float d = bayer(floor(world) + vec2(4096.0));
	vec3 lit = vec3(0.0);
	for (int i = 0; i < light_count; i++) {
		vec2 to = lights[i].xy - p;
		float dist = length(to) / lights[i].z;
		if (dist < 1.0) {
			float fall = (1.0 - dist) * (1.0 - dist);
			float facing = clamp(dot(nn, normalize(vec3(to / lights[i].z, 0.35))) + 0.35, 0.0, 1.5);
			lit += light_colors[i].rgb * fall * facing * lights[i].w;
		}
	}
	lit = floor(lit * 7.0 + d) / 7.0;
	vec3 shaded = COLOR.rgb * ambient;
	// A little of the raw light too, so near-black joints still catch the glow.
	COLOR.rgb = mix(shaded + (albedo.rgb * 1.5 + 0.035) * lit, albedo.rgb * 1.1, n.b);
	if (ink > 0.5) {
		COLOR.rgb = vec3(0.043, 0.039, 0.035);
	}
}
