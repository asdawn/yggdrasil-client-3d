shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D reflected_view : filter_linear, repeat_disable;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float seconds;
uniform vec4 impacts[3];
varying vec2 pos;

// Directional swells and their derivatives share one phase.
vec3 swell(vec2 p,vec2 k,float speed,float amplitude){
	float a=dot(p,k)-seconds*speed;
	return vec3(sin(a),cos(a)*k)*amplitude;
}
vec3 waves(vec2 p){
	return swell(p,vec2(2.26,-4.34),2.48,.013)
		+swell(p,vec2(-2.1,-7.8),3.32,.006)
		+swell(p,vec2(3.76,3.13),1.76,.009);
}
void vertex(){
	pos=VERTEX.xz;
	VERTEX.y+=waves(pos).x;
}
void fragment(){
	float t=seconds;
	vec2 p=pos;
	vec2 slope=waves(pos).yz;
	float rings=0.;
	for(int i=0;i<3;i++){
		vec2 delta=p-impacts[i].xy;
		float r=length(delta);
		float age=impacts[i].z;
		float front=r-age*.65;
		float falloff=step(.0,age)*(1.-smoothstep(.25,1.75,age))*exp(-39.*front*front);
		rings+=falloff*max(0.,cos(42.*front));
		slope+=delta/max(r,.001)*sin(42.*front)*.19*falloff;
	}
	vec2 noise=vec2(texture(grain,p*vec2(.11,.284)-vec2(.017,.039)*t).r,
		texture(grain,p*vec2(.19,.52)+vec2(.02,.041)*t).r)-.5;
	slope+=noise*.283;
	float shore=UV.y+.071*sin(p.x*15.+t*2.8)+noise.x*.19;
	float depth=smoothstep(.0,1.79,shore);
	// The physical mirror camera reverses vertical orientation.
	vec2 reflected_uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
	vec2 offset=vec2(slope.x*.041,slope.y*.091)*(.52+depth*.83);
	offset.y+=.009*noise.x+.005*sin(p.y*24.+p.x*2.+noise.y*4.-t*2.);
	vec3 reflected=texture(reflected_view,reflected_uv+offset).rgb;
	vec3 bottom=mix(vec3(.128,.217,.196),vec3(.028,.114,.142),depth);
	float reflectance=clamp(.61+.092*depth+.51*slope.y,.31,.875);
	vec3 color=mix(bottom,reflected*vec3(.756,.865,.926),reflectance);
	// Let bright lantern and moon glints travel across the small ripples.
	color+=max(reflected-.68,vec3(0.))*(.72+.38*noise.y);
	float foam=(1.-smoothstep(.02,.069,abs(shore-.127)))*smoothstep(-.12,.15,noise.y);
	float glint=smoothstep(.124,.211,slope.y+noise.x*.22);
	color+=vec3(.43,.531,.568)*(.36*foam+.31*rings+.278*glint);
	color*=.713+.287*smoothstep(.0,.39,shore);
	ALBEDO=color;
}
