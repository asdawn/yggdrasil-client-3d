shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, cull_back;

uniform vec4 glint : source_color;
uniform float level;
uniform float motion;
varying float radius;

void vertex() {
	// Height relative to the piece's origin keeps the glint on moving joints.
	radius = dot(mat3(MODEL_MATRIX) * VERTEX, vec3(0.36, 1.0, 0.0));
}

void fragment() {
	float t = TIME * motion;
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);
	float phase = radius * 8.0 - t * (0.7 + 0.055 * level);
	float wave = 0.5 + 0.5 * sin(phase);
	float strength = (0.065 + level * 0.021) * rim + level * 0.0018;
	strength *= 0.8 + 0.2 * wave;
	strength += step(3.5, level) * pow(wave, 8.0) * (0.027 + level * 0.004);
	strength += step(8.5, level) * pow(1.0 - wave, 12.0) * 0.063;
	strength += step(12.5, level) * rim * 0.12;
	ALBEDO = mix(glint.rgb, vec3(1.0), 0.15 * wave);
	ALPHA = min(0.62, strength);
}
