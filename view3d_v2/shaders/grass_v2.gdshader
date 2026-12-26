shader_type spatial;
// Soft illustrated meadow grass tuft shader for view3d_v2.
// Upward normals prevent dark spiky self-shadow clutter; gentle rolling wind and
// smooth hero parting make walking through meadows feel alive.
render_mode cull_disabled, specular_disabled;

uniform sampler2D tuft_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 hero_pos = vec3(0.0);
uniform float push_radius = 0.85;
uniform float wind_strength = 0.09;

varying float height;
varying vec3 tint;

void vertex() {
	height = clamp(1.0 - UV.y, 0.0, 1.0); // UV.y = 1 at bottom, 0 at top
	tint = COLOR.rgb;
	vec3 root = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 1.55 + root.x * 0.65 + root.z * 0.5)
		+ 0.4 * sin(TIME * 2.9 + root.x * 1.4 - root.z * 0.9);
	vec3 offset = vec3(gust, 0.0, gust * 0.35) * wind_strength * height * height;
	vec2 away = root.xz - hero_pos.xz;
	float near = smoothstep(push_radius, 0.15, length(away));
	offset.xz += normalize(away + vec2(0.0001)) * near * 0.28 * height;
	offset.y -= near * 0.12 * height;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(offset, 0.0)).xyz;
	// Lit identically to the flat ground beneath — zero ugly black blades!
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 tex = texture(tuft_tex, UV);
	if (tex.a < 0.45) {
		discard;
	}
	vec3 col = tex.rgb * pow(tint, vec3(2.2));
	// Warm golden highlight near tips
	col *= mix(vec3(0.88, 0.93, 0.86), vec3(1.12, 1.10, 0.94), height);
	ALBEDO = col;
	ROUGHNESS = 0.92;
}
