shader_type spatial;
render_mode cull_disabled;
uniform vec3 stone:source_color;
uniform float scale=1.;
uniform float gild=0.;
varying vec3 wp;
varying float side;
float ha(vec3 x){
    vec3 a=fract(x*.1031); a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);
}
float smoothnoise(vec3 p){
    vec3 g=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    vec3 x=vec3(1,0,0),y=vec3(0,1,0),z=vec3(0,0,1);
    return mix(mix(mix(ha(g),ha(g+x),f.x),mix(ha(g+y),ha(g+x+y),f.x),f.y),mix(mix(ha(g+z),ha(g+x+z),f.x),mix(ha(g+y+z),ha(g+1.),f.x),f.y),f.z);
}
void vertex(){side=sign(determinant(mat3(MODEL_MATRIX)));wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz*scale;}
void fragment(){
    float v=smoothnoise(wp*1.9)*.5+smoothnoise(wp*5.)*.24+smoothnoise(wp*17.)*.14+smoothnoise(wp*44.)*.09;
    float grit=smoothnoise(wp*150.);
    float vein=1.-smoothstep(.0,.025,abs(v-.54+.08*sin(wp.y*3.+wp.x)));
    ALBEDO=stone*(.44+v*1.13+.15*grit)*(1.-.27*vein);
    ROUGHNESS=mix(.88,.25,gild)+.1*grit;
    METALLIC=gild*.82;
    NORMAL=normalize(side*NORMAL+vec3(dFdx(v),dFdy(v),0.)*.8);
}
