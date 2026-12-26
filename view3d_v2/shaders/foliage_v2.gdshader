shader_type spatial;
// Alpha-cutout pixel-art foliage shader for trees and bushes in view3d_v2.
// Features gentle breathing breeze, warm sunlit crown tint vs cool forest shadow,
// and Bayer 4x4 dither fade when geometry sits between camera and hero.
render_mode cull_disabled, specular_disabled;

uniform sampler2D leaf_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 hero_pos = vec3(0.0);
uniform float clear_radius = 1.65;
uniform float sway_strength = 0.06;

varying vec3 world_pos;
varying float top_bias;
varying vec3 tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top_bias = clamp(1.0 - UV.y, 0.0, 1.0);
	tint = COLOR.rgb;
	// Gentle breeze sway biased to the top/edges of the leaf card
	float gust = sin(TIME * 1.4 + world_pos.x * 0.7 + world_pos.z * 0.6) * sway_strength;
	VERTEX.x += gust * top_bias;
	VERTEX.z += gust * 0.4 * top_bias;
	// Softer rounded normal so foliage never shows harsh flat dark polygons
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
	// Smooth 4x4 Bayer dither fade when obstructing the hero
	if (fade > 0.01) {
		ivec2 fp = ivec2(FRAGCOORD.xy) % 4;
		int idx = fp.x + fp.y * 4;
		float bayer = float((idx * 7 + (fp.x ^ fp.y) * 3) % 16) / 16.0;
		if (fade * 0.88 > bayer) {
			discard;
		}
	}

	vec3 col = tex.rgb * mix(vec3(1.0), pow(tint, vec3(2.2)), 0.35);
	// Warm sunlit crown top, cool shadowed bottom
	col *= mix(vec3(0.84, 0.90, 0.92), vec3(1.10, 1.08, 0.94), top_bias);

	ALBEDO = col;
	ROUGHNESS = 0.88;
}
