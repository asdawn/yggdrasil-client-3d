shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec2 aim;
uniform float progress;
uniform bool strong;
varying vec2 offset;

void vertex() {
	offset = VERTEX.xz;
}

void fragment() {
	// Chebyshev distance <= 2 from the caster breaks this thread. The
	// five-cell outline marks that distance, not a general safe zone.
	vec2 p = abs(offset);
	float edge = abs(max(p.x, p.y) - 2.47);
	float aa = clamp(fwidth(offset.x) + fwidth(offset.y), 0.018, 0.18) * 0.5;
	float corner = smoothstep(1.72, 2.08, min(p.x, p.y));
	float width = (strong ? 0.066 : 0.035) + 0.03 * corner;
	float rim = 1.0 - smoothstep(width - aa, width + aa, edge);
	float t = clamp(dot(offset, aim) / max(0.001, dot(aim, aim)), 0.0, 1.0);
	float distance_to_thread = length(offset - t * aim);
	float line = 1.0 - smoothstep(width - aa, width + aa, distance_to_thread);
	float lit = 1.0 - smoothstep(progress, progress + 0.04, t);
	vec3 border = strong ? vec3(1.0) : vec3(0.12, 1.0, 0.70);
	vec3 strand = mix(vec3(0.22, 0.64, 0.95), vec3(0.94, 1.0, 1.0), lit);
	ALBEDO = mix(border, strand, line);
	ALPHA = max(rim * (0.64 + 0.36 * corner), line * (0.55 + 0.45 * lit));
}
