shader_type canvas_item;
render_mode unshaded;

uniform float clock;
uniform float power;
uniform bool prism;

float hash(vec2 p){
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
	vec2 c=floor(p);
	vec2 u=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(c),hash(c+vec2(1,0)),u.x),mix(hash(c+vec2(0,1)),hash(c+vec2(1)),u.x),u.y);
}
float cloud(vec2 p) {
	float f = 0.;
	float a = .5;
	for(int i=0;i<5;i++){
		f += noise(p)*a;
		p = mat2(vec2(1.79,1.01),vec2(-1.01,1.79))*p+31.2;
		a *= .5;
	}
	return f;
}
float edge(float r,float x){
	return 1.-smoothstep(r-.0045,r+.0045,x);
}
vec3 towers(vec3 bg, vec2 uv, float layer) {
	float count = 14. - layer*3.85;
	vec2 p=vec2(uv.x*count+42.7*layer,uv.y);
	float id=floor(p.x);
	float n=hash(vec2(id,layer));
	float peak = .52 + .092*layer + .17*n;
	float steeple = step(.82, hash(vec2(id+1.,layer+5.)));
	float x = (fract(p.x)-.5)/count;
	float h=peak-p.y;
	float w=(.486-.286*steeple)/count;
	float roof = mix(.018+.076*n,.110+.084*n,steeple);
	float taper = 1.-clamp(h/roof,0.,1.)*mix(.68+.32*step(.4,n),1.,steeple);
	float mask = edge(w*taper,abs(x))*edge(roof,h);
	mask = max(mask, edge(.0005,abs(x))*edge(roof+.019,h)*steeple);
	vec3 shade = mix(vec3(.18,.174,.284),vec3(.033,.039,.092),layer*.45);
	shade += vec3(.056,.028,.014)*(0.5+0.5*sin(id*541.))*smoothstep(-.005,.005,x);
	vec3 col=mix(bg,shade,mask);
	vec2 grid = vec2(p.x*(4.-2.*steeple),(h-.003)/(.038+layer*.018));
	vec2 d=fract(grid)-.5;
	float lit = smoothstep(.52,.78,hash(floor(grid)));
	float light = (1.-smoothstep(.03,.28,abs(d.x)))*(1.-smoothstep(.04,.42,abs(d.y)));
	light += .39*exp(-7.*dot(d,d));
	vec3 lamp=mix(vec3(.53,.68,.94),vec3(1.14,.63,.22),step(.27,hash(floor(grid)+7.)));
	return col+lamp*mask*edge(.002,h)*lit*light*.72;
}

void fragment(){
	vec2 p = UV*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float haze = cloud(p*vec2(3.25,8.)+vec2(clock*.024,3.3));
	vec3 dusk=mix(vec3(.029,.047,.134),vec3(.19,.319,.49),smoothstep(-.08,.5,p.y));
	dusk += vec3(.23,.126,.17)*smoothstep(.20,.78,p.y);
	dusk += vec3(.25,.23,.23)*(haze-.6);
	dusk += vec3(.55,.235,.09)*exp(-abs(p.y-.593)*10.)*(.26+haze);
	float r=length(p-vec2(1.363,.201));
	dusk += vec3(.26,.405,.49)*exp(-r*6.);
	dusk += vec3(.56,.64,.65)*edge(.099,r)*smoothstep(.18,.66,haze);
	dusk += vec3(.06,.092,.14)*exp(-abs(r-.099)*50.);
	vec3 col=dusk;
	for(int i=0;i<3;i++){
		col = towers(col,p,float(i));
		col += vec3(.20,.137,.143)*exp(-abs(p.y-.655-.078*float(i))*16.);
	}
	// Three strings of lights curving over the plaza, behind the focal plane.
	for(int j=0;j<3;j++){
		float k=float(j);
		float x=p.x-.8+.11*k;
		float y=.874-.78*x*x-1.175*x*k*.19-.253*k;
		if(j==2) y=.518+.51*x-.43*x*x;
		vec2 v=vec2(x*(10.+k*2.),p.y-y);
		float radius=length(vec2((fract(v.x)-.5)*.086,v.y));
		vec3 tint=mix(vec3(1.,.36,.115),vec3(.99,.88,.61),hash(vec2(floor(v.x),k)));
		col*=1.-.46*edge(.0015,abs(v.y+.006));
		col+=tint*(.75*edge(.007,radius)+.45*exp(-radius*68.))*(.92+.08*sin(3.*clock+v.x*23.));
	}
	for (int i=0;i<3;i++){
		vec2 v=p*(6.+float(i)*3.)+float(i)*11.4;
		vec2 id=floor(v);
		float n=hash(id);
		vec2 d=fract(v)-.3-vec2(.38*n,.39*hash(id+3.));
		float w = length(d);
		float t = .054+n*.114;
		float glow = (.53*(1.-smoothstep(t-.04,t+.04,w))+.41*exp(-w*6.))*smoothstep(.5,.96,n)*smoothstep(.20,.79,p.y);
		col+=mix(vec3(.44,.68,1.),vec3(1.,.53,.175),step(.27,hash(id+7.)))*glow;
	}
	col=mix(col,dusk,.155);
	if(prism) {
		// A slowly turning astronomical dial against the deeper blue night.
		col=mix(col*vec3(.73,.66,1.11),vec3(.119,.087,.276),.21);
		vec2 q=p-vec2(.892,.477);
		float radial=length(q);
		float phi=atan(q.y,q.x)+.164*clock;
		float dial=edge(.0013,abs(radial-.414))+edge(.001,abs(radial-.426));
		dial+=edge(.011,abs(radial-.40))*smoothstep(.94,1.,cos(phi*100.));
		float sector=mod(phi+.3927,.785398)-.3927;
		float star=edge(.0016,abs(cos(abs(sector)-.95)*radial-.285));
		float spark=pow(max(0.,cos(phi*8.)),64.)*exp(-abs(radial-.415)*93.);
		col+=vec3(1.,.73,.36)*((dial+.48*star)*(.36+power*.46)+spark);
	}
	col+=vec3(.05,.20,.29)*power*exp(-length(p-vec2(.88,.65))*2.1);
	COLOR = vec4(col,1.);
}
