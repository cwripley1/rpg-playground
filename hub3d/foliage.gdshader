shader_type spatial;
// Trees, bushes and rocks of the 2.5D hub. Anything between the camera and the hero
// fades out in a fine dither pattern, so he is never hidden behind a tree.

uniform vec3 hero_pos = vec3(0.0);
uniform float clear_radius = 1.6;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 target = hero_pos + vec3(0.0, 0.8, 0.0);
	vec3 seg = target - cam;
	float t = clamp(dot(world - cam, seg) / dot(seg, seg), 0.0, 1.0);
	float dist = length(world - (cam + seg * t));
	// Only what is in front of the hero (seen from the camera) fades.
	float fade = (1.0 - smoothstep(clear_radius * 0.6, clear_radius, dist)) * step(t, 0.97);
	// A 4x4 ordered dither, cheap on phones and keeps the low-poly look.
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0;
	if (fade * 0.85 > threshold) {
		discard;
	}
	ALBEDO = pow(COLOR.rgb, vec3(2.2));   // the tree colors are picked as on screen
	ROUGHNESS = 0.9;
}
