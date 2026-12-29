shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void vertex(){
	// The bowl stays in perspective. Only the translucent flame faces the eye.
	MODELVIEW_MATRIX=VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 pos = vec2(UV.x-.5,1.-UV.y);
	float tick = TIME + MODEL_MATRIX[3].x;
	vec2 uv = vec2(pos.x*.27,pos.y*.17-tick*.29);
	float n = texture(grain,uv).r;
	float wisps = texture(grain,uv*vec2(2.1,1.5)+vec2(.36,tick*.1)).r;
	float taper = abs(pos.x+(n-.5)*(.26+pos.y*.73)+.074*pos.y);
	float heat = .69 - taper*1.83 - pos.y*.83 + (n-.5)*.55 + (wisps-.5)*.61;
	vec3 c = mix(vec3(1.,.19,.026),vec3(1.,.69,.113),smoothstep(.04,.41,heat));
	c += vec3(.47,.42,.76)*smoothstep(.32,.67,heat);
	ALBEDO=c;
	ALPHA=smoothstep(.01,.23,heat)*smoothstep(.0,.231,pos.y)*(1.-smoothstep(.34,.498,taper));
}
