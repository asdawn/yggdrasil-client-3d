shader_type spatial;
render_mode cull_disabled;
// Ambient glints keep small metal edges and cut stones visible at night.
// The field sun supplies the only moving highlight and shadow.
uniform vec3 enamel:source_color=vec3(1.);
void fragment(){
	vec3 tone=COLOR.rgb;
	float edge=1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	float shine=step(.46,max(tone.r,max(tone.g,tone.b)));
	// Temper the direct sun on snow while retaining the tint of a flask.
	float trim=smoothstep(.14,.48,tone.r-tone.b);
	tone*=mix(enamel,vec3(1.),.21+.76*trim);
	ALBEDO=tone*.67;
	ROUGHNESS=mix(.59,.41,shine);
	METALLIC=.38*shine;
	EMISSION=tone*(.078+.137*shine)+vec3(.2,.23,.31)*edge*edge*shine;
}
