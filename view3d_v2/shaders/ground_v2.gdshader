shader_type spatial;
// Continuous HD-2D terrain shader for view3d_v2.
// Blends crisp pixel-art ground textures organically using a tiny baked weight map
// (R=grass, G=dirt, B=sand, A=cave) and baked data map (R=water dist, G=AO, B=dark grass).
// Eliminates hard rectangular tile seams and grounds walls/cliffs with soft AO.
render_mode specular_schlick_ggx;

uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D dark_grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D cave_tex : source_color, filter_nearest, repeat_enable;

uniform sampler2D world_weights : filter_linear, repeat_disable;
uniform sampler2D world_data : filter_linear, repeat_disable;
uniform vec4 world_bounds = vec4(-8.0, -8.0, 76.0, 56.0); // min_x, min_z, size_x, size_z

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
	// Organic edge warp so biome transitions curve naturally instead of showing grid lines
	float warp_n = noise(p * 1.4) - 0.5;
	float warp_f = noise(p * 3.7 + 11.3) - 0.5;
	vec2 warped_p = p + vec2(warp_n * 0.42 + warp_f * 0.14, (noise(p * 1.5 + 4.7) - 0.5) * 0.42 + warp_f * 0.14);

	vec2 uv_map = (warped_p - world_bounds.xy) / world_bounds.zw;
	vec2 uv_exact = (p - world_bounds.xy) / world_bounds.zw;
	vec4 w = texture(world_weights, clamp(uv_map, vec2(0.0), vec2(1.0)));
	vec4 data = texture(world_data, clamp(uv_exact, vec2(0.0), vec2(1.0)));

	float wsum = max(w.r + w.g + w.b + w.a, 0.0001);
	w /= wsum;

	// Sharpen transition slightly so edges feel painted rather than blurry
	vec4 ws = pow(max(w, vec4(0.0)), vec4(2.2));
	ws /= max(ws.r + ws.g + ws.b + ws.a, 0.0001);

	vec2 tuv = p * 0.5; // 1 texture tile = 2x2 world tiles (32px/world tile feel)
	vec3 c_grass = texture(grass_tex, tuv).rgb;
	vec3 c_dark = texture(dark_grass_tex, tuv).rgb;
	vec3 c_dirt = texture(dirt_tex, tuv).rgb;
	vec3 c_sand = texture(sand_tex, tuv).rgb;
	vec3 c_cave = texture(cave_tex, tuv).rgb;

	// Dark grass mask stored in data.b
	vec3 grass_mix = mix(c_grass, c_dark, smoothstep(0.25, 0.75, data.b));
	vec3 col = grass_mix * ws.r + c_dirt * ws.g + c_sand * ws.b + c_cave * ws.a;

	// Gentle broad macro variation so large fields never look repetitive
	float macro = noise(p * 0.22) * 0.65 + noise(p * 0.6) * 0.35;
	col *= mix(0.90, 1.09, macro);

	// Soft moving sunlit cloud dapple (subtle, warm outdoors; reduced inside cave)
	float cloud = smoothstep(0.45, 0.85, noise(p * 0.09 + vec2(TIME * 0.025, TIME * 0.012)));
	float outdoor = 1.0 - ws.a;
	col *= mix(1.0, 0.90 + 0.14 * (1.0 - cloud), outdoor * 0.7);

	// Wet darkened rim right next to water shorelines
	float shore = smoothstep(0.22, 0.02, data.r);
	col = mix(col, col * vec3(0.62, 0.60, 0.56), shore * 0.65);

	// Baked ambient occlusion from cliffs, trees, shrine walls, and boulders
	float ao = mix(0.52, 1.0, data.g);
	col *= ao;

	// Ground slightly richer tone so bright sand/grass stay crisp under sunlight
	col *= mix(vec3(0.88, 0.88, 0.84), vec3(0.96, 0.92, 0.92), ws.a);

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.60, shore * 0.7 + ws.a * 0.12);
	METALLIC = 0.0;
}
