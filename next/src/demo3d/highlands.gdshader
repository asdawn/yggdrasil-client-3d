shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float power;

float hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float wash(vec2 p) {
	vec2 id=floor(p);
	vec2 u=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(id),hash(id+vec2(1.,0.)),u.x),mix(hash(id+vec2(0.,1.)),hash(id+1.),u.x),u.y);
}
float ridge(vec2 p){
	float val=0.;
	float a=.52;
	for(int j=0;j<5;j++) {
		val+=wash(p)*a;
		p=mat2(vec2(1.8,.82),vec2(-.82,1.8))*p+19.;
		a*=.5;
	}
	return val;
}
float fir(vec2 p,float density,float y) {
	float id=floor(p.x*density);
	float width=abs(fract(p.x*density)-.5);
	float height=(.26+hash(vec2(id,2.)))*3.3/density;
	float h=(y-p.y)/height;
	float d=width-(1.-h)*(.52+.073*cos(31.*h));
	return (1.-smoothstep(-.04,.07,d))*smoothstep(-.04,.04,h);
}
void fragment(){
	vec2 p = UV*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float weave = wash(p*vec2(167.,376.));
	float mist = ridge(p*vec2(3.,6.)-vec2(.026*clock,.0));
	float dis=distance(p,vec2(1.41,.226));
	vec3 col=mix(vec3(.166,.536,.702),vec3(.957,.908,.735),smoothstep(-.15,.58,p.y));
	col+=vec3(.68,.414,.196)*exp(-5.*dis);
	col+=.4*(1.-smoothstep(.061,.065,dis));
	float cloud=smoothstep(.542,.607,mist)+.23*smoothstep(.39,.56,mist);
	col=mix(col,vec3(1.,.975,.849),cloud*.84*(.22+.78*smoothstep(.054,.157,dis)));
	vec3 fog=vec3(.84,.883,.779);
	for(int i=0;i<3;i++){
		float k=float(i);
		float x=p.x*(2.2-.48*k)+11.*k;
		float crag=ridge(vec2(x,4.13+k));
		float top=.22+.173*k+.33*crag+.036*ridge(vec2(x*12.,k));
		if(i==0)top-=.182*exp(-abs(p.x-.309)*6.8)+.12*exp(-abs(p.x-1.566)*8.);
		float h = p.y-top;
		float streak=ridge(p*vec2(12.,3.)+h*vec2(-3.,.02));
		vec3 slope=mix(vec3(.294,.516,.60),vec3(.10,.29,.27),k*.4);
		slope += (.105*step(.53,streak)+.07*streak)*vec3(.84,1.,.75);
		if(i==0) slope=mix(slope,vec3(.89,.938,.884),1.-smoothstep(.307,.321,p.y+.096*(.47-streak)));
		if(i==2) slope=mix(slope,vec3(.48,.637,.363),smoothstep(.43,.62,streak));
		slope=mix(slope,fog,.17+smoothstep(-.15,.23,h)*.39);
		float forest=i==0 ? 0.:fir(p,76.-k*12.,top+.009);
		col=mix(col,slope,max(forest,smoothstep(-.002,.002,h+.002*(weave-.5))));
	}
	float hill=.863-.22*pow(abs(p.x-.92),2.)+.13*ridge(vec2(p.x*1.73,4.));
	vec3 grass=mix(vec3(.25,.49,.314),vec3(.70,.786,.335),smoothstep(.33,.77,mist));
	col=mix(col,grass,smoothstep(-.005,.005,p.y-hill));
	col=mix(col,vec3(.066,.243,.218),fir(p,16.,hill)*smoothstep(.5,.84,abs(p.x-.9)));
	col+=vec3(.13,.19,.15)*power*exp(-length(p-vec2(.93,.64))*2.);
	col+=.032*(weave-.5);
	COLOR=vec4(col,1.);
}
