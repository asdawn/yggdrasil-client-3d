// Cut slabs and the ore below them share the dry rock and gravel scans.
// Fade the minerals between districts alongside the three crystal colours.
void mine_track(vec2 p,float patch_x,float scale,float grain,float stain,
		float bed,inout vec3 surface,inout vec3 relief,inout float rough){
	float section=patch_x/sector_width;
	float cut=smoothstep(.89,1.15,section);
	float vault=smoothstep(1.84,2.13,section);
	vec3 rock=mix(vec3(.61,.92,1.09),vec3(.82,.77,1.04),cut);
	rock=mix(rock,vec3(.99,.84,.76),vault);
	vec3 ore=mix(vec3(.047,.211,.219),vec3(.155,.093,.236),cut);
	ore=mix(ore,vec3(.229,.127,.039),vault);
	surface=mix(surface,surface.ggg*vec3(.84,1.,1.12),.42)*rock;
	float aa=clamp(length(fwidth(p))*.58,.008,.056);
	float wheel=0.;
	float slab=1.-smoothstep(.06,.91,bed);
	if(slab>0.){
		// Course length, offset and chipped corners vary across both roads.
		vec2 v=p+.051*relief.xy+vec2(.13,.17)*(scale-.5)+.084*(stain-.5)+.032*(grain-.5);
		float row=floor(v.y/.73);
		float shift=hash(vec2(row,7.));
		vec2 size=vec2(1.04+.43*shift,.73);
		vec2 cell=v/size+vec2(shift*3.42,0.);
		float wear=hash(floor(cell));
		vec2 local=(fract(cell)-.5)*size;
		vec2 side=size*.5-abs(local);
		float joint=min(min(side.x,side.y),.72*(side.x+side.y-.044-.093*wear));
		float face=smoothstep(.003,.027+aa,joint);
		float chisel=1.-smoothstep(.008,.029+aa,abs(joint-.046));
		float edge=slab*(.42+.47*stain);
		surface*=mix(.92,.74+.33*wear+.12*grain,slab)*(1.-edge*(1.-face)*.62);
		vec2 bevel=step(side,side.yx)*sign(local);
		relief.xy+=bevel*vec2(1.,-1.)*chisel*.41*edge;
		// Only patches of the worn wheel cuts remain above the silt.
		float lane=p.y+(-p.y<(lanes.x+lanes.y)*.5 ? lanes.x : lanes.y);
		float track=abs(lane+.19*sin(p.x*.46)+.18*(scale-.5)+.032*relief.x)-.63;
		float grooves=slab*smoothstep(.33,.72,.72*scale+.44*stain+.17*wear);
		wheel=(1.-smoothstep(.009,.136+aa,abs(track)))*grooves;
		surface*=1.-wheel*.29;
	}
	// Broken mineral seams stay under the rubble. Water settles in the
	// grooves and hollows, muting their colour and softening the normal.
	if(bed>0.){
		float fold=scale+.21*(stain-.5)+.037*(grain-.5)+.05*relief.x;
		float seam=abs(fold-.47);
		float fleck=(1.-smoothstep(.003,.024+aa*.29,seam))*bed*smoothstep(.36,.74,stain+.14*grain);
		surface+=ore*fleck*(.51+.82*grain);
	}
	float seep=smoothstep(.37,.69,.46*stain+.51*scale+.19*bed-.14*grain);
	float damp=clamp(.87*seep+wheel*.43,0.,1.);
	surface*=1.-damp*.39;
	rough=mix(rough,.24,damp);
	relief.xy*=1.-damp*.63;
}
