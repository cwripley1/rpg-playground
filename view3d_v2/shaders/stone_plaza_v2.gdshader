shader_type spatial;
// Warm carved sandstone flagstones for the Shrine plaza in view3d_v2.
// Applies subtle weathering, baked AO around shrine walls/pillars, and warm sheen.
render_mode specular_schlick_ggx;

uniform sampler2D stone_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D world_data : filter_linear, repeat_disable;
uniform vec4 world_bounds = vec4(-8.0, -8.0, 76.0, 56.0);
uniform vec3 shrine_center = vec3(29.5, 0.0, 17.5);

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 col = texture(stone_tex, p * 0.5).rgb * vec3(0.82, 0.77, 0.68);

	// Subtle block-to-block patina variation
	float macro = noise(p * 0.42) * 0.6 + noise(p * 1.45) * 0.4;
	col *= mix(0.84, 1.08, macro);

	// Decorative carved sanctuary halo ring painted around the shrine center
	float d = length(p - shrine_center.xz);
	float ring1 = smoothstep(0.11, 0.0, abs(d - 2.55));
	float ring2 = smoothstep(0.08, 0.0, abs(d - 2.10));
	float spoke_ang = abs(sin(atan(p.y - shrine_center.z, p.x - shrine_center.x) * 4.0));
	float spokes = smoothstep(0.09, 0.0, spoke_ang) * step(1.4, d) * step(d, 2.55);
	float inlay = clamp(ring1 + ring2 * 0.7 + spokes * 0.55, 0.0, 1.0);
	col = mix(col, vec3(0.86, 0.66, 0.28), inlay * 0.72);

	// Baked AO from perimeter walls & boulders
	vec2 uv_exact = (p - world_bounds.xy) / world_bounds.zw;
	vec4 data = texture(world_data, clamp(uv_exact, vec2(0.0), vec2(1.0)));
	col *= mix(0.62, 1.0, data.g);

	ALBEDO = col;
	ROUGHNESS = mix(0.80, 0.36, inlay * 0.75);
	METALLIC = inlay * 0.42;
}
