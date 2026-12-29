shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 tint : source_color = vec3(1.);
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool painted;
uniform bool cutout;
uniform int surface_type;
uniform float power;
varying vec3 position_world;

void vertex() {
	position_world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float band(float center, float width, float x) {
	return smoothstep(center-width,center+width,x);
}
void fragment(){
	vec4 tex = texture(cloth,UV);
	if(cutout && tex.a < .43) discard;
	vec3 n = normalize(NORMAL);
	if (n.z < 0.) n=-n;
	vec3 base = tint*tex.rgb*pow(max(COLOR.rgb,vec3(.0001)),vec3(.90));
	vec3 sun = normalize(painted?vec3(.75,.73,.48):vec3(-.78,.92,.65));
	float ndl = dot(n,sun);
	float nv = max(0.,n.z);
	float shine = dot(n,normalize(sun+VIEW));
	float bright = band(.22,painted?.14:.039,ndl);
	float reflect = band(.81,.06,ndl);
	float rim = pow(1.-nv,3.);
	vec3 shade = painted?vec3(.62,.70,.76):vec3(.58,.52,.73);
	vec3 lit = painted?vec3(1.04,1.02,.94):vec3(1.10,1.04,1.07);
	vec3 color = base*mix(shade,lit,bright);
	vec3 edge = painted?vec3(1.,.86,.55):vec3(.63,.90,1.);
	float ink = 0.;
	if (surface_type==1 || surface_type==2) {
		// The face uses a broad warm terminator. Fingers keep the sharper shadows.
		bool face = surface_type==1;
		float detail = face ? .32 : .05;
		float tone = band(face ? -.09:.14,painted?.21:.075,ndl+detail*n.z);
		vec3 flesh = mix(base,vec3(1.,.843,.749),face?.14:.07);
		vec3 half_light = painted?vec3(.87,.694,.67):vec3(.93,.786,.796);
		color = flesh * mix(half_light,vec3(.97,.945,.932),tone);
		color += (1.-tone)*vec3(.036,.006,.023);
		if(!face) {
			ink=.35*(1.-band(.05,.21,nv));
			color *= .94;
		} else if(length(UV2)>.00001) {
			float x = abs(UV2.x);
			// Keep the chin readable against the neck even in flat fill.
			float jaw = UV2.y+.040-.025*pow(min(x/.062,1.),1.9);
			float neck = (1.-band(.003,.004,jaw))*step(abs(UV2.y),.30);
			vec3 shadow = painted?vec3(.88,.81,.79):vec3(.90,.763,.765);
			color=mix(color,base*shadow,neck*(.86-.42*band(.036,.025,-jaw)));
			color*=1.-.079*exp(-abs(jaw)*510.);
			color=mix(color,vec3(.994,.787,.693),.12*smoothstep(-.04,.04,UV2.y));

			float seam = UV2.y+.00065-.00145*smoothstep(.001,.016,x);
			float blush = exp(-dot((vec2(x,UV2.y)-vec2(.045,.035))/vec2(.021,.009),
								  (vec2(x,UV2.y)-vec2(.045,.035))/vec2(.021,.009)));
			color=mix(color,vec3(.99,.43,.38),blush*.22);
			float mark = (1.-band(.00056,.00046,abs(seam)))*(1.-band(.015,.0016,x));
			color=mix(color,vec3(.389,.09,.16),.89*mark);
			rim *= .20;
		}
	} else if (surface_type==3) {
		// Read the graphic shapes of hair locks first, fine strands second.
		vec3 gold = painted?vec3(.90,.678,.372):vec3(1.,.805,.509);
		float strands = mix(.85,1.05,band(.55,.29,base.g));
		float sweep = position_world.y+.026*n.x-.031*cos(position_world.x*19.);
		float sheen = 1.-band(.014,.009,abs(sweep-1.64+.013*cos(76.*position_world.x)));
		color = mix(base,gold,painted?.67:.53)*strands;
		color *= mix(painted?vec3(.72,.65,.65):vec3(.83,.626,.67),lit,bright);
		color += (.238*sheen+.087*reflect)*vec3(1.,.87,.63)*(.45+.55*nv);
		color += .15*edge*band(.48,.1,dot(n,vec3(.86,.1,-.25)));
		ink = .22*(1.-band(.0,.12,nv));
	} else if (surface_type==6) {
		color=base*mix(vec3(.42,.50,.633),vec3(.89,.904,.931),band(.61,.035,ndl));
		color+=.085*edge*band(.81,.05,shine);
	} else if (surface_type==4) {
		// Gold, steel and cut stones have narrow, separated specular shapes.
		float facet = band(.51,.055,ndl);
		float flash = band(.87,.025,shine);
		float streak = 1.-band(.074,.02,abs(shine-.42));
		color = mix(base*vec3(.61,.44,.52),base*1.13,facet);
		color += vec3(1.,.845,.62)*(.37*flash+.24*streak);
		color += vec3(.63,.81,1.)*.21*band(.27,.035,n.y)*step(ndl,.1);
		ink = .18*(1.-band(.0,.17,nv));
	} else if(surface_type==5) {
		// Preserve painted eyes, lashes and eyebrows even in shadow.
		color=base*1.04;
		rim=0.;
	} else {
		color += base*reflect*.11;
		ink = .31*(1.-band(.0,.105,nv));
	}
	color += edge*rim*(painted?.24:.31)*(.55+.45*abs(n.x));
	color += power*vec3(.016,.061,.085)*smoothstep(.0,.8,-n.y+.1)*(1.-smoothstep(1.33,1.67,position_world.y));
	if (painted) {
		color=mix(color,vec3(.49,.682,.70),.056);
		color+=vec3(.041,.023,.003)*band(.51,.22,ndl);
	} else {
		color=mix(color,vec3(.112,.058,.173),ink);
	}
	ALBEDO=color*(surface_type==5?1.:.925);
}
