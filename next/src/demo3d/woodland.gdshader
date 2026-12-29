shader_type canvas_item;
render_mode unshaded;

uniform int look;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	q += dot(q,q.yzx + 19.19);
	return fract((q.x+q.y)*q.z);
}
float wash(vec2 p) {
	vec2 id=floor(p);
	vec2 u=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(id),hash(id+vec2(1.,0.)),u.x),mix(hash(id+vec2(0.,1.)),hash(id+vec2(1.)),u.x),u.y);
}
float haze(vec2 p){
	float sum=0.;
	float w=.54;
	for(int j=0;j<4;j++){
		sum+=w*wash(p);
		w*=.5;
		p=mat2(vec2(1.71,1.08),vec2(-1.08,1.71))*p+16.4;
	}
	return sum;
}
void fragment(){
	vec2 p=UV*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	bool ash=look==2;
	bool cel=look==1;
	vec3 light=ash?vec3(.94,.349,.123):(cel?vec3(.98,.986,.83):vec3(.94,.84,.476));
	vec3 dark=ash?vec3(.064,.051,.078):(cel?vec3(.097,.336,.332):vec3(.028,.107,.109));
	vec3 fog=ash?vec3(.512,.26,.202):(cel?vec3(.34,.80,.91):vec3(.28,.505,.438));
	float cloud=haze(p*vec2(3.5,6.5));
	float leaf=haze(p*vec2(22.,31.));
	float rays=haze(vec2((p.x+p.y*.57)*9.,1.5));
	float sky=exp(-1.96*length((p-vec2(1.20,.3))*vec2(.66,1.)));
	vec3 col=mix(dark,fog,.26+sky*.54+cloud*.195);
	col=mix(col,light,sky*(cel?.43:.69));
	if(cel){
		col=mix(col,vec3(.985,.973,.843),.63*smoothstep(.55,.62,cloud)*(1.-smoothstep(.21,.64,p.y)));
	}
	for(int i=0;i<3;i++){
		float f=float(i);
		float edge=.405+f*.16+.22*haze(vec2(p.x*2.6,3.5*f+3.))+.06*leaf;
		float id=p.x*(29.-8.*f)+17.*f;
		float h=hash(vec2(floor(id),4.));
		float tip=edge-(.082+.128*h);
		float taper=.40*clamp((p.y-tip)/.14,0.,1.)*(.89+.11*cos(206.*p.y+h));
		float trees=(1.-smoothstep(taper,taper+.068,abs(fract(id)-.5)))*smoothstep(tip-.012,tip+.012,p.y);
		float mask=max(smoothstep(edge-.028,edge+.028,p.y),trees);
		col=mix(col,mix(fog,dark,.28+.32*f),mask*(.41+f*.175));
	}
	if(!cel){
		for(int i=0;i<3;i++){
			float f=float(i);
			float x=p.x*(5.-f*1.55)+.195+f*3.7;
			float jitter=hash(vec2(floor(x),f));
			float dx=fract(x)-.5+(jitter-.5)*.41;
			float width=.074+.03*f;
			if(ash){
				width+=.052*smoothstep(.65,.685,fract(p.y*6.2))+.087*smoothstep(.826,.87,p.y);
			} else {
				dx+=(jitter-.55)*.49*p.y+cloud*.12;
				width+=.18*max(0.,p.y-.71)+.028*leaf;
			}
			float tree=(1.-smoothstep(width-.036,width+.066,abs(dx)))*(1.-smoothstep(.783,.91,p.y));
			float branches=1.-smoothstep(.10,.14,p.y+.44*leaf+.10*cloud-.32);
			col=mix(col,dark,max(tree,branches)*(.35+.156*f));
		}
	}
	col+=light*((cel?.07:.17)*rays+.13*sky*cloud);
	float floor_y=.865+.06*haze(vec2(4.*p.x,12.));
	col=mix(col,mix(dark,fog,.105+.27*leaf),smoothstep(floor_y-.013,floor_y+.025,p.y));
	vec2 d=(p-vec2(1.36,.96))*vec2(5.6,47.);
	col*=1.-.68*exp(-dot(d,d));
	for(int i=0;i<3;i++){
		vec2 q=p*(12.+float(i)*8.);
		vec2 grid=floor(q);
		vec2 pt=fract(q)-.22-.56*vec2(hash(grid),hash(grid+47.));
		float r=length(pt*vec2(1.,ash?.56:1.));
		col+=light*(.66*exp(-r*37.)+.17*exp(-r*8.))*step(.925,hash(grid-30.));
	}
	col*=1.04-.46*dot(UV-.5,UV-.5);
	col+=.014*(hash(floor(FRAGCOORD.xy))-.5);
	COLOR=vec4(col,1.);
}
