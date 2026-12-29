shader_type spatial;
render_mode cull_disabled;
uniform bool stonework;
uniform bool keep;
uniform bool snow;
uniform bool woodland;
uniform bool lava;
varying vec3 p;
varying vec3 n;

#include "res://assets/strata.gdshaderinc"
uniform sampler2D cliff_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_arm : filter_linear_mipmap, repeat_enable;
void vertex(){
	p=VERTEX; n=NORMAL;
}
void fragment(){
	vec3 bump;
	vec2 finish;
	vec3 slope=normalize(n);
	vec3 rock=strata(p/(stonework?4.5:3.68),slope,cliff_color,cliff_n,cliff_arm,bump,finish);
	vec3 tone=COLOR.rgb;
	float wall=smoothstep(.0,1.52,p.y);
	vec3 albedo=rock*(tone*1.69+.21)*(.5+.62*wall);
	if(keep){
		float cap=UV.y;
		vec2 course=abs(fract(p.xz)-.5);
		float joint=smoothstep(.468,.498,max(course.x,course.y));
		if(cap>.5){
			vec2 axis=cap>3.5?p.zx:p.xz;
			cap-=step(3.5,cap)*3.;
			float crosscut=.5-abs(fract(axis.y)-.5);
			float span=abs(fract(axis.x*.5)-.5)*2.;
			float inset=abs(crosscut-.174);
			float bevel=step(2.5,cap);
			float binding=1.-smoothstep(.069,.099,span);
			float stud=1.-smoothstep(.038,.066,span+inset);
			float wire=1.-smoothstep(.009,.027,abs(inset-.085));
			float metal=max(step(1.5,cap)-bevel,max(.71*wire,.8*binding));
			albedo=mix(vec3(.176,.199,.239)*(1.+.6*bevel),vec3(.69,.451,.162),metal);
			albedo*=(.72+rock.g*1.45)*(1.-smoothstep(.964,.998,span)*.73);
			albedo=mix(albedo,vec3(.65,.75,.89),stud);
			bump*=.28;
			finish.g=.49;
			METALLIC=.22+.48*metal;
		}else if(n.y>.8){
			albedo=vec3(.061,.078,.116)*(.48+2.03*rock.g);
			albedo*=1.-.58*joint;
			bump*=.54;
		}else{
			float y=p.y*2.51;
			float along=abs(n.x)>.71?p.z:p.x;
			float bond=abs(fract(along*.84+floor(y)*.5)-.5);
			float mortar=smoothstep(.459,.496,max(bond,abs(fract(y)-.5)));
			float plinth=1.-smoothstep(.11,.16,p.y);
			float bead=1.-smoothstep(.017,.045,abs(p.y-.67));
			albedo=vec3(.147,.153,.179)*(.76+1.44*rock.g);
			albedo*=1.-.67*mortar-.24*plinth;
			albedo=mix(albedo,vec3(.42,.263,.124)*(.58+rock.g),bead);
			bump*=.71;
			EMISSION=vec3(.034,.021,.011)*bead;
		}
	}else if(stonework){
		float trim=1.-smoothstep(.015,.037,abs(p.y-.68));
		albedo=mix(albedo,vec3(.43,.25,.1),trim*.6);
	} else if(snow){
		// Scoured slate shows through the rime in bands. Continuous world
		// coordinates keep ice, sheltered shelves and mineral seams aligned.
		float wind=.116*slope.x-.087*slope.z+.062*sin(dot(p,vec3(1.19,.91,1.74)));
		float grain=rock.g-.31;
		float bed=p.y+.31*sin(dot(p.xz,vec2(.94,.76)))+.153*grain+.12*bump.y;
		float fold=sin(6.3*bed+.43*sin(p.x*2.6+p.z));
		float ledge=smoothstep(.25,.91,fold);
		float shade=smoothstep(.061,.87,p.y);
		float cover=smoothstep(.833,1.066,slope.y+.34*bump.y+.46*grain+wind+.098*ledge);
		vec3 slate=vec3(.092,.133,.161)*(.49+1.91*rock.g)*(.71+.43*ledge);
		vec3 frost=vec3(.12,.255,.324)*(.84+1.16*grain);
		float glaze=smoothstep(.67,.953,slope.y+wind+.225*ledge+.24*bump.y);
		vec3 layer=mix(slate,frost,glaze*.77);
		float split=abs(sin(5.48*bed+.39*sin(p.x*4.+p.z)+.33*grain));
		float flake=1.-smoothstep(.019,.139,split);
		layer*=1.-.42*flake;
		layer+=vec3(.057,.098,.11)*smoothstep(.63,.939,fold)*glaze;
		vec3 snowfield=vec3(.389,.468,.54)*(.896+.49*grain);
		albedo=mix(layer,snowfield,cover)*(.59+.41*shade);
		float apron=1.-smoothstep(.01,.29,p.y+.049*grain);
		albedo=mix(albedo,vec3(.238,.31,.403)*(.93+.25*grain),apron);
		bump*=1.-.61*cover;
		finish.g=mix(finish.g,.36,glaze*(1.-cover));
	} else if(lava){
		float low=1.-smoothstep(.12,1.5,p.y+rock.r*.8);
		float heat=low*(.7+.3*sin(p.x*2.1+p.z*.74+TIME*.83));
		EMISSION=vec3(.76,.121,.018)*heat*(.3+pow(1.-finish.x,1.52));
	}
	if(woodland){
		float growth=dot(rock,vec3(.5,.9,.4))+bump.y*.26+n.y*.36;
		float seam=.36*sin(p.z*1.42+sin(p.x*1.7))+.22*cos(p.x*3.21+sin(p.z*6.));
		float moss=smoothstep(.22,.81,growth+seam+.27*(1.-wall));
		albedo=mix(albedo,vec3(.086,.162,.037)*(.42+1.8*rock.g),.74*moss);
	}
	ALBEDO=albedo*mix(.32,1.,finish.r);
	AO=finish.r*(.56+.44*wall);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*bump*1.09);
	ROUGHNESS=clamp(finish.g,.46,.96);
}
