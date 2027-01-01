shader_type spatial;
render_mode cull_disabled;
uniform vec3 gleam:source_color;
void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 base=pow(max(COLOR.rgb,vec3(.001)),vec3(.67));
	float rim=pow(1.-abs(dot(n,VIEW)),2.7);
	float glint=pow(abs(dot(n,normalize(vec3(-.35,.48,.81)))),12.);
	float caustic=pow(.5+.5*sin(VERTEX.x*19.+VERTEX.y*27.+TIME*1.32),13.);
	ALBEDO=base;
	METALLIC=.31;
	ROUGHNESS=.19;
	EMISSION=.27*base+(.12*rim+.09*caustic)*gleam+(.33*rim+.61*glint)*mix(gleam,vec3(1.),.55);
}
