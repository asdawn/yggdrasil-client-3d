shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Distances in world tiles. The inner three tiles of a pillar wave are safe.
uniform float span = 1.0;
uniform int stage = 0;
uniform bool strong = false;

float ink(float distance_to_line, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(distance_to_line));
}

void fragment() {
	vec2 p = (UV - 0.5) * span;
	vec2 a = abs(p);
	float far_axis = max(a.x, a.y);
	float near_axis = min(a.x, a.y);
	float edge = span * 0.5 - far_axis;
	float aa = clamp(fwidth(p.x) + fwidth(p.y), 0.01, 0.08) * 0.6;
	if (stage == 3) {
		edge = min(edge, far_axis - 1.5);
	}
	vec2 g = abs(fract(p + 0.5) - 0.5);
	float seam = 0.5 - max(g.x, g.y);
	float trace = ink(edge - 0.065, strong ? 0.052 : 0.029, aa);
	float corner = (1.0 - smoothstep(0.20, 0.32, far_axis - near_axis)) * ink(edge - 0.13, 0.032, aa);
	float detail = max(trace, corner);
	float grid = ink(seam, 0.015, aa);
	if (stage == 1 || stage == 2) {
		// Strands stay on the ground throughout the slow, even after the spider moves.
		float rib = min(near_axis, (far_axis - near_axis) * 0.707);
		float thread = far_axis + 0.27 * near_axis;
		float loops = abs(fract(thread * 2.5 + 0.5) - 0.5) * 0.4;
		detail = max(detail, max(ink(rib, 0.026, aa), ink(loops, 0.018, aa) * 0.85));
	}
	if (strong) {
		detail = max(detail, 0.88 * ink(g.x - g.y, 0.042, aa));
	}
	vec3 base = vec3(0.90, 0.049, 0.012);
	vec3 line = vec3(1.0, 0.42, 0.085);
	if (stage == 2) {
		base = vec3(0.023, 0.19, 0.46);
		line = vec3(0.55, 0.87, 1.0);
	} else if (stage == 4) {
		base = vec3(0.91, 0.26, 0.02);
		line = vec3(1.0, 0.87, 0.32);
	}
	float rim = 1.0 - smoothstep(0.0, 0.30, edge);
	if (strong) {
		base = mix(base, vec3(0.0), 0.58);
		line = vec3(1.0);
	}
	ALBEDO = mix(base, line, detail);
	ALPHA = step(0.0, edge) * clamp((strong ? 0.51 : 0.23) + 0.15 * grid + 0.27 * rim + 0.62 * detail, 0.0, 1.0);
}
