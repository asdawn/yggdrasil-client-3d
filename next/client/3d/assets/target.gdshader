shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, depth_draw_never;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
	vec2 edge = (MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	clip.xy += edge / max(.2,length(edge)) * 4.2 * clip.w / VIEWPORT_SIZE;
	POSITION=clip;
}
void fragment() {
	ALBEDO=vec3(1.,.45,.09);
	EMISSION=vec3(.6,.22,.035);
}
