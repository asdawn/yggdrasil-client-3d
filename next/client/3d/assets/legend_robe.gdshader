shader_type spatial;
render_mode cull_disabled;
uniform int surface=0;
uniform int legend=38;
void fragment(){
	vec3 base=COLOR.rgb;
	if (!FRONT_FACING) NORMAL=-NORMAL;
	vec2 p=UV2;
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),2.7);
	float detail=1.-smoothstep(.001,.009,fwidth(p.x)+fwidth(p.y));
	float weave=sin((p.x+p.y)*670.)*cos((p.x-p.y)*640.);
	ALBEDO=base*(.81+.06*detail*weave);
	ROUGHNESS=.59;
	if(surface==2){
		float strand=sin(630.*p.x+17.*sin(p.y*8.));
		float shine=pow(max(0.,1.-abs(NORMAL.y-.25)*1.65),4.);
		ALBEDO=base*(.82+.075*strand*detail+.08*shine);
		EMISSION=base*(.099+.18*edge+.13*shine);
		ROUGHNESS=.46;
		SPECULAR=.3;
	} else if(surface>=4){
		ALBEDO=base*.94;
		METALLIC=.59;
		ROUGHNESS=.25;
		EMISSION=base*(.14+.28*edge);
	} else if(surface==3){
		ROUGHNESS=.69;
	} else {
		float u=abs(p.x)*50.;
		float v=p.y*41.;
		float motif=legend==38?sin(u+cos(v)):legend==39?cos(u)*cos(v):cos(u+v)*cos(u-v);
		float stitch=smoothstep(.85,.99,motif)*detail;
		ALBEDO+=base*stitch*.084;
		ROUGHNESS=surface==1?.4:.61;
		EMISSION=base*(.067+.1*edge);
	}
}
