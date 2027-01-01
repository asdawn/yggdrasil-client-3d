shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
uniform int kind;
uniform vec4 tint : source_color;
uniform float strength=1.;
uniform vec3 center;
uniform vec3 sun=vec3(0.,1.,0.);
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec2 focus;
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
	focus=(VIEW_MATRIX*vec4(center+vec3(0.,.92,0.),1.)).xy;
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
		// Low ribbons travel more slowly than the taller banks.
		float high=step(.64,r.w);
		pos+=vec2(.29,.10)*t*(.68+high*.67)+vec2(0.,sin(t*.24+r.z*34.)*.47);
		speed=.024+.018*r.x;
		right*=mix(10.,15.,r.z);
		up*=mix(1.6,3.45,high)*(.86+.31*r.y);
		weight=mix(.38,.25,high);
	} else if(kind==7){
		// Each opening in the canopy stays fixed in world space. Stretch
		// the light along the actual sun direction, with a wider foot.
		float h=4.2+3.1*r.w;
		up=sun*h/max(sun.y,.46);
		vec3 across=cross(sun,INV_VIEW_MATRIX[2].xyz);
		float alignment=length(across);
		right=across/max(.12,alignment)*mix(1.65,4.5,r.x)*(1.-.45*corner.y);
		weight=(.31+.09*sin(t*.44+r.z*28.))*smoothstep(.14,.43,alignment);
		speed=.01;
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
	if(kind==7){
		pos+=up.xz*.5;
		altitude=up.y*.5;
	} else if(kind==6){
		altitude=.025;
		right*=.38*phase;
		up*=.38*phase;
		weight=.61*(1.-phase);
	} else if(kind==5){
		altitude=.26+.43*r.y+1.14*step(.64,r.w)+.14*sin(r.x*65.+t*.35);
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
	vec3 hue=tint.rgb;
	if(kind==2){
		float ridge=uv.y-.22*(1.-uv.x*uv.x);
		float edge=abs(ridge)+uv.x*uv.x;
		opacity=1.-smoothstep(.73,1.,edge);
		hue*=mix(vec3(.71,.60,.42),vec3(1.13,1.18,.83),seed.x);
		hue*=.74+.21*step(0.,ridge)+.19*(1.-smoothstep(.0,.22,abs(ridge)));
	}
	if(kind==5||kind==7){
		// Soften intersections with the terrain, trees and actors in
		// Compatibility's OpenGL clip space. Keep the combat focus clear.
		float raw=textureLod(scene_depth,SCREEN_UV,0.).r;
		vec4 surface=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw*2.-1.,1.);
		float gap=VERTEX.z-surface.z/surface.w;
		opacity*=smoothstep(.0,.93,gap);
		vec2 offset=VERTEX.xy-focus;
		opacity*=.16+.84*smoothstep(.66,2.51,length(offset));
	}
	if(kind==7){
		float u=uv.x+seed.x*30.+.027*sin(TIME*.71+seed.y*82.);
		float streak=.51*cloud(vec2(u*4.,seed.y*20.))+.34*cloud(vec2(u*12.,seed.x*29.))+.15*cloud(vec2(u*32.,TIME*.13));
		opacity*=smoothstep(.18,.81,streak)*(.73+.27*cloud(uv*3.+TIME*.12));
	}
	if(kind==5){
		vec2 p=uv*vec2(2.5,1.5)+seed*22.+vec2(-TIME*.13,.0);
		p.y+=.45*cloud(p*1.5+TIME*.13);
		float fold=.57*cloud(p)+.30*cloud(p*2.43)+.13*cloud(p*6.9);
		opacity*=smoothstep(.19,.77,fold);
		hue*=mix(vec3(.76,.85,1.),vec3(1.11,1.04,.96),fold);
	}
	if(kind==6) opacity=1.-smoothstep(.005,.23,abs(d-.69));
	ALBEDO=hue*(kind==3||kind==4?2.:1.);
	ALPHA=clamp(strength*opacity*weight,0.,.94);
}
