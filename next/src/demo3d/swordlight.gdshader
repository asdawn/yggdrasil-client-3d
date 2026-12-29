shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float clock;
uniform float power;
uniform bool painted;
uniform bool prism;
uniform vec2 start;
uniform vec2 tip;
uniform vec2 eye_a;
uniform vec2 eye_b;

float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float glint(vec2 v, float width) {
	vec2 d=abs(v)/width;
	return exp(-length(d)*4.)+.85*exp(-d.x-38.*d.y)+.85*exp(-d.y*2.-42.*d.x);
}
vec3 gaze(vec2 d){
	float radius=length(d);
	float f=smoothstep(.45,.77,clock)*(.91+.09*sin(9.*clock));
	float ring = exp(-abs(radius-.0095)*485.)*.48;
	return vec3(1.,.215,.026)*f*(ring+.275*exp(-radius*75.)+.42*exp(-abs(d.y)*495.-abs(d.x)*35.));
}
void fragment(){
	vec2 ratio=vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	vec2 p=UV*ratio;
	vec2 a=start*ratio;
	vec2 b=tip*ratio;
	vec2 axis=normalize(b-a);
	vec2 norm=vec2(-axis.y,axis.x);
	float along=dot(axis,p-a)/length(b-a);
	float cross_d=dot(p-a,norm);
	float sweep = smoothstep(.71,1.29,clock);
	vec3 color=texture(screen,SCREEN_UV).rgb;
	if(prism) {
		// Fine inner contour on the dark side of a colour discontinuity.
		vec2 step_x = vec2(.0011*ratio.y/ratio.x,.0);
		vec2 step_y = vec2(0.,.0011);
		vec3 neighbours = max(max(texture(screen,UV-step_x).rgb,texture(screen,UV+step_x).rgb),
						  max(texture(screen,UV-step_y).rgb,texture(screen,UV+step_y).rgb));
		float contrast=dot(neighbours-color,vec3(.28,.6,.12));
		color=mix(color,vec3(.099,.05,.16),.62*smoothstep(.176,.51,contrast));
	}
	// Let the travelling star lead the glow on the steel.
	float width = abs(cross_d);
	float mask = smoothstep(-.019,.012,along)*(1.-smoothstep(sweep,sweep+.06,along));
	float run = .88+.12*cos(54.*along-clock*12.);
	vec3 glow = vec3(.125,.56,.99)*(.44*exp(-width*16.)+.73*exp(-width*88.));
	glow += vec3(.70,.98,1.)*.94*exp(-width*360.);
	glow += vec3(.25,.78,1.)*exp(-abs(width-.033+.009*along)*520.)*run;
	color += mask*glow*power*((painted||prism)?.73:1.);
	vec2 relative=p-mix(a,b,sweep);
	color+=vec3(.60,.93,1.)*power*(1.33*glint(relative,.128)+.69*exp(-length(relative)*17.));
	color+=vec3(1.,.78,.36)*glint(p-a+.065*axis,.061)*power;
	color+=gaze(p-eye_a*ratio)+gaze(p-eye_b*ratio);
	// Sparks move with the blade, then fan away from it.
	for(int i=0;i<24;i++){
		float k=float(i);
		float life=fract(k*.238+.89*clock);
		float loc=fract(k*.715);
		vec2 point=mix(a,b,loc)+norm*(life*life*.147+.035)*sign(sin(32.*k+.1));
		vec2 delta=p-point;
		color += vec3(.55,.86,1.)*power*glint(delta,.007+.014*life)*sin(3.14159*life)*step(loc,sweep);
	}
	// Wind-blown flecks, with broader defocused embers near the lens.
	for(int i=0;i<3;i++){
		float layer=float(i);
		float size=4.+layer*3.;
		vec2 v=p*size+vec2(-clock*(1.13+.27*layer),.66*clock)+13.74*layer;
		v.y+=.18*sin(v.x*1.63+clock*.9);
		vec2 id=floor(v);
		float h=hash(id);
		vec2 d=fract(v)-.27-.43*vec2(h,hash(id+8.4));
		float angle=clock*(h*4.+2.)+id.y*1.78;
		vec2 q=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*d;
		float scale=.011+.032*h;
		float ember=exp(-length(q*vec2(1.,1.94+1.12*sin(angle)))/scale);
		ember+=.65*(1.-smoothstep(.012,.021,abs(q.x)))*(1.-smoothstep(.003,.014,abs(q.y)));
		color+=vec3(1.,.615,.205)*ember*(1.-smoothstep(.17,.255,length(d)))*smoothstep(.27,.94,h)*smoothstep(.145,.41,abs(p.x-.894));
	}
	vec2 uv=(UV-.5)*vec2(1.16,.91);
	color*=1.-(painted?.28:.82)*dot(uv,uv);
	if(painted) {
		color+=.021*(hash(floor(FRAGCOORD.xy*.53))-.5);
		color+=vec3(.025,.024,.019);
	} else {
		color=(color-.22)*1.095+.22+vec3(.004,.003,.024);
	}
	color+=.014*(hash(floor(FRAGCOORD.xy))-.5);
	COLOR=vec4(color,1.);
}
