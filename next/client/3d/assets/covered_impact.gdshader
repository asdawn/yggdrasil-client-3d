shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Continue only the rim hidden by low cover or a large nearby attacker.
// The main pass owns the grid, strands, high-contrast hatch and fill.
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool strong = false;
uniform bool through_body = false;
uniform vec2 foot = vec2(-4096.);
uniform float span = 1.;
uniform int stage = 0;

void fragment() {
	vec2 p = abs(UV - 0.5) * span;
	float far_axis = max(p.x, p.y);
	float edge = 0.5 * span - far_axis;
	if (stage == 3) {
		edge = min(edge, far_axis - 1.5);
	}
	float aa = clamp(fwidth(p.x) + fwidth(p.y), 0.01, 0.08) * 0.6;
	// Leave the hollow pillar core empty, even at the feathered inner edge.
	if (edge < 0. || edge > .22) {
		discard;
	}
	float depth = textureLod(depth_map, SCREEN_UV, 0.).x;
	// The PC project uses OpenGL compatibility clip coordinates.
	vec4 eye = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.-1., depth*2.-1., 1.);
	float gap = eye.z / eye.w - VERTEX.z;
	float cover = smoothstep(0.035, 0.16, gap);
	if (!through_body) {
		cover *= 1. - smoothstep(1.05, 1.8, gap);
	}
	// Even at full depth the local player's legs must stay in front.
	vec3 surface = (INV_VIEW_MATRIX * vec4(eye.xyz / eye.w, 1.)).xyz;
	cover *= smoothstep(.36, .58, distance(surface.xz, foot));
	float radius = strong ? .052 : .029;
	float rim = 1. - smoothstep(radius-aa, radius+aa, abs(edge-.065));
	float corners = 1. - smoothstep(.19, .30, abs(p.x-p.y));
	float ink = max(rim, corners * (1. - smoothstep(.025-aa, .025+aa, abs(edge-.13))));
	vec3 line = vec3(1.,.29,.052);
	if (stage == 2) {
		line = vec3(.55,.87,1.);
	} else if (stage == 4) {
		line = vec3(1.,.87,.32);
	}
	ALBEDO = strong ? vec3(1.) : line;
	ALPHA = ink * cover * (strong ? .94 : .79);
}
