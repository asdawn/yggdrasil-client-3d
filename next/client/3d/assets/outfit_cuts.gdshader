shader_type spatial;
render_mode cull_disabled;

uniform vec4 dye : source_color;
uniform bool metal_piece;
uniform bool intact;
uniform bool piping;
uniform int series;
uniform float facets;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;

// Cool neutrals carry the fabric dye. Preserve the warm fine edging and
// the bright spine of each plate without tinting the character's skin.
void fragment() {
	float edge = smoothstep(0.035, 0.26, COLOR.r - COLOR.b);
	vec3 cloth = mix(dye.rgb, vec3(1.0), metal_piece ? 0.17 : 0.065);
	vec2 coord = UV * (piping ? vec2(1.65,2.0) : vec2(3.5,9.0));
	float surface = texture(grain,coord).r;
	vec3 fabric = COLOR.rgb * cloth * (0.64 + 0.53 * surface);
	if (piping) {
		// Filter fine goldwork out at distance. Keep family borders attached to
		// the garment UVs rather than the world, including during a full stride.
		vec2 p = vec2(UV.x * facets, (UV.y - 0.755)*6.4);
		float width = max(0.017, max(fwidth(p.x),fwidth(p.y)));
		vec2 q = vec2(fract(p.x)-0.5,p.y);
		vec2 a = abs(q);
		float line = abs(a.x+a.y-0.34);
		float jewel = length(q);
		vec3 silk = vec3(0.94,0.65,0.30);
		if (series==1) {
			// Interlocked chevrons.
			line = abs(abs(q.y+0.54*a.x-0.13)-0.093);
		} else if (series==3 || series==9 || series==11 || series==13) {
			// A silver astrolabe, alternating between the star and its ring.
			line = min(abs(length(q)-0.30), abs(max(a.x,a.y)+1.87*min(a.x,a.y)-0.39));
			silk=vec3(0.61,0.82,0.99);
		} else if (series==4 || series==7 || series==12) {
			// Tapered pairs of leaves along a continuous vine.
			float vein = 0.052*cos(q.x*TAU);
			float blade = abs(q.y+0.48*a.x-0.155) - 0.13*max(0.0,1.0-pow(abs(a.x-0.24)*4.5,2.0));
			line = min(abs(q.y-vein-0.14),abs(blade));
			jewel = length(vec2(q.x,q.y-0.19));
			silk=vec3(0.78,0.91,0.46);
		} else if (series==5 || series==8 || series==16) {
			// Scallops with suspended beads.
			line = abs(length(vec2(q.x,q.y+0.32))-0.54);
			line = min(line,abs(a.x+abs(q.y+0.09)-0.145));
			silk=vec3(1.0,0.81,0.47);
		} else if (series==6 || series==10) {
			line=abs(abs(q.x+q.y*0.54)-0.105)+max(0.0,a.y-0.24);
			silk=vec3(0.52,0.66,0.81);
		} else if (series==14) {
			line=abs(length(q)-0.299);
			line=min(line,abs(length(q-vec2(0.11,-0.064))-0.18));
			silk=vec3(0.85,0.93,1.0);
		} else if (series==15) {
			line=abs(abs(q.y+0.145*sin(TAU*q.x))-0.089);
			silk=vec3(0.35,0.95,0.93);
		}
		float stitch = 1.0-smoothstep(0.022,0.022+width,line);
		float seed = 1.0-smoothstep(0.056,0.056+width,jewel);
		float fade = 1.0-smoothstep(0.135,0.405,width);
		fabric = mix(fabric,silk,fade*max(0.73*stitch,seed));
	}
	vec3 thread = mix(COLOR.rgb,vec3(1.0,0.68,0.27),0.25);
	ALBEDO = mix(fabric,thread,edge) * (intact ? 1.0 : 0.39);
	METALLIC = mix(metal_piece ? 0.55 : 0.035,0.71,edge);
	ROUGHNESS = mix(metal_piece ? 0.33 : 0.65,0.29,edge);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
