shader_type spatial;
// The Life Tree's leaves (view3d_v2/glade_v2.gd). Illustrated leaf cards whose colour
// follows the story: silvery-ash grey while the gems are gone, rich emerald green as gems
// return (greenness 0 to 1), and radiant sunlit spring-gold glow once lit (bloom 0 to 1).
render_mode cull_disabled, specular_disabled;

uniform sampler2D leaf_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 hero_pos = vec3(0.0);
uniform float clear_radius = 1.9;
uniform float greenness : hint_range(0.0, 1.0) = 0.0;
uniform float bloom : hint_range(0.0, 1.0) = 0.0;
uniform vec3 grey_tint = vec3(0.70, 0.72, 0.76);
uniform vec3 bloom_tint = vec3(1.0, 0.90, 0.50);

varying vec3 world_pos;
varying float top_bias;
varying vec3 tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top_bias = clamp(1.0 - UV.y, 0.0, 1.0);
	tint = COLOR.rgb;
	// A slow breeze: dormant grey leaves hang nearly still, living green ones rustle gently.
	float sway = mix(0.014, 0.075, greenness);
	float gust = sin(TIME * 1.15 + world_pos.x * 0.55 + world_pos.z * 0.45) * sway;
	VERTEX.x += gust * top_bias;
	VERTEX.z += gust * 0.42 * top_bias;
	NORMAL = normalize(vec3(VERTEX.x * 0.32, 0.88, VERTEX.z * 0.32));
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

	// Vibrant sunlit emerald-spring foliage vs cool silvery-ash dormant foliage
	vec3 base_green = tex.rgb * mix(vec3(1.0), pow(tint, vec3(2.2)), 0.38);
	vec3 lush_green = mix(base_green, base_green * vec3(1.04, 1.24, 0.82) + vec3(0.03, 0.06, 0.01), 0.55);
	float lum = dot(tex.rgb, vec3(0.30, 0.55, 0.15));
	vec3 grey = grey_tint * (0.42 + lum * 0.95);
	vec3 col = mix(grey, lush_green, greenness);
	// Warm golden-green crown highlight when lit
	col = mix(col, col * vec3(1.12, 1.18, 0.86) + vec3(0.06, 0.07, 0.01), bloom * top_bias * 0.65);
	col *= mix(vec3(0.80, 0.86, 0.94), vec3(1.12, 1.10, 0.96), top_bias);
	ALBEDO = col;
	EMISSION = bloom_tint * bloom * (0.28 * top_bias + 0.06) + lush_green * bloom * 0.24;
	ROUGHNESS = 0.88;
}
