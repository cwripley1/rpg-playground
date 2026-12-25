shader_type spatial;
// Tall grass blades for the 2.5D hub. Each blade sways in the wind, and bends away
// from the hero (and pushes down a little) when he walks through it.
render_mode cull_disabled, specular_disabled;

uniform vec3 root_color : source_color = vec3(0.16, 0.38, 0.12);
uniform vec3 tip_color : source_color = vec3(0.62, 0.86, 0.32);
uniform vec3 hero_pos = vec3(0.0);
uniform float push_radius = 0.9;
uniform float wind_strength = 0.10;

varying float height;
varying vec3 tint;

void vertex() {
	height = UV.y;                       // 0 at the root, 1 at the tip
	tint = COLOR.rgb;
	vec3 root = MODEL_MATRIX[3].xyz;     // where this blade grows (each blade is one instance)
	float gust = sin(TIME * 1.7 + root.x * 0.8 + root.z * 0.5) + 0.45 * sin(TIME * 3.3 + root.x * 1.9 - root.z);
	vec3 offset = vec3(gust, 0.0, gust * 0.35) * wind_strength * height * height;
	vec2 away = root.xz - hero_pos.xz;
	float near = smoothstep(push_radius, 0.15, length(away));
	offset.xz += normalize(away + vec2(0.0001)) * near * 0.32 * height;
	offset.y -= near * 0.14 * height;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(offset, 0.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);        // lit like the ground, from either side
}

void fragment() {
	ALBEDO = mix(root_color, tip_color, height) * tint;
	ROUGHNESS = 0.9;
}
