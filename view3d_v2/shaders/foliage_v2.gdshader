shader_type spatial;
// Alpha-cutout pixel-art foliage shader for trees and bushes in view3d_v2.
// Features gentle breathing breeze, warm sunlit crown tint vs cool forest shadow,
// and Bayer 4x4 dither fade when geometry sits between camera and hero.
render_mode cull_disabled, specular_disabled;

uniform sampler2D leaf_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 hero_pos = vec3(0.0);
uniform float clear_radius = 2.45;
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
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 target = hero_pos + vec3(0.0, 0.75, 0.0);
	vec3 seg = target - cam;
	float seg_len_sq = max(dot(seg, seg), 0.0001);
	float t = clamp(dot(world_pos - cam, seg) / seg_len_sq, 0.0, 1.0);
	float dist = length(world_pos - (cam + seg * t));
	// Any foliage pixel sitting south (closer to camera) of the hero inside the sight cone fades away
	float south_of_hero = step(hero_pos.z + 0.05, world_pos.z);
	float ray_fade = (1.0 - smoothstep(clear_radius * 0.40, clear_radius, dist)) * step(t, 0.99);
	float near_fade = (1.0 - smoothstep(1.2, 2.35, length(world_pos.xz - hero_pos.xz))) * south_of_hero;
	float fade = max(ray_fade * south_of_hero, near_fade);

	vec4 tex = texture(leaf_tex, UV);
	if (tex.a < 0.45) {
		discard;
	}
	// Smooth 4x4 Bayer dither fade when obstructing the hero
	if (fade > 0.05) {
		vec2 p = floor(FRAGCOORD.xy);
		float bayer = fract(dot(p, vec2(0.5, 0.25)) + fract(dot(p * 0.5, vec2(0.5, 0.25))) * 0.25);
		if (fade > bayer) {
			discard;
		}
	}

	vec3 col = tex.rgb * mix(vec3(1.0), pow(tint, vec3(2.2)), 0.35);
	// Warm sunlit crown top, cool shadowed bottom
	col *= mix(vec3(0.84, 0.90, 0.92), vec3(1.10, 1.08, 0.94), top_bias);

	ALBEDO = col;
	ROUGHNESS = 0.88;
}
