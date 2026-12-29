shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float stamp;
float hash(vec2 v) {return fract(sin(dot(v,vec2(36.7455,85.5378)))*1263.128);}
float noise(vec2 v) {
    vec2 p=floor(v),f=fract(v); f=f*f*(3.-2.*f);
    return mix(mix(hash(p),hash(p+vec2(1,0)),f.x),mix(hash(p+vec2(0,1)),hash(p+1.),f.x),f.y);
}
void vertex(){
    MODELVIEW_MATRIX=VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
    vec2 p=vec2(UV.x,1.-UV.y);
    vec2 q=p*vec2(11.,4.)+vec2(stamp*.82,-stamp*4.);
    float a=noise(q)+.5*noise(q*1.8)+.25*noise(q*3.77);
    float v=1.-abs(2.*p.x-1.-.3*p.y+.18*(a-.9));
    float d=v+(.2+.4*p.y)*(a-1.)-p.y*.85-.16;
    ALPHA=smoothstep(-.02,.23,d)*smoothstep(.0,.15,p.y)*(1.-smoothstep(.7,1.,p.y));
    ALBEDO=mix(vec3(2.8,.16,.004),vec3(8.,3.4,.29),smoothstep(.11,.65,d));
}
