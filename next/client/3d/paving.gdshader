shader_type spatial;
render_mode cull_disabled;
varying vec3 point;
uniform vec3 target;
uniform float reach;
uniform vec4 region_tint : source_color = vec4(1.0);
uniform bool hide_deck;
uniform int biome = 0;
uniform float storey = 0.;
uniform float dais_radius = 0.;
uniform bool high_tower;
uniform float wet = 0.;
uniform float daylight = 1.;
uniform float motion = 1.;
uniform sampler2D looking_glass : filter_linear, repeat_disable;
uniform bool reflection_on = false;
uniform vec2 span;
uniform vec2 lanes = vec2(32.5);
uniform float sector_width = 96.;
uniform sampler2D wall_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D court_margin : filter_linear, repeat_disable;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable;
uniform sampler2D road_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D bed_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bed_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bed_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D plank_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plank_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plank_arm : filter_linear_mipmap, repeat_enable;

// World-space limestone, bronze inlay, oak grain, ripples and rough pasture.
// Shared coordinates keep the patterns continuous across terrain quads.
float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1031,.1030,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
// Interference of two bent wave fields. The crests are refracted on the
// bottom while the mirror camera supplies the much longer reflected ripples.
float caustics(vec2 p,float t,float pixel) {
	vec2 q=p*vec2(8.7,7.1);
	vec2 swell=sin(q.yx*.79+t*vec2(.91,-1.1));
	vec2 shape=q+swell*1.56+sin(q*.47-t*.67)*.91;
	float crest=abs(sin(shape.x+t*.61)+cos(shape.y-t*.72));
	return 1.-smoothstep(.01,.18+pixel*2.1,crest);
}
void vertex() {
	point=VERTEX;
}
float line(float d,float width){
	return 1.-smoothstep(width,width+.014,abs(d));
}
float sigil(vec2 q,float n){
	float r=length(q);
	float a=atan(q.y,q.x+.00001);
	float spoke=cos(a*n);
	float outer=line(r-2.63,.038)+line(r-2.37,.015)+line(r-2.28,.019);
	float key=line(abs(r-2.5)-.043,.015)*step(-.31,cos(a*32.));
	float petals=line(r-(1.06+.69*spoke),.027)+line(r-(1.06-.69*spoke),.027);
	return clamp(outer+key+petals+line(r-.49,.024)+line(r-1.92,.012),0.,1.);
}
#include "res://assets/tower.gdshaderinc"
#include "res://assets/glacier.gdshaderinc"
#include "res://assets/mine.gdshaderinc"
void fragment() {
	if (UV.x>4.5 && hide_deck) discard;
	vec2 p=point.xz;
	float t=TIME*motion;
	float stain=noise(p*.72)*.55+noise(p*2.81)*.3+noise(p*8.3)*.15;
	float scale=noise(p*.163+vec2(1.1,4.));
	float grain=noise(p*7.1);
	// Trees change at sector boundaries. Blend the soil around them instead of
	// cutting a straight line through grass, gravel and wheel tracks.
	float patch_x=p.x+(scale-.5)*12.+(stain-.5)*5.;
	float autumn=smoothstep(-10.,10.,patch_x-sector_width*2.);
	bool court=biome==0 || biome==2 || biome==3;
	bool wood=(UV.x>1.5 && UV.x<2.5) || UV.x>4.5;
	bool pool=UV.x>2.5 && UV.x<3.5;
	bool outside=court && UV.y>.5; // The far bank lies outside both painted masks.
	float liquid=pool ? 1.:0.;
	float wetness=wet;
	vec2 plaza=p-vec2(48.5,-28.5);
	// The second lane is also dry ground in the flooded sands.
	float bend=.55*sin(p.x*.32)+.84*(scale-.5);
	float path=abs(p.y+lanes.x+bend);
	if(lanes.x!=lanes.y)path=min(path,abs(p.y+lanes.y-bend));
	float edge=smoothstep(.91,2.78,path+(stain-.5)*2.71);
	float mix_bed=edge;
	float margin=0.;
	float repeat_m=4.95;
	float road_size=5.1;
	vec3 tone=vec3(1.);
	if(court){
		road_size=5.65;
		tone=vec3(.69,.66,.56);
		float verge=outside?1.:texture(court_margin,vec2(p.x,-p.y)/span).r;
		margin=verge*(1.-verge)*4.;
		float chips=(stain-.5)*1.27+(grain-.5)*.24;
		mix_bed=smoothstep(.01,.96,verge+margin*chips);
		if(biome==2){
			repeat_m=3.47;
			tone=vec3(.74,.72,.67);
			mix_bed*=smoothstep(2.51,3.17,length(plaza));
		}
		if(biome==3){
			mix_bed=smoothstep(.29,.72,verge);
			repeat_m=3.84;
			tone=vec3(.47,.52,.75);
		}
	}else if(biome==1){
		float pasture=smoothstep(-9.,9.,patch_x-sector_width);
		tone=mix(vec3(1.10,1.0,.79),vec3(.83,.97,.85),pasture);
		tone=mix(tone,vec3(.88,.76,.69),autumn);
		mix_bed*=1.-.51*autumn;
	}else if(biome==4 || biome==5 || biome==9){
		tone=biome==5?vec3(.82,.74,.97):vec3(.91,.94,.81);
		if(biome==9)tone=mix(tone,vec3(1.31,.84,.62),autumn);
		repeat_m=3.75;
	}else if(biome==7){
		liquid=smoothstep(.12,.89,edge)*smoothstep(.21,.48,stain+.117*scale);
		tone=vec3(.51,.68,.71);
	}else if(biome==8){
		mix_bed=smoothstep(.21,.68,stain*.6+edge*.38+scale*.25-.07);
		tone=vec3(.87,.94,1.0);
	}else if(biome==6){
		// Use the same road centres for paving and the gravel shoulders.
		float side=min(abs(p.y+lanes.x),abs(p.y+lanes.y));
		mix_bed=smoothstep(.78,2.31,side+(stain-.5)*2.34+(scale-.5)*1.53);
		tone=vec3(.84,.83,.87);
		road_size=3.56;
	}else if(biome==10){
		mix_bed=0.;
		tone=mix(vec3(.77,.68,.91),vec3(.99,.91,.84),.5+.5*cos(storey*2.3));
	}else{
		mix_bed=biome==11?.79+.21*edge:.19+.76*edge;
		tone=biome==11?vec3(.68,.57,.54):vec3(.79,.77,.78);
	}
	// World-space texture gradients stay consistent across terrain quads.
	vec2 road_uv=p/road_size;
	if(!court && biome!=10 && biome!=7)road_uv+=vec2(scale,noise(p*.24))*.108;
	vec2 bed_uv=p/repeat_m+vec2(.24,.49)+vec2(scale,noise(p*.19))*.19;
	vec3 arm=texture(road_arm,road_uv).rgb;
	vec3 relief=texture(road_n,road_uv).rgb*2.-1.;
	vec3 surface=texture(road_color,road_uv).rgb;
	vec3 soil=texture(bed_color,bed_uv).rgb;
	vec3 sub=texture(bed_arm,bed_uv).rgb;
	vec3 slope=texture(bed_n,bed_uv).rgb*2.-1.;
	float depth=(sub.r-arm.r)*.54;
	mix_bed=clamp(mix_bed+depth*4.*mix_bed*(1.-mix_bed),0.,1.);
	if(biome==8){
		// Snow drifts collect on the verge and expose compressed tracks.
		float drift=noise(p*vec2(.39,1.7)+stain*.53);
		mix_bed=clamp(mix_bed+.68*edge*drift+.11*grain,0.,1.);
		soil=mix(soil,vec3(.61,.67,.74),.29)*(.71+.49*drift);
	}
	if(biome==1 || biome==0)soil*=vec3(.58,.76,.61);
	if(biome==3)soil*=vec3(.58,.72,.78);
	if(biome==2)soil*=vec3(.72,.84,.84);
	if(biome==4 || biome==9 || biome==2){
		float patch=smoothstep(.19,.83,scale*.56+stain*.63+sub.r*.21);
		soil=mix(soil,soil.ggg*vec3(.71,1.18,.53),patch*(biome==2?.45:.72));
		soil*=mix(vec3(.82,.92,.82),vec3(1.15,1.05,.71),smoothstep(.32,.78,grain*.34+stain*.61));
	}
	if(biome==2){
		// Moss follows recessed grout and soil pockets. Bare stone remains neutral.
		float fringe=smoothstep(.18,.88,margin*.88+.43*stain);
		float moss=fringe*(1.-smoothstep(.49,.93,arm.r))*(.59+.41*grain);
		surface=mix(surface,soil*vec3(.92,1.12,.67),moss);
	}
	if(court && abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y)<.48){
		vec2 wall_uv=vec2(p.x+p.y,-point.y)/2.05;
		surface=texture(wall_color,wall_uv).rgb*.94;
		arm=texture(wall_arm,wall_uv).rgb;
		relief=texture(wall_n,wall_uv).rgb*2.-1.;
		mix_bed=0.;
	}else if(wood){
		vec2 board=p.yx*vec2(.29,.24);
		board.x+=floor(board.y)*.45;
		float gap=1.-smoothstep(.419,.496,abs(fract(p.y*3.5)-.5));
		surface=texture(plank_color,board).rgb*vec3(1.52,1.19,.96)*(.19+.81*gap);
		arm=texture(plank_arm,board).rgb;
		relief=texture(plank_n,board).rgb*2.-1.;
		mix_bed=0.;
	}
	surface=mix(surface,soil,mix_bed)*tone;
	arm=mix(arm,sub,mix_bed);
	relief=mix(relief,slope,mix_bed);
	float ao=outside?1.:texture(contact,vec2(p.x,-p.y)/span).r;
	if(outside && !pool){
		float bank=smoothstep(-.33,.48,point.y+stain*.18-.12);
		ao=mix(.38,.98,bank);
		surface*=mix(vec3(.71,.62,.57),vec3(.74,.92,.71),bank);
	}
	float rough=clamp(arm.g*.94,.35,.92);
	surface*=mix(.37,1.,arm.r)*(.76+.33*scale+.15*stain);
	if(biome==8){
		frozen_channel(p,path,patch_x,scale,grain,stain,mix_bed,surface,relief,rough);
	}else if(biome==6){
		mine_track(p,patch_x,scale,grain,stain,mix_bed,surface,relief,rough);
	}
	bool woodland=biome==2 || biome==4 || biome==9;
	if(woodland){
		vec2 leaf=p+vec2(.13,.27)*sin(p*.75+t*.74);
		float open=noise(leaf*.57)*.43+noise(leaf*1.62)*.38+noise(leaf*4.8)*.19;
		float light=smoothstep(.44,.72,open)*daylight;
		surface*=mix(vec3(.78,.87,.94),vec3(1.25,1.24,1.04),light);
		surface+=vec3(.052,.047,.008)*light*ao;
	}
	float inlay=0.;
	if(court && !outside && !wood && !pool){
		float radius=length(plaza);
		float kerb=min(abs(plaza.x),abs(plaza.y));
		inlay=sigil(plaza,biome==3?6.:4.);
		float angle=atan(plaza.y,plaza.x+.0001);
		if(biome==2){
			float petals=1.76+.74*cos(angle*8.);
			inlay=max(inlay,line(radius-petals,.038));
			surface*=mix(vec3(.91,.77,.97),vec3(1.08,.96,1.03),mix_bed);
			surface*=1.-.17*margin;
		}else if(biome==3){
			// Polished concentric stone courses around the observatory. Give the
			// stones alternating cuts and keep the central sigil clean.
			float annulus=smoothstep(1.15,1.5,radius)*(1.-smoothstep(5.12,5.4,radius));
			float row=floor((radius-.05)*2.);
			float sweep=angle*7.639437+.5*mod(row,2.);
			float join=min(abs(fract(sweep)-.5)*radius*.13,abs(fract((radius-.05)*2.)-.5)*.5);
			float bevel=smoothstep(.0,.039,join);
			float patina=noise(vec2(floor(sweep+.5),row)*2.37);
			vec3 stone=mix(vec3(.46,.59,.87),vec3(.37,.60,.66),patina);
			surface*=mix(vec3(.49,.60,.81),stone*(.61+.52*bevel),annulus);
			surface*=.72+.49*smoothstep(.19,.85,stain);
			rough=mix(rough,.41+.31*patina,annulus);
			float keys=line(abs(radius-4.68)-.12,.016);
			float spark=line(abs(fract(angle*3.8197186)-.5)*.74+abs(radius-4.68)-.087,.021);
			inlay+=keys*.47+spark*.81;
			surface*=1.-.32*margin;
			inlay+=line(radius-3.3,.041)+line(radius-3.57,.025);
			if(radius>2.89 && radius<3.55)inlay+=line(sin(24.*angle),.1);
		}
		if(radius>3.){
			inlay+=line(kerb-2.05,.044)+line(kerb-2.21,.018);
			surface*=1.-.41*line(kerb-2.13,.13);
		}
		float band=line(radius-2.48,.22)+.88*line(radius-1.16,.83);
		if(biome==0 && radius>3.){
			// Worn meander border inset into Mycenae's processional roads.
			vec2 trail=abs(plaza);
			vec2 turn=vec2(fract(max(trail.x,trail.y)*1.18)-.5,(kerb-2.13)*3.9);
			float meander=min(max(abs(turn.x-.22)-.045,abs(turn.y+.13)-.32),max(abs(turn.x+.14)-.042,abs(turn.y-.11)-.31));
			meander=min(meander,max(abs(turn.x-.041)-.18,abs(turn.y+.42)-.038));
			meander=min(meander,max(abs(turn.x+.32)-.18,abs(turn.y-.41)-.039));
			inlay+=.83*(1.-smoothstep(.0,.038,meander));
		}
		surface*=mix(vec3(1.),biome==3?vec3(.32,.42,.79):vec3(.68,.44,.28),band);
	}else if(biome==10 && high_tower){
		tower_paving(p,soil,stain,grain,surface,relief,rough,inlay);
	}
	inlay=clamp(inlay,0.,1.)*(.48+.52*arm.r);
	surface=mix(surface,vec3(.68,.41,.14)*(.65+.49*grain),inlay);
	METALLIC=inlay*.5;
	rough=mix(rough,.31,inlay);
	if(biome==3){
		float pulse=.5+.5*sin(length(plaza)*2.5-t*.91);
		EMISSION=mix(vec3(.043,.22,.36),vec3(.11,.51,.71),pulse)*inlay;
	}
	if(biome==10){
		vec3 core=storey<4.?vec3(.12,.31,.34):(storey<8.?vec3(.32,.17,.39):vec3(.36,.19,.051));
		EMISSION=core*inlay*(storey>0.?.68:.24);
	}
	if(biome==11){
		// Stretch fault lines with multi-scale flow, bias them into scan crevices.
		vec2 v=p*.81+vec2(stain,noise(p*.84))*.68+vec2(grain,noise(p*4.2))*.13+relief.xy*.082;
		vec2 cell=floor(v);
		float a=3.,b=3.;
		for(int i=-1;i<2;i++)for(int j=-1;j<2;j++){
			vec2 g=cell+vec2(float(i),float(j));
			float dist=length(g+.16+.66*vec2(hash(g),hash(g+12.))-v);
			b=min(b,max(a,dist)); a=min(a,dist);
		}
		// Cooled basalt across both travelled lanes. Leave the hottest
		// seams in the lava district, clear of the squared impact marks.
		float sector=patch_x/sector_width;
		float vents=1.-smoothstep(.39,.59,abs(sector-1.5));
		float throne=smoothstep(3.91,4.09,sector);
		float verge=smoothstep(1.18,3.84,path+stain-.5);
		float heat=smoothstep(.29,.81,scale+.22*stain)*(.18+.66*verge+.13*stain);
		heat*=.53+.47*vents+.16*throne;
		float fault=max(.0,b-a+.058*(arm.r-.74)-.021*heat);
		float hot=heat*exp(-fault*26.)*(.76+.29*grain+.07*sin(t*.86+p.x*2.8+stain*4.));
		float glow=heat*exp(-fault*6.1);
		float crust=1.-smoothstep(.017,.139,fault);
		vec3 basalt=mix(vec3(.42,.86,1.29),vec3(.65,.77,.82),verge);
		surface*=basalt*(.84+.31*grain-.31*crust);
		rough=mix(rough,.86,crust);
		EMISSION=vec3(.38,.052,.011)*glow+vec3(.82,.155,.031)*hot+vec3(.14,.48,.065)*hot*hot*hot;
	}
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(relief.x,0.,-relief.y)*(.98-inlay*.63));
	surface*=.34+.66*ao;
	AO=arm.r*ao;
	if(wetness>.01){
		float waterline=stain*.36+scale*.57+grain*.05-.13*arm.r;
		float puddle=smoothstep(.37,.44,waterline)*wetness;
		float wind=noise(p*vec2(2.32,8.41)+t*vec2(.17,.72))-.5;
		float glint=smoothstep(.08,.46,wind)*puddle;
		float sky=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		surface*=.84-.43*puddle;
		EMISSION+=vec3(.077,.134,.167)*puddle*(.28+1.66*sky+.82*glint)*(.45+.55*daylight);
		NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*vec3(wind*.11,1.,wind*.049),puddle*.88));
		rough=.56-.38*puddle;
	}
	float pixel=length(fwidth(p));
	if(liquid>.01){
		vec2 wave=vec2(noise(p*vec2(1.57,4.1)+t*vec2(.45,.26)),noise(p*vec2(3.9,8.4)-t*vec2(.23,.65)))-.5;
		vec2 ripple=wave*vec2(.017,.034);
		vec3 reflected=reflection_on?texture(looking_glass,clamp(vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+ripple,vec2(.002),vec2(.998))).rgb:vec3(.16,.38,.49);
		vec3 lake=mix(vec3(.006,.077,.129),vec3(.023,.31,.28),stain);
		float glint=smoothstep(.16,.42,wave.x+wave.y*.27)*smoothstep(.59,.87,grain);
		float light=caustics(p,t,pixel)*smoothstep(.26,.67,stain+wave.x*.36);
		float shore=pool ? 0. : 1.-smoothstep(.04,.28,abs(liquid-.53+wave.y*.17));
		float foam=shore*smoothstep(.37,.67,grain+wave.x*.28);
		vec3 water_n=mat3(VIEW_MATRIX)*normalize(vec3(wave.x*.24,1.,wave.y*.29));
		float fresnel=.36+.36*pow(1.-abs(dot(water_n,VIEW)),2.);
		if(outside){
			// Sunlight reaches less of the bed under the rampart than in town.
			float by_wall=1.-smoothstep(.42,2.84,max(abs(p.x-span.x*.5)-span.x*.5,abs(p.y+span.y*.5)-span.y*.5));
			light*=.37;
			fresnel*=.64-.41*by_wall;
			lake*=.84-.44*by_wall;
		}
		surface=mix(surface,lake*.59+surface*.24+vec3(.061,.107,.088)*light,liquid);
		EMISSION=reflected*vec3(.95,1.08,1.19)*fresnel*liquid;
		EMISSION+=vec3(.52,.85,.9)*((.067*light+.46*glint)*liquid+.38*foam)*(.23+.77*daylight);
		NORMAL=normalize(mix(NORMAL,water_n,liquid*.94));
		rough=mix(rough,.23,liquid);
	}
	float clouds=noise(p*.093+vec2(t*.043,t*.014));
	float shade=biome==6 || biome==10 ? 1.:.63+.46*smoothstep(.18,.72,clouds);
	ROUGHNESS=rough;
	ALBEDO=surface*shade*mix(vec3(1.),region_tint.rgb,.16);
	if (reach>0. && abs(distance(p,target.xz)-reach)<.067 && abs(point.y-target.y)<=.55) {
		ALBEDO = vec3(.15,.08,.02);
		if (abs(distance(p,target.xz)-reach)<.039) EMISSION = vec3(1.,.65,.10);
	}
}
