shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

uniform vec4 tint : source_color;
uniform bool streak;
varying vec3 shell;

void vertex() {
	shell = NORMAL;
	if (streak) {
		VERTEX.xy *= 0.79 - 0.58 * shell.z;
	}
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float edge = 1.0 - facing * facing;
	vec3 ember = tint.rgb * tint.rgb;
	if (streak) {
		float heat = clamp(0.5 - shell.z * 0.5, 0.0, 1.0);
		float thread = 0.5 + 0.5 * sin(8.0 * shell.z + shell.x * 4.0 + shell.y * 3.0);
		float spine = pow(facing, 14.0);
		ALBEDO = mix(ember, vec3(1.0), 0.59 * heat * spine);
		ALPHA = heat * facing * (0.23 + 0.39 * thread + 0.37 * spine);
	} else {
		float rib = sin(shell.x * 8.0 + shell.y * 6.0 + 3.0 * shell.z);
		float filament = sin(16.0 * shell.y - 4.0 * shell.x + 10.0 * shell.z + rib * 1.6);
		float corona = 1.0 - smoothstep(0.0, 0.1, abs(edge - 0.18 + rib * 0.06));
		float core = exp(-24.0 * edge);
		float spark = corona * (0.42 + 0.38 * filament);
		ALBEDO = mix(ember, vec3(1.0), clamp(core + spark * 0.6, 0.0, 1.0));
		ALPHA = min(1.0, core + 0.51 * spark + 0.99 * exp(-5.3 * edge)) * smoothstep(0.0, 0.46, facing);
	}
}
