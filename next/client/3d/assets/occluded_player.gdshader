shader_type spatial;
// Draw after the weather lens, before transparent ground attacks and labels.
// The opaque scene depth belongs to Godot's compatibility (OpenGL) renderer.
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D portrait : repeat_disable, filter_linear;
uniform vec2 extent;
uniform vec3 foot;
uniform float contact = 0.;

void vertex(){
	POSITION=vec4(VERTEX.xy*extent,1.,1.);
}

void fragment(){
	vec2 uv=(SCREEN_UV-.5)/extent+.5;
	vec4 figure=texture(portrait,uv);
	if(figure.a<.01)discard;
	float depth=textureLod(depth_map,SCREEN_UV,0.).x;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth*2.-1.,1.);
	vec3 pos=(INV_VIEW_MATRIX*vec4(view.xyz/view.w,1.)).xyz;
	float ahead=dot(pos.xz-foot.xz,normalize(INV_VIEW_MATRIX[2].xz));
	// Lowering the bull's skull can put the occluder inside the usual
	// depth margin. Blend the nearer cutoff out again as it turns away.
	float cover=smoothstep(mix(.53,.125,contact),mix(.94,.325,contact),ahead);
	vec2 px=1.33/(VIEWPORT_SIZE*extent);
	float edge=min(min(texture(portrait,uv+vec2(px.x,0.)).a,texture(portrait,uv-vec2(px.x,0.)).a),
	               min(texture(portrait,uv+vec2(0.,px.y)).a,texture(portrait,uv-vec2(0.,px.y)).a));
	// At contact a horn can straddle the player's depth. Finish the
	// silhouette without washing out the visible part of the costume.
	cover=max(cover,.81*contact*(1.-edge));
	vec3 base=figure.rgb*.83+vec3(.075,.132,.173);
	ALBEDO=mix(vec3(.65,.921,1.),base,edge);
	ALPHA=figure.a*cover*mix(.96,.76,edge);
}
