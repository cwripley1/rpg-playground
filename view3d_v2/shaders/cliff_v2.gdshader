shader_type spatial;
// Stratified cliff & cavern wall shader for view3d_v2.
// Uses pixel-art strata texture on vertical faces, top cap tint (sand/moss/slate),
// subtle bottom crevice darkening, optional glowing ember veins, and hero dither fade.
render_mode specular_schlick_ggx;

uniform sampler2D side_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D top_tex : source_color, filter_nearest, repeat_enable;
uniform vec3 top_tint : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 side_tint : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 hero_pos = vec3(0.0);
uniform float clear_radius = 1.65;
uniform float ember_glow = 0.0;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 target = hero_pos + vec3(0.0, 0.85, 0.0);
	vec3 seg = target - cam;
	float seg_len_sq = max(dot(seg, seg), 0.0001);
	float t = clamp(dot(world_pos - cam, seg) / seg_len_sq, 0.0, 1.0);
	float dist = length(world_pos - (cam + seg * t));
	float fade = (1.0 - smoothstep(clear_radius * 0.55, clear_radius, dist)) * step(t, 0.96);
	if (fade > 0.01) {
		ivec2 fp = ivec2(FRAGCOORD.xy) % 4;
		int idx = fp.x + fp.y * 4;
		float bayer = float((idx * 7 + (fp.x ^ fp.y) * 3) % 16) / 16.0;
		if (fade * 0.88 > bayer) {
			discard;
		}
	}

	float is_top = smoothstep(0.55, 0.82, world_nrm.y);
	// Triplanar-style horizontal UVs for crisp unstretched rock strata
	vec2 side_uv = abs(world_nrm.x) > abs(world_nrm.z)
		? vec2(world_pos.z * 0.45, -world_pos.y * 0.45)
		: vec2(world_pos.x * 0.45, -world_pos.y * 0.45);
	vec3 c_side = texture(side_tex, side_uv).rgb * side_tint;
	vec3 c_top = texture(top_tex, world_pos.xz * 0.5).rgb * top_tint;

	// Subtle ambient occlusion near the base of the cliff
	float base_ao = mix(0.68, 1.0, smoothstep(0.0, 0.85, world_pos.y));
	vec3 col = mix(c_side * base_ao, c_top, is_top);

	// Detect warm ember veins painted in cave_side.png and pulse them!
	float vein = smoothstep(0.35, 0.72, c_side.r - c_side.b) * (1.0 - is_top) * ember_glow;
	float pulse = 0.8 + 0.35 * sin(TIME * 2.4 + world_pos.x * 0.9 + world_pos.z * 0.7);

	ALBEDO = col;
	EMISSION = vec3(1.0, 0.44, 0.12) * vein * pulse * 2.2;
	ROUGHNESS = mix(0.92, 0.98, is_top);
	METALLIC = 0.0;
}
