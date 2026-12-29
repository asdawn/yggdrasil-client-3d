shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
uniform int kind;
uniform vec4 tint : source_color;
uniform float strength=1.;
uniform vec3 center;
varying float weight;
varying float phase;
varying vec2 seed;
float rand(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float cloud(vec2 p){
	vec2 q=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rand(q),rand(q+vec2(1,0)),f.x),mix(rand(q+vec2(0,1)),rand(q+vec2(1,1)),f.x),f.y);
}
void vertex(){
	vec4 r=INSTANCE_CUSTOM;
	float t=TIME;
	seed=r.zy;
	vec2 pos=r.xy*32.;
	vec2 corner=VERTEX.xy;
	float speed=1.;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	float altitude=0.;
	float w=mix(.6,1.3,r.w);
	float a=0.;
	weight=.85;
	if(kind==0){
		speed=1.52+.26*r.w;
		pos+=vec2(3.63,1.1)*t;
		right*=.025*w;
		up=(vec3(0.,1.,0.)-vec3(.235,0.,.072))*.69*w;
		weight=.51;
	} else if(kind==6){
		right=vec3(1.,0.,0.);
		up=vec3(0.,0.,1.);
		speed=2.+r.w*.73;
	} else if(kind==5){
		pos+=vec2(.4,.12)*t;
		speed=.033;
		right*=13.*w;
		up*=2.15*w;
		weight=.24;
	} else {
		speed=(kind==1 ? .119 : .078)*w;
		pos+=vec2(.82,.23)*t*w+vec2(sin(t*.9+30.*r.y),cos(t*1.3+r.z*70.))*.56;
		a=6.28*r.z+t*w;
		float scale=(kind==2 ? .17 : .105)*w;
		right*=scale;
		up*=scale;
		if(kind==2)up*=.43+.28*cos(t*4.+r.x*36.);
	}
	phase=fract(t*speed+r.z);
	altitude=(1.-phase)*8.5;
	if(kind==3||kind==4){
		altitude=phase*(kind==3 ? 2.1 : 5.)+.28;
		weight*=.45+.55*pow(sin(t*2.+r.y*200.),2.);
	}
	if(kind==6){
		altitude=.025;
		right*=.38*phase;
		up*=.38*phase;
		weight=.61*(1.-phase);
	} else if(kind==5){
		altitude=.48+r.w+.19*sin(r.x*65.+t*.35);
		weight*=sin(phase*3.14159);
	} else {
		weight*=smoothstep(.0,.09,phase)*smoothstep(.0,.07,1.-phase);
	}
	// Wrap relative to the camera without dragging the weather along with it.
	pos=mod(pos-center.xz+16.,32.)-16.;
	weight*=1.-smoothstep(12.,16.,max(abs(pos.x),abs(pos.y)));
	vec3 p=vec3(center.x+pos.x,altitude,center.z+pos.y);
	corner=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*corner;
	VERTEX=p+right*corner.x+up*corner.y;
}
void fragment(){
	vec2 uv=UV*2.-1.;
	float d=dot(uv,uv);
	float opacity=1.-smoothstep(.05,.92,d);
	if(kind==0) opacity*=.42+.58*UV.y;
	if(kind==1) opacity*=.54+.46*cos(uv.x*5.)*cos(uv.y*5.);
	if(kind==2) opacity=1.-smoothstep(.7,1.,abs(uv.x)+uv.y*uv.y);
	if(kind==5){
		vec2 p=uv*vec2(2.5,1.5)+seed*22.+vec2(-TIME*.13,.0);
		opacity*=smoothstep(.15,.78,.6*cloud(p)+.28*cloud(p*2.43)+.12*cloud(p*6.9));
	}
	if(kind==6) opacity=1.-smoothstep(.005,.23,abs(d-.69));
	ALBEDO=tint.rgb*(kind==3||kind==4?2.:1.);
	ALPHA=clamp(strength*opacity*weight,0.,.94);
}
