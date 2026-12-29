shader_type canvas_item;
render_mode unshaded;

uniform bool folio;

float ring(float r, float radius, float px) {
	return 1.0-smoothstep(px*.15,px,abs(r-radius));
}

float shadow(vec2 p) {
	p *= vec2(2.0,25.0);
	return exp(-dot(p,p)*2.2)*.75;
}

void fragment() {
	vec2 p = (UV-.5)*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.)*1.97;
	float px = SCREEN_PIXEL_SIZE.y * 1.97;
	vec3 col = vec3(.076,.096,.139) + vec3(.077,.139,.148) * exp(-dot(p,p)*.6);
	col += vec3(.062,.07,.075)*exp(-pow(abs(p.y-.77)*10.,2.));
	if (folio) {
		vec2 q = p-vec2(-.85,-.29);
		float a = atan(q.y,q.x);
		float r = length(q);
		col += vec3(.12,.17,.16) * exp(-r*r*2.8);
		float tick = smoothstep(.944,1.,cos(a*96.)) * (1.-smoothstep(.006,.009,abs(r-.598)));
		float dial = ring(r,.574,px) + .55*ring(r,.589,px) + .55*tick + .35*ring(r,.609,px);
		dial += ring(r,.65,px)*.28 + ring(r,.646,px)*.28;
		col += vec3(.81,.61,.28)*dial*.48;
		col *= 1.-shadow(p-vec2(.974,.89));
	} else {
		col *= 1.-shadow(vec2((fract(p.x/1.062+.5)-.5)*1.062,p.y-.80));
	}
	col += .016*(fract(sin(dot(floor(FRAGCOORD.xy),vec2(13.531,77.59)))*43758.54)-.5);
	COLOR = vec4(col,1.);
}
