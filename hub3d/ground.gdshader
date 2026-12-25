shader_type spatial;
// The ground of the 2.5D hub, drawn on the graphics chip so it costs no textures:
// kind 0 grass, 1 dirt path, 2 cobblestones. The instance color sets the base tint.

uniform int kind = 0;

varying vec3 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec2 p = world.xz;
	float n = noise(p * 1.3) * 0.6 + noise(p * 4.1) * 0.3 + noise(p * 11.0) * 0.1;
	if (kind == 0) {
		ALBEDO = base * mix(0.82, 1.15, n);
		ROUGHNESS = 0.95;
	} else if (kind == 1) {
		float speck = step(0.93, hash(floor(p * 18.0)));
		ALBEDO = base * mix(0.85, 1.1, n) * (1.0 - speck * 0.25);
		ROUGHNESS = 1.0;
	} else {
		// Rounded stones, offset every other row like a laid path, with dark gaps.
		vec2 q = p * 2.4;
		q.x += mod(floor(q.y), 2.0) * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q) - 0.5;
		float r = length(max(abs(f) - vec2(0.28, 0.24), 0.0)) - 0.12;
		float stone = 1.0 - smoothstep(0.0, 0.05, r);
		float shade = mix(0.82, 1.08, hash(cell)) * mix(0.92, 1.04, n);
		float dome = 1.0 - clamp(length(f) * 1.1, 0.0, 1.0) * 0.18;
		vec3 gap = base * 0.42;
		ALBEDO = mix(gap, base * shade * dome, stone);
		ROUGHNESS = mix(1.0, 0.7, stone);
	}
}
