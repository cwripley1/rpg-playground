shader_type spatial;
// The Life Tree's leaves (view3d_v2/glade_v2.gd). The same leaf cards as foliage_v2, but
// their colour follows the story: grey while the gems are gone, greener with each gem
// found (greenness 0 to 1), and glowing softly once the shrine is lit (bloom 0 to 1).
render_mode cull_disabled, specular_disabled;

uniform sampler2D leaf_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 hero_pos = vec3(0.0);
uniform float clear_radius = 1.9;
uniform float greenness : hint_range(0.0, 1.0) = 0.0;
uniform float bloom : hint_range(0.0, 1.0) = 0.0;
uniform vec3 grey_tint = vec3(0.68, 0.66, 0.62);
uniform vec3 bloom_tint = vec3(1.0, 0.86, 0.52);

varying vec3 world_pos;
varying float top_bias;
varying vec3 tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top_bias = clamp(1.0 - UV.y, 0.0, 1.0);
	tint = COLOR.rgb;
	// A slow breeze; grey leaves hang almost still, green ones move.
	float sway = mix(0.015, 0.07, greenness);
	float gust = sin(TIME * 1.1 + world_pos.x * 0.5 + world_pos.z * 0.4) * sway;
	VERTEX.x += gust * top_bias;
	VERTEX.z += gust * 0.4 * top_bias;
	NORMAL = normalize(vec3(VERTEX.x * 0.35, 0.85, VERTEX.z * 0.35));
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 target = hero_pos + vec3(0.0, 0.85, 0.0);
	vec3 seg = target - cam;
	float seg_len_sq = max(dot(seg, seg), 0.0001);
	float t = clamp(dot(world_pos - cam, seg) / seg_len_sq, 0.0, 1.0);
	float dist = length(world_pos - (cam + seg * t));
	float fade = (1.0 - smoothstep(clear_radius * 0.55, clear_radius, dist)) * step(t, 0.96);

	vec4 tex = texture(leaf_tex, UV);
	if (tex.a < 0.45) {
		discard;
	}
	if (fade > 0.01) {
		ivec2 fp = ivec2(FRAGCOORD.xy) % 4;
		int idx = fp.x + fp.y * 4;
		float bayer = float((idx * 7 + (fp.x ^ fp.y) * 3) % 16) / 16.0;
		if (fade * 0.88 > bayer) {
			discard;
		}
	}

	vec3 green = tex.rgb * mix(vec3(1.0), pow(tint, vec3(2.2)), 0.35);
	float lum = dot(tex.rgb, vec3(0.30, 0.55, 0.15));
	vec3 grey = grey_tint * (0.55 + lum * 0.9);
	vec3 col = mix(grey, green, greenness);
	col *= mix(vec3(0.84, 0.88, 0.92), vec3(1.10, 1.08, 0.96), top_bias);
	ALBEDO = col;
	EMISSION = bloom_tint * bloom * 0.32 * top_bias + green * bloom * 0.12;
	ROUGHNESS = 0.9;
}
