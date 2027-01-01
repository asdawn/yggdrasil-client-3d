shader_type spatial;
render_mode cull_disabled;

uniform sampler2D strands : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.);
uniform vec4 dye : source_color = vec4(0.);
uniform float cutoff;
uniform bool single_sided;
varying vec3 fibre;
varying float sheen;

void fragment(){
	vec4 lock=texture(strands,UV);
	// The V axis follows each ribbon from root to tip. Let the fine ridges
	// fade as they approach a pixel, keeping the broad locks at field scale.
	float size=fwidth(UV.x);
	float comb=UV.x*6.2831853+.17*sin(UV.y*5.+UV.x*6.2831853);
	float wave=cos(comb*3.)*(1.-smoothstep(.056,.18,size));
	float ridge=cos(comb*11.+sin(UV.y*8.+comb*3.))*(1.-smoothstep(.013,.043,size));
	if(lock.a<cutoff || (single_sided && !FRONT_FACING))discard;
	vec3 tone=lock.rgb*tint.rgb*COLOR.rgb;
	float strand_light=clamp(dot(lock.rgb, vec3(.25,.6,.15))*.78+.23,0.,1.);
	tone=mix(tone,dye.rgb*strand_light,dye.a);
	// Open the shadows on the darker dyes without lifting the pale braids.
	float value=max(tone.x,max(tone.y,tone.z));
	tone=mix(tone,sqrt(tone),.27*(1.-smoothstep(.09,.59,value)));
	float root=smoothstep(.0,.28,UV.y);
	ALBEDO=tone*(.68+.25*root+.072*wave+.047*ridge);
	ROUGHNESS=.69;
	sheen=(.68+.17*wave+.15*ridge)*(.63+.37*root)*(1.-.31*smoothstep(.04,.27,size));
	fibre=BINORMAL+NORMAL*(.081+.028*wave+.029*ridge);
}

void light(){
	// A soft cross-strand reflection follows the half vector. Steady,
	// low intensity at grazing angles keeps the flyaways from sparkling.
	vec3 h=normalize(LIGHT+VIEW);
	float slope=dot(fibre,h);
	float band=pow(max(0.,1.-slope*slope),20.);
	float face=max(0.,dot(NORMAL,LIGHT));
	vec3 direct=LIGHT_COLOR*ATTENUATION/PI;
	DIFFUSE_LIGHT+=direct*face;
	SPECULAR_LIGHT+=direct*face*(.021+band*sheen*(vec3(.109)+.23*ALBEDO));
}
