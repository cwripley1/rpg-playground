shader_type spatial;
// HD-2D water shader for view3d_v2: uses baked shoreline distance (world_data.r) for
// crystal-clear shallow turquoise -> deep sapphire gradients, animated lapping foam rings,
// dual-scrolling Voronoi caustics, gentle vertex ripples, and crisp sky glints.
render_mode blend_mix, specular_schlick_ggx, depth_draw_opaque;

uniform sampler2D caustics_tex : source_color, filter_linear, repeat_enable;
uniform sampler2D world_data : filter_linear, repeat_disable;
uniform vec4 world_bounds = vec4(-8.0, -8.0, 76.0, 56.0);

uniform vec3 shallow_color : source_color = vec3(0.22, 0.74, 0.79);
uniform vec3 deep_color : source_color = vec3(0.06, 0.27, 0.49);
uniform vec3 foam_color : source_color = vec3(0.93, 0.98, 1.0);
uniform vec3 sky_tint : source_color = vec3(0.58, 0.80, 0.96);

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
	float wave = sin(world_pos.x * 1.4 + TIME * 1.5) * 0.018
		+ cos(world_pos.z * 1.7 - TIME * 1.2) * 0.016;
	VERTEX.y += wave;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 uv_map = (p - world_bounds.xy) / world_bounds.zw;
	vec4 data = texture(world_data, clamp(uv_map, vec2(0.0), vec2(1.0)));

	// Exact signed shoreline factor baked in world_data.r: 0 on land, rising into water
	float depth_raw = clamp((data.r - 0.10) / 0.55, 0.0, 1.0);
	float depth_n = noise(p * 1.6 + TIME * 0.12) * 0.08;
	float depth = clamp(depth_raw + depth_n, 0.0, 1.0);

	// Dual-scrolling Voronoi caustic webbing (zero polka dots!)
	vec2 warp = vec2(noise(p * 1.1 + TIME * 0.25), noise(p * 1.2 - TIME * 0.22 + 5.1)) * 0.12;
	float c1 = texture(caustics_tex, p * 0.34 + warp + vec2(TIME * 0.032, TIME * 0.021)).r;
	float c2 = texture(caustics_tex, p * 0.26 - warp * 0.8 + vec2(-TIME * 0.024, TIME * 0.035)).r;
	float caustics = pow(clamp((c1 * 0.6 + c2 * 0.65), 0.0, 1.0), 1.6);

	vec3 water = mix(shallow_color, deep_color, smoothstep(0.02, 0.85, depth));
	// Caustics show brighter in shallow clear water
	water += vec3(0.45, 0.82, 0.88) * caustics * mix(0.55, 0.20, depth);

	// Fresnel-like subtle sky sheen toward grazing view angles
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);
	water = mix(water, sky_tint, fresnel * 0.32);

	// Animated shoreline foam hugging banks and island!
	float foam_dist = data.r;
	float wave_edge = sin(foam_dist * 32.0 - TIME * 2.2 + noise(p * 2.5) * 3.0);
	float outer_foam = smoothstep(0.18, 0.11, foam_dist) * smoothstep(0.04, 0.10, foam_dist);
	float ripple_ring = smoothstep(0.68, 0.94, wave_edge) * smoothstep(0.32, 0.14, foam_dist);
	float foam = clamp(outer_foam * 0.80 + ripple_ring * 0.45, 0.0, 1.0);
	water = mix(water, foam_color, foam);

	// Gentle crisp sparkling sun glints
	float glint_n = noise(p * 3.8 + vec2(TIME * 0.55, -TIME * 0.42)) * noise(p * 4.3 - vec2(TIME * 0.38, TIME * 0.48));
	float glint = smoothstep(0.56, 0.68, glint_n) * (1.0 - foam * 0.5);
	water += vec3(0.95, 0.98, 1.0) * glint * 0.48;

	ALBEDO = water;
	EMISSION = vec3(0.82, 0.95, 1.0) * (glint * 0.28 + foam * 0.05);
	ROUGHNESS = mix(0.12, 0.42, foam);
	METALLIC = 0.0;
	ALPHA = mix(0.78, 0.95, depth);
}
