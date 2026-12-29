shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform bool actor = false;
uniform int wind_kind = 0;
varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	if (wind_kind!=0) {
		// A travelling gust reaches the tree line and the reeds in succession.
		float phase = dot(VERTEX.xz,vec2(1.16,.54))-TIME*2.15;
		float gust = .44+.29*sin(phase)+.24*sin(phase*.57+1.6)+.13*cos(phase*2.4);
		float flutter = sin(TIME*5.62 + dot(VERTEX,vec3(3.21,2.57,1.75)));
		vec2 dir = normalize(vec2(1.,.31+.33*cos(phase*.43)));
		if (wind_kind==1) {
			// Zero displacement at the soil, increasing toward the blade tips.
			float bend = VERTEX.y*smoothstep(.0,.53,VERTEX.y);
			float amount = bend*(.51*gust+.087*flutter);
			VERTEX.xz += dir*amount;
			VERTEX.y -= abs(amount)*.16;
			NORMAL.xz -= dir*amount*.85;
		} else {
			float weight = COLOR.a;
			VERTEX.xz += dir*weight*(.263*gust+.046*flutter);
			VERTEX.y += weight*(.069*sin(phase)+.041*flutter);
			NORMAL.xz += weight*.18*flutter;
		}
		NORMAL=normalize(NORMAL);
	}
}

void fragment() {
	// Keep the patina attached to the mesh as a joint moves.
	vec3 w = abs(normalize(cross(dFdx(local), dFdy(local))));
	vec2 uv = w.y>.65 ? local.xz : vec2((w.x>w.z ? local.z : local.x),local.y);
	vec3 base = COLOR.rgb;
	if (actor) {
		// Blend three projections using interpolated directions. A single
		// projection per triangle would etch the mesh into moving highlights.
		vec3 axis=pow(abs(normalize(local_normal)),vec3(3.));
		axis/=max(.0001,axis.x+axis.y+axis.z);
		vec3 p=local*.51;
		vec3 grain=texture(detail,p.yz).rgb*axis.x+texture(detail,p.xz).rgb*axis.y+texture(detail,p.xy).rgb*axis.z;
		float metal=1.-smoothstep(.03,.078,abs(.502-COLOR.a));
		float edge=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.5);
		vec3 reflection=reflect(-VIEW,NORMAL);
		float glint=exp(-pow(abs(reflection.y-.42)*3.6,2.));
		float scratch=smoothstep(.72,.91,grain.g)*.076*metal;
		float skin=1.-smoothstep(.012,.04,abs(.25-COLOR.a));
		vec3 patina=mix(vec3(.86,.835,.81),vec3(1.095,1.08,1.07),smoothstep(.13,.87,grain.r));
		patina=mix(patina,vec3(1.),skin);
		// Soft reflected light from the open side of the yard, in view space.
		float fill=clamp(dot(NORMAL,normalize(vec3(-.75,.51,.64))),0.,1.);
		float bounce=clamp(dot(NORMAL,normalize(vec3(.54,-.24,.63))),0.,1.);
		ALBEDO=base*patina*(.916+.164*grain.b-scratch);
		ROUGHNESS=mix(.92,.38+scratch+.16*grain.r,metal);
		SPECULAR=mix(.17,.42,metal);
		EMISSION=base*(.069+.121*edge+.01*skin)+vec3(.44,.53,.62)*edge*(.124+.24*metal);
		EMISSION+=base*vec3(1.,.869,.75)*(.278+.257*skin)*fill;
		EMISSION+=base*vec3(.68,.77,1.)*.131*bounce;
		EMISSION+=metal*(vec3(.21,.22,.24)*glint+base*.085)
			+vec3(.98,.72,.46)*metal*.25*pow(max(dot(reflection,normalize(vec3(.7,.32,.64))),0.),10.);
	} else {
		vec3 a = texture(detail, uv*.14).rgb;
		vec3 b = texture(detail, uv*.54 + a.r*.046).rgb;
		vec3 c = texture(detail, uv*.019).rgb;
		float pores = smoothstep(.18,.72,b.r);
		float cracks = smoothstep(.82,.96,a.g+b.r*.21);
		float tone = .43 + a.r*.41 + pores*.24 + a.b*.25 + c.r*.18;
		tone *= 1. - .29*cracks - .14*smoothstep(.79,.96,b.g);
		float damp = smoothstep(.54,.78,c.r*.67 + a.r*.33);
		vec3 stain = mix(vec3(1.),vec3(.48,.58,.43), damp);
		ALBEDO = base * tone * stain;
		ROUGHNESS = .92 - .37*damp - .15*pores;
		SPECULAR = .18;
		// Shallow chipped relief. Limit the grain on distant surfaces via mipmaps.
		vec2 d = vec2(1./512.,0.);
		vec2 slope = vec2(texture(detail,uv*.14+d.xy).r,texture(detail,uv*.14+d.yx).r)-a.rr;
		vec3 axis = normalize(cross(NORMAL,abs(NORMAL.y)<.96 ? vec3(0.,1.,0.) : vec3(0.,0.,1.)));
		NORMAL = normalize(NORMAL + (axis*slope.x+cross(NORMAL,axis)*slope.y)*1.19);
	}
}
