shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// UV encodes response to wind and material family: stone, leaf, bark, metal, lamp.
uniform float daylight=1.;
uniform bool woodland;
uniform bool glade;
uniform float wind = 1.;
uniform float wet = 0.;
uniform vec3 focus;
#include "res://assets/strata.gdshaderinc"
uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D timber_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D canopy : source_color, filter_linear_mipmap, repeat_disable;
uniform bool ice;
uniform bool inferno;
varying vec3 axis;
varying vec3 loc;
varying vec3 world;
varying vec3 origin;
varying vec3 foot;
void vertex(){
	foot=(VIEW_MATRIX*vec4(focus,1.)).xyz;
	loc=VERTEX;
	axis=NORMAL;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	origin=MODEL_MATRIX[3].xyz;
	float gust=dot(world.xz,vec2(.69,.31))-TIME*2.25;
	float sway=sin(gust)+.4*sin(gust*1.87+world.y)+.18*sin(gust*3.+world.z);
	vec3 move=vec3(1.,-.11,.36)*wind*UV.x*(.55+sway*.56);
	if(UV.y>12.5 && UV.y<13.5){
		float t=TIME*7.4+origin.x+loc.y*3.;
		move+=vec3(.105*sin(t),.14*cos(t*1.48),.081*cos(t))*smoothstep(.83,1.48,loc.y)*min(wind,1.);
	}
	VERTEX += transpose(mat3(MODEL_MATRIX))*move / max(.01,dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz));
}
void fragment(){
	// Wind changes the foreground position. Project that displaced point onto the
	// plane through the feet and clear the whole silhouette up to the head.
	// Orthographic shadow passes keep casting the silhouette of the full tree.
	// Keep the water reflection and the jumpable rail (0.49 m) intact.
	if(PROJECTION_MATRIX[3][3]<.5 && INV_VIEW_MATRIX[3].y>focus.y &&
			VERTEX.z>foot.z && world.y>focus.y+.50){
		vec2 shift=VERTEX.xy*(foot.z/min(-.01,VERTEX.z))-foot.xy;
		vec3 head=foot+VIEW_MATRIX[1].xyz*1.83;
		vec2 spine=head.xy*(foot.z/min(-.01,head.z))-foot.xy;
		float t=clamp(dot(shift,spine)/max(.001,dot(spine,spine)),0.,1.);
		float cover=length(shift-spine*t);
		float inner=.35+.32*smoothstep(.02,.63,t);
		float outer=inner+.67;
		if(cover<outer){
			float noise=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
			if(noise>=smoothstep(inner,outer,cover))discard;
		}
	}
	vec3 surface = COLOR.rgb;
	vec3 local_n=normalize(axis);
	vec3 delta=vec3(0.);
	vec2 finish=vec2(1.);
	float kind=UV.y;
	ROUGHNESS=.84-.21*wet;
	float glimmer=.92+.081*sin(TIME*3.48+origin.x);
	float canopy_light=.5+.5*sin(world.x*2.21+cos(world.z*1.2)+sin(world.z*4.34)+wind*.36*sin(TIME*.91+world.x));
	if(kind>14.5){
		// Fine foliage and petals share the wind field but transmit light
		// differently. Keep the shadows cool and pick out sunlit tips.
		float bed=.5+.5*sin(origin.x*.89+sin(origin.z*.53)*1.8+origin.z*.35);
		float height=smoothstep(.01,.38,loc.y);
		float light=mix(.68,1.08,canopy_light)*daylight;
		if(!FRONT_FACING)NORMAL=-NORMAL;
		NORMAL=normalize(NORMAL*.58+mat3(VIEW_MATRIX)*vec3(0.,.86,0.));
		if(kind<15.5){
			vec3 stem=mix(vec3(.52,.79,.81),vec3(1.08,.97,.71),bed);
			surface*=mix(vec3(.27,.41,.32),stem*(.87+.36*light),height);
			BACKLIGHT=surface*.39;
			EMISSION=surface*(.034+.101*light)*height;
		}else{
			surface*=mix(vec3(.90,.94,1.04),vec3(1.06,.93,.8),bed);
			BACKLIGHT=surface*.48;
			EMISSION=surface*(.12+.09*light);
		}
		ROUGHNESS=.74-.29*wet;
	}else if(kind>13.5){
		// Split light along the growth planes. The inclusion and bevel taper
		// away under minification so distant crystals do not flicker.
		float rim=1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
		float growth=smoothstep(.03,.71,UV2.y);
		float detail=1.-smoothstep(.025,.35,fwidth(UV2.x));
		float lip=(1.-smoothstep(.0,.081,min(UV2.x,1.-UV2.x)))*detail;
		float vein=UV2.y+.078*UV2.x+.06*sin(loc.x*19.+loc.z*16.);
		float depth=sin(vein*26.+sin(vein*11.)*3.);
		float band=pow(.5+.5*depth,7.)*detail;
		float cap=smoothstep(.75,.80,UV2.y);
		vec3 tint=mix(surface,sqrt(surface),.24+.37*cap);
		surface=tint*(.12+.52*growth+.19*band);
		EMISSION=tint*(.13+.48*growth+.35*rim*rim+.69*lip+.29*band+.36*cap)*(.47+.53*growth);
		ROUGHNESS=.25-.15*lip;
		METALLIC=.16;
	}else if(kind>12.5){
		float height=smoothstep(.85,1.53,loc.y);
		EMISSION=mix(vec3(1.54,.85,.19),vec3(1.11,.129,.013),height)*glimmer;
		surface=vec3(.16,.029,.002);
	}else if(kind>10.5 || kind<.5){
		bool crag=kind>10.5;
		vec3 chip=strata(loc*(crag?.73:.91)+origin*.33,local_n,stone_color,stone_n,stone_arm,delta,finish);
		vec3 stone=surface*(crag?.88:.73);
		surface=(stone+.024)*(.32+1.52*chip)*(.68+.32*finish.r);
		if(woodland && crag){
			float moss=smoothstep(.36,.94,local_n.y*.64+chip.g*.93+canopy_light*.41+delta.y*.35);
			surface=mix(surface,vec3(.072,.142,.023)*(.38+chip.g*2.),moss*.81);
		}
		if(ice && crag){
			float grain=chip.r-.32;
			// World-space lee and windward slopes differ even on repeated rocks.
			vec3 slope=normalize(mat3(MODEL_MATRIX)*local_n);
			float drift=.114*sin(dot(world,vec3(2.23,1.75,1.19)))+.14*slope.x-.14*slope.z;
			float snow=smoothstep(.61,.93,local_n.y+grain*.69+delta.y*.62+drift);
			float exposed=smoothstep(-.04,.51,loc.y);
			vec3 cap=vec3(.333,.391,.431)*(.88+.61*grain);
			surface=mix(surface*vec3(.76,.70,.61),cap,snow)*(.62+.38*exposed);
			delta*=1.-snow*.53;
		}
		if(inferno && crag){
			float glow=1.-smoothstep(-.09,.48,world.y+.13*chip.r);
			EMISSION=vec3(.58,.08,.007)*glow*glimmer;
		}
		ROUGHNESS=clamp(finish.y*.93,.56,.95)-wet*.19;
		AO=finish.x;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*delta*.98);
	}else if(kind>9.5){
		float border=smoothstep(.35,.46,abs(UV2.x-.5));
		vec2 q=vec2(UV2.x-.5,(UV2.y-.42)*1.43);
		float star=abs(length(q)-.171-.097*cos(4.*atan(q.y,q.x+.0001)));
		float crest=min(star,abs(length(q)-.253));
		float embroidery=1.-smoothstep(.009,.028,min(crest,abs(abs(q.x)-.389)));
		surface=mix(surface,vec3(.68,.41,.094),max(border*.48,embroidery));
		surface*=.64+.34*UV2.y;
		BACKLIGHT=surface*.17;
	}else if(kind>8.5){
		float ripple=sin(TIME*2.8+loc.y*24.+sin(loc.x*14.)+loc.z*11.);
		surface=vec3(.04,.23,.25)+.061*ripple;
		EMISSION=vec3(.037,.29,.36)*(.73+.29*ripple);
		ROUGHNESS=.14;
		METALLIC=.34;
	}else if(kind>4.5){
		vec4 bough=texture(canopy,UV2);
		if(bough.a<.49)discard;
		float value=dot(bough.rgb,vec3(.3,.58,.12));
		float blossoms=smoothstep(.57,.85,value);
		surface*=clamp((value+.046)*2.,.25,1.24);
		surface=mix(surface,bough.rgb*.68,kind<5.5?.26:.32);
		float leaf_tip=1.-fract(UV2.y*2.);
		float sunlight=smoothstep(.04,.86,value*.34+leaf_tip*.35+canopy_light*.42);
		float crown=smoothstep(.04,3.7,loc.y);
		float hue=sin(2.31*origin.x+origin.z*.86);
		surface*=mix(vec3(.84,1.06,.91),vec3(1.38,1.,.8),.5+.5*hue);
		surface*=.81+.26*crown+.21*sunlight+.12*hue;
		surface=surface/(1.+surface*.51)*mix(.67,.95,daylight);
		EMISSION=surface*(.039+.075*sunlight*daylight);
		if(woodland){
			// Filtered sunlight catches only the edges of the leaf sprays.
			EMISSION+=vec3(.063,.072,.023)*sunlight*sunlight*leaf_tip*(.56+value)*daylight;
		}
		if(kind>7.5)surface=mix(surface,bough.rgb,blossoms);
		if(ice && kind>5.5 && kind<6.5){
			// Keep the underside and the stem dark. Snow catches on the upper
			// needles and thins at the trailing edge of each branch.
			float burden=smoothstep(.18,.43,COLOR.b);
			float gust=.5+.5*sin(origin.z*1.7-origin.x*2.2);
			float tuft=leaf_tip*(1.-abs(fract(2.*UV2.x)-.5)*1.04);
			float crust=smoothstep(.205,.503,value*.54+tuft*.56+crown*.19+.081*sunlight-.057*gust);
			float fleck=crust*(.08+.91*burden);
			vec3 needles=mix(vec3(.011,.038,.041),vec3(.035,.173,.11),leaf_tip)*(.54+value);
			vec3 powder=mix(vec3(.23,.295,.339),vec3(.507,.61,.65),.29*sunlight+.52*crown+.17*gust);
			surface=mix(needles,powder*(.82+value*.68),fleck)*(.84+.16*daylight);
			EMISSION=surface*(.024+.074*sunlight);
		}
		if(glade){
			// Cool blue-green shade under the forest canopy. Warm the tips only.
			float flower=smoothstep(.02,.31,COLOR.r-COLOR.g);
			float outside=.76+.32*leaf_tip+.12*canopy_light;
			vec3 shade=mix(vec3(.79,.85,1.01),vec3(.95,.89,.93),flower);
			float hue_seed=.5+.5*sin(origin.x*1.46+origin.z*2.99);
			vec3 bloom=mix(vec3(.86,.94,1.1),vec3(1.04,.85,.93),hue_seed);
			surface*=outside*shade*mix(vec3(.83,.96,1.02),bloom,flower);
			EMISSION=surface*(.12+.12*sunlight+.04*flower);
		}
		vec3 spray_normal=mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*local_n;
		NORMAL=normalize(spray_normal+mat3(VIEW_MATRIX)*vec3(0.,.62,0.));
		BACKLIGHT=surface*(ice?.11:.33);
		ROUGHNESS=.74-.34*wet;
	}else if(kind>3.5){
		EMISSION=surface*(1.4+.36*glimmer+.82*(1.-daylight));
	}else if(kind>2.5){
		METALLIC=.61;
		ROUGHNESS=.26+.21*texture(stone_arm,loc.xz+loc.y).g;
		surface*=.88+.44*texture(stone_color,loc.xz+loc.y).r;
	}else if(kind>1.5){
		bool processed=kind>2.25;
		vec3 grain=processed ? strata(loc*.74,local_n,timber_color,timber_n,timber_arm,delta,finish) : strata(loc*.62,local_n,bark_color,bark_n,bark_arm,delta,finish);
		surface*=mix(.32,1.74,grain.r)*(.62+.38*finish.r);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*delta*.87);
		ROUGHNESS=clamp(finish.y,.43,.98)-.25*wet;
	}else{
		if(!FRONT_FACING)NORMAL=-NORMAL;
		NORMAL=normalize(NORMAL*.62+mat3(VIEW_MATRIX)*vec3(0.,.87,0.));
		BACKLIGHT=surface*.27;
		surface*=.7+.3*smoothstep(.0,.24,loc.y);
	}
	ALBEDO=surface*(1.-.13*wet);
}
