// Blend the three rock projections in world space. Reproject each tangent-space
// normal into that plane before perturbing the interpolated surface normal.
vec3 strata(vec3 strata_uv, vec3 strata_axis, sampler2D pigment, sampler2D detail, sampler2D mask, out vec3 bump, out vec2 finish){
	vec3 w=pow(abs(strata_axis),vec3(3.1));
	w/=max(dot(w,vec3(1.)),.001);
	vec2 a=vec2(strata_uv.z,-strata_uv.y);
	vec2 b=strata_uv.xz+vec2(.12,.33);
	vec2 c=vec2(strata_uv.x,-strata_uv.y);
	vec2 x=texture(detail,a).xy*2.-1.;
	vec2 y=texture(detail,b).xy*2.-1.;
	vec2 z=texture(detail,c).xy*2.-1.;
	bump=vec3(0.,x.y,x.x)*w.x+vec3(y.x,0.,-y.y)*w.y+vec3(z.x,z.y,0.)*w.z;
	bump-=strata_axis*dot(bump,strata_axis);
	finish=texture(mask,a).rg*w.x+texture(mask,b).rg*w.y+texture(mask,c).rg*w.z;
	return texture(pigment,a).rgb*w.x+texture(pigment,b).rgb*w.y+texture(pigment,c).rgb*w.z;
}
