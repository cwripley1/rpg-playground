shader_type spatial;
// The pond south of the shrine: gentle waves and a moving shimmer.
render_mode specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.07, 0.30, 0.48);
uniform vec3 shallow : source_color = vec3(0.20, 0.62, 0.72);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.3 + world.x * 1.7) * 0.02 + cos(TIME * 1.1 + world.z * 2.1) * 0.02;
}

void fragment() {
	float ripple = sin(world.x * 5.0 + TIME * 1.6) * sin(world.z * 4.0 - TIME * 1.2);
	float glint = smoothstep(0.82, 1.0, ripple);
	ALBEDO = mix(deep, shallow, 0.5 + 0.5 * ripple) + vec3(glint * 0.5);
	EMISSION = vec3(glint * 0.35);
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
}
