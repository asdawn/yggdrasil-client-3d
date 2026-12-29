shader_type spatial;
// Opaque world only. Weather, translucent combat telegraphs, nameplates and
// CanvasLayer UI draw later. Compatibility uses OpenGL clip-space depth.
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform float radiance=0.19;
uniform float shadow=0.33;
uniform vec3 shadow_tint=vec3(.02,.031,.052);
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
float z_at(float depth,mat4 inv){
	vec4 view=inv*vec4(0.,0.,depth*2.-1.,1.);
	return -view.z/view.w;
}
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 pixel=1./VIEWPORT_SIZE;
	float z=z_at(textureLod(depth_map,uv,0.).x,INV_PROJECTION_MATRIX);
	float focal=.5*PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y;
	// Opposed samples cancel the gradient on roads and ramps. Reject far
	// silhouettes so isolated figures don't leave a dark outline on the floor.
	float occlusion=0.;
	for(int i=0;i<8;i++){
		float angle=float(i)*1.9634954;
		float r=.054+.06*float(i);
		vec2 d=vec2(cos(angle),sin(angle))*pixel*max(1.5,r*focal/z);
		vec2 dz=vec2(z-z_at(textureLod(depth_map,uv+d,0.).x,INV_PROJECTION_MATRIX),z-z_at(textureLod(depth_map,uv-d,0.).x,INV_PROJECTION_MATRIX));
		vec2 slopes=clamp(dz/r,vec2(-1.),vec2(1.));
		float horizon=max(.0,slopes.x+slopes.y-.096);
		float range=1.-smoothstep(r*2.4,r*4.9,max(abs(dz.x),abs(dz.y)));
		occlusion+=horizon*range;
	}
	vec3 rgb=textureLod(frame,uv,0.).rgb;
	vec3 small=textureLod(frame,uv,1.4).rgb;
	vec3 wide=textureLod(frame,uv,3.6).rgb;
	vec3 veil=textureLod(frame,uv,5.7).rgb;
	vec3 bloom=max(wide-.61,vec3(0.))*.59+max(veil-.49,vec3(0.))*.76;
	rgb+=clamp((rgb-small)*.11,vec3(-.019),vec3(.024));
	rgb*=1.-min(.57,occlusion*.125*shadow);
	float luma=dot(rgb,vec3(.25,.65,.10));
	rgb=mix(rgb,vec3(luma),.07);
	// Restrained split toning, soft halation and optical edge falloff.
	float low=1.-smoothstep(.07,.58,luma);
	rgb=mix(rgb*rgb*(3.-2.*rgb),rgb,.67)+shadow_tint*low;
	rgb+=bloom*radiance;
	vec2 q=uv-.5;
	rgb*=1.-.225*smoothstep(.082,.55,dot(q,q));
	ALBEDO=rgb;
	ALPHA=1.;
}
