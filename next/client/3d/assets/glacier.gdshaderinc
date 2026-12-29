// Static wind scour and a pressure-fractured ice sheet. Use the same
// world-space grain as the snow drifts to keep both banks continuous.
void frozen_channel(vec2 p,float path,float patch_x,float scale,float grain,float stain,
		float snow,inout vec3 surface,inout vec3 relief,inout float rough){
	float section=patch_x/sector_width;
	float gorge=smoothstep(.81,1.16,section);
	float cave=smoothstep(1.86,2.17,section);
	float wind=noise(p*vec2(.17,1.34)+vec2(scale,stain*.21));
	float snowline=path+(.5-scale)*3.7+(wind-.5)*1.22+(stain-.5)*1.6;
	float channel=1.-smoothstep(1.14,3.87,snowline);
	float drift=smoothstep(.33,.68,.53*wind+.36*scale+.28*stain);
	// Compressed sled tracks give way to buried gravel. Retain a broken
	// shoulder of powder where the runner cut into the bank.
	float cut=abs(path-.67+(stain-.5)*.084);
	float track=(1.-gorge*.82)*(1.-cave)*(.92-.8*drift)*(.46+.54*smoothstep(.22,.6,stain));
	float runner=track*(1.-smoothstep(.053,.108,cut));
	float rim=track*(1.-smoothstep(.018,.066,abs(cut-.122)));
	vec3 powder=vec3(.49,.65,.82)*(.46+.4*wind+.21*grain);
	surface=mix(surface,powder,snow*(.08+.24*drift));
	surface=surface*(1.-runner*.41)+vec3(.16,.19,.21)*rim;
	rough=mix(rough,.39,.78*runner);
	// Blue ice gathers beneath the snow in the gorge, then fills the
	// entire channel inside the grotto. This stays dry, traversable ground.
	float melt=.55*scale+.38*stain+.27*wind-.19*snow;
	float patch=smoothstep(.44,.68,melt);
	float ice=clamp(.07*patch+gorge*(.08+.61*patch)+cave*.73,0.,1.);
	ice*=clamp(.13+.92*channel+.21*patch-.24*drift,0.,1.);
	vec2 v=p*vec2(.31,.64)+vec2(.16,-.12)*p.yx;
	v+=vec2(scale,wind)*.24+vec2(stain,grain)*.075+vec2(stain*wind,.21*grain)*.17;
	float aa=clamp(length(fwidth(v)),.009,.055);
	// Derivatives above stay valid across the ice line. Skip the cell
	// search on dry, completely buried patches.
	if(ice<=0.)return;
	vec2 cell=floor(v);
	float a=3.,b=3.,lip_side=0.;
	for(int i=-1;i<2;i++)for(int j=-1;j<2;j++){
		vec2 g=cell+vec2(float(i),float(j));
		vec2 offset=vec2(hash(g),hash(g+27.));
		vec2 seed=g+.06+.88*offset;
		float d=length(seed-v);
		lip_side=d<a ? offset.x : lip_side;
		b=min(b,max(a,d));
		a=min(a,d);
	}
	float seam=max(0.,b-a+.024*(grain-.5));
	float fissure=1.-smoothstep(.001,.012+aa,seam);
	float rim_side=lip_side*.95+.08;
	float lip=1.-smoothstep(.003,.011+aa,abs(seam-.028));
	float deep=exp(-seam*9.);
	float vein=.16+.84*smoothstep(.34,.74,wind*.65+.52*stain);
	vec3 crust=mix(vec3(.068,.208,.272),vec3(.236,.419,.527),clamp(.71*scale+.58*wind-.11,0.,1.));
	crust=crust*(.79+.3*grain+.14*stain)+surface*.088;
	crust*=1.-vein*(.23*deep+.64*fissure);
	crust+=vec3(.33,.416,.441)*(lip*.71+deep*.37)*vein*rim_side;
	// Long milky plumes buried in the ice; no moving specular or glow.
	float flow=noise(p*vec2(.41,4.76)+scale);
	float plume=smoothstep(.52,.82,(flow*.35+.48*wind+.41*grain)*stain*1.54);
	float chips=smoothstep(.085,.31,length(relief.xy))*grain*flow;
	crust=mix(crust,powder,clamp(.34*plume+.39*chips,0.,1.));
	surface=mix(surface,crust,ice);
	relief.xy*=1.-ice*(.81-.24*deep);
	rough=mix(rough,.29+.28*deep+.12*drift,ice);
}
