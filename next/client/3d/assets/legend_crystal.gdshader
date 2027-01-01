shader_type spatial;
render_mode cull_disabled;
uniform int surface=0;
void fragment(){
	vec3 base=COLOR.rgb;
	if (!FRONT_FACING) NORMAL=-NORMAL;
	float f=pow(1.-abs(dot(NORMAL,VIEW)),2.3);
	float glint=pow(max(dot(NORMAL,normalize(vec3(-.28,.46,.84))),0.),40.);
	if (surface==4) {
		ALBEDO=base*.82;
		ROUGHNESS=.72;
		SPECULAR=.23;
		EMISSION=base*.095;
	} else {
		ALBEDO=base*.78;
		ROUGHNESS=surface==2?.7:.27;
		SPECULAR=surface==2?.07:.5;
		EMISSION=surface==2?vec3(0.):base*(surface==3?.8:.24+.08*f);
		if(surface==0){ EMISSION+=vec3(.67,.84,1.)*(.19*f+.36*glint); }
	}
}
