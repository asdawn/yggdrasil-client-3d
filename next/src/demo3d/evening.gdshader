shader_type sky;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void sky() {
	vec3 dir=normalize(EYEDIR);
	vec2 uv=dir.xz/max(.12,dir.y);
	vec2 air=vec2(.0024,.0011)*TIME;
	float layer=texture(grain,uv*.118-air).r;
	float fine=texture(grain,uv*.23-air*1.4).r;
	float cloud=smoothstep(.435,.652,layer*.73+fine*.27);
	vec3 blue=mix(vec3(.58,.682,.72),vec3(.087,.22,.362),smoothstep(.32,1.,dir.y));
	vec3 cloud_tint=mix(vec3(.405,.52,.584),vec3(.798,.675,.564),smoothstep(.38,.88,fine));
	vec3 moon=normalize(vec3(.055,.679,-.733));
	float gap=length(dir-moon);
	COLOR=mix(blue,cloud_tint,cloud*.85)+vec3(.44,.472,.493)*exp(-gap*23.)+
		vec3(.89,.96,1.)*(1.-smoothstep(.011,.015,gap));
}
