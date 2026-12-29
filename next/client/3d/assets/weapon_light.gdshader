shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, cull_back;

uniform vec4 metal : source_color;
uniform vec4 glint : source_color;
uniform float grade;
uniform float plus;
uniform vec3 axis;
uniform float origin;
uniform float inv_length;
uniform float motion;
varying float extent;

void vertex(){
	extent = (dot(VERTEX, axis) - origin) * inv_length;
}

void fragment(){
	float edge = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))),0.,1.), 2.2);
	float t = TIME * motion;
	float s = clamp(extent, 0.0, 1.0);
	float pulse = .78 + .22 * sin(t * (1.5 + plus * .11) + 3.0 * s);
	float trace = 1.0 - smoothstep(.01, .07 + .003 * plus,
		abs(s - (fract(t*(.17+plus*.021)+.36)*1.4 - .2)));
	float reverse_trace = 1.0 - smoothstep(.008, .06,
		abs(1.0 - s - (fract(t*.41+.27)*1.4 - .2)));
	float cut = pow(abs(sin(s*22.0 - t*2.0)), 16.0);
	float rim = edge * (.04 + .045*grade + .019*plus);
	float core = plus*(.0018+.0014*pulse);
	float light = core + rim*pulse + trace*(.017*plus)*step(3.5,plus);
	light += cut*.12*step(6.5,plus) + reverse_trace*.22*step(11.5,plus);
	light += step(14.5,plus)*(.08+.15*edge);
	// Differentiate matching set blades from excellent weapons of the same hue.
	float etch = smoothstep(.56,.96,s) * (1.0-smoothstep(.97,1.,s));
	float crest = pow(abs(cos(s*43.0)),12.0)*etch;
	if(grade>5.5) {
		light += crest*.34+.065*etch;
		if(grade>6.5)light += edge*.13+.14*etch*reverse_trace;
	}
	ALBEDO = mix(metal.rgb,glint.rgb,clamp(.043*plus+trace*.16,0.0,.78));
	if(grade>5.5)ALBEDO = mix(ALBEDO,vec3(1.,.97,.84),crest*.68);
	ALPHA = min(.86, light);
}
