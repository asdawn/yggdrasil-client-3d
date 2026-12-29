shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float pulse=.91;
	float ring=1.-smoothstep(.012,.04,abs(r-.73));
	float ticks=step(.6,cos(24.*a))*smoothstep(.77,.81,r)*(1.-smoothstep(.84,.88,r));
	float star=1.-smoothstep(.0,.046,abs(r-.31-.22*cos(4.*a)));
	float halo=exp(-abs(.68-r)*8.)*.42+max(.0,.72-r)*.39;
	ALBEDO=mix(vec3(.10,.84,.82),vec3(1.,.85,.48),ticks);
	ALPHA=clamp((ring+ticks+star+halo)*pulse,0.,1.);
}
