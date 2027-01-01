shader_type spatial;
render_mode cull_disabled;
uniform vec4 shade : source_color;
uniform vec4 silk : source_color;
uniform vec4 gilt : source_color;
uniform float pattern = 0.;
uniform int layer = 0;
float line_at(float distance_to_edge, float width) {
	float aa = max(.00045, fwidth(distance_to_edge)*.68);
	return 1.-smoothstep(width-aa,width+aa,abs(distance_to_edge));
}
void fragment(){
	vec2 p = vec2(abs(UV2.x-.5),UV2.y*2.);
	float x=p.x;
	float y=p.y;
	float wave=sin(y*21.+pattern)*.006;
	float border=.069+.2*max(0.,1.05-y)+.19*max(0.,y-1.22)+wave;
	float bodice = x-.046-.49*max(0.,y-1.266)-.05*max(0.,1.26-y);
	float band=mix(x-border,bodice,smoothstep(1.10,1.25,y));
	float light_panel=1.-smoothstep(-.003,.003,band);
	float axial=1.-smoothstep(.15,.25,x);
	vec3 fabric=mix(shade.rgb,silk.rgb,light_panel*(.52+.48*axial));
	if(layer==2){fabric=shade.rgb*.38;}
	if(layer==3){fabric=mix(shade.rgb,silk.rgb,.35);}
	float thread=line_at(band,.004)+.72*line_at(band-.013,.0018);
	float scrolled=sin(y*56.+pattern*1.8);
	float vine=line_at(band-.029-.01*scrolled,.0016);
	float chain=line_at(abs(band-.03)+abs(fract(y*9.+pattern*.12)-.5)*.05-.017,.002);
	thread=max(thread,mix(vine,chain,.72));
	float weave=sin(365.*x+167.*y)*cos(375.*x-167.*y);
	if(layer==0 || layer==1){
		float stripe=fract(y*5.8+x*.68)-.5;
		float flake=line_at(min(abs(stripe)*.1,abs(abs(stripe)*.075-abs(x-.033)))-.001,.0007);
		float tide=line_at(abs(band+.031)-.018*(.5+.5*sin(y*67.))-.003,.0016);
		float crest=line_at(length(vec2(x-.032,stripe*.14))-.013,.0017);
		float motif=pattern<36.?flake:(pattern<39.?tide:crest);
		thread=max(thread,motif*.7*light_panel*(1.-smoothstep(.043,.063,x)));
	}
	float hem=line_at(y-.249-.026*sin(x*28.+pattern),.004);
	float star=line_at(abs(x-.028)+.64*abs(fract(y*7.)-.5)*.1-.022,.0018);
	thread=max(thread,max(hem,star*.7));
	if(layer==2){thread=line_at(y-.47+.11*x,.005);}
	float fold=cos(78.*x+.88*sin(y*12.));
	fabric*=.79+.12*fold+.025*weave+.015*sin(230.*y);
	ALBEDO=mix(fabric,gilt.rgb,clamp(thread*.93,0.,1.));
	METALLIC=.08+.61*min(thread,1.);
	ROUGHNESS=.65-.32*min(thread,1.);
	RIM=.26;
	RIM_TINT=.62;
}
