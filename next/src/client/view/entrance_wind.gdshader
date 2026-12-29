shader_type canvas_item;
render_mode unshaded;

// Coordinates on the original painting. The pole, stonework and roots are fixed.
uniform float seconds;
uniform float strength;
const vec2 canvas = vec2(1672.0, 941.0);

float oval(vec2 p, vec2 center, vec2 span) {
	return 1.0 - smoothstep(0.58, 1.0, length((p-center)/span));
}

// Waves travel away from the hoist. Tension damps displacement at the pole.
// The moving highlight follows the slope of each fold.
vec3 cloth(float u, float height, float half_width, float phase) {
	float mask = smoothstep(0.0,0.26,u) * (1.0-smoothstep(1.0,1.14,u));
	mask *= 1.0 - smoothstep(half_width,half_width+30.0,abs(height));
	float a = u*8.6 - seconds*3.8 + phase + height*0.009;
	float b = u*15.0 - seconds*5.2 + phase;
	float tension = mask * (0.23+0.77*clamp(u,0.0,1.0));
	return vec3(2.8*cos(a), 11.0*sin(a)+2.1*sin(b), 0.095*cos(a)+0.035*cos(b))*tension;
}

void fragment() {
	vec2 p = UV*canvas;
	vec2 shift = vec2(0.0);
	float glint = 0.0;
	float gust = strength*(0.79+0.21*sin(seconds*1.39-p.x*0.004));
	if (p.y < 438.0) {
		vec3 fold = vec3(0.0);
		if (p.x > 63.0 && p.x < 305.0) {
			float u = (p.x-64.0)/203.0;
			float axis = 95.0+50.0*u+103.0*u*u;
			fold = cloth(u,p.y-axis,47.0-29.0*clamp(u,0.0,1.0),0.0);
		} else if (p.x > 902.0 && p.x < 1210.0) {
			float u = (p.x-902.0)/257.0;
			float axis = 282.0+99.0*u-10.0*sin(u*8.0);
			fold = cloth(u,p.y-axis,51.0-36.0*clamp(u,0.0,1.0),1.3);
		}
		shift += fold.xy;
		glint += fold.z;

		// The light outer shoots lag behind the woody bough.
		float shoots = max(oval(p,vec2(244.0,14.0),vec2(166.0,76.0)),
				oval(p,vec2(37.0,0.0),vec2(86.0,51.0)));
		shoots = max(shoots,oval(p,vec2(1155.0,24.0),vec2(161.0,87.0)));
		shoots = max(shoots,oval(p,vec2(1331.0,145.0),vec2(175.0,97.0)));
		float flex = seconds*2.28-p.x*0.012+p.y*0.008;
		shift += shoots*vec2(3.1*sin(flex),3.5*cos(flex)+1.3*sin(p.x*0.05-seconds*4.6));
		glint += shoots*0.047*sin(flex*1.9);
		shift.x += oval(p,vec2(831.0,156.0),vec2(32.0,119.0))*2.3*sin(flex);
	}
	if (p.y > 590.0) {
		float petals = max(oval(p,vec2(29.0,705.0),vec2(64.0,76.0)),
				oval(p,vec2(108.0,746.0),vec2(92.0,61.0)));
		petals = max(petals,oval(p,vec2(75.0,867.0),vec2(107.0,64.0)));
		petals = max(petals,oval(p,vec2(210.0,874.0),vec2(71.0,56.0)));
		float bank = oval(p,vec2(1034.0,692.0),vec2(199.0,52.0));
		float stem = 2.9*seconds-p.x*0.016+0.8*sin(p.x*0.042);
		shift += (petals+bank*0.57)*vec2(5.2*sin(stem)+1.1*sin(1.8*stem),1.7*cos(stem));
	}
	vec4 paint = texture(TEXTURE,clamp(UV-shift*gust/canvas,vec2(0.0),vec2(1.0)));
	COLOR = vec4(paint.rgb*(1.0+glint*gust),paint.a);
}
