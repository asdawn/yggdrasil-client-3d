shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 ink:source_color;
uniform vec3 horizon:source_color;
uniform vec3 tint:source_color;
uniform vec3 dir;
uniform float stamp;
uniform float ripple;
varying vec3 wp;
float h(vec2 a){
    vec3 u=fract(a.xyx*vec3(.1031,.11369,.13787));u+=dot(u,u.yzx+19.19);return fract((u.x+u.y)*u.z);
}
float ns(vec2 p){
    vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+1.),f.x),f.y);
}
float sea(vec2 x){
    vec2 p=x*3.;float t=stamp*.84;
    return ns(p*vec2(1.,3.1)+t)*.54+ns(p*vec2(2.6,6.4)-t)*.27+ns(p*vec2(5.,10.)+vec2(-t,t))*.13+ns(p*vec2(14.,19.)-t*1.3)*.06;
}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
    vec3 e=normalize(CAMERA_POSITION_WORLD-wp);
    float d=length(wp.xz);
    float w=sea(wp.xz);
    vec2 slope=vec2(sea(wp.xz+vec2(.014,0.)),sea(wp.xz+vec2(0.,.014)))-w;
    float l=d-ripple;
    float f=smoothstep(-1.,0.,l)*(1.-smoothstep(0.,.21,l))*exp(-.3*d);
    slope+=cos(47.*l)*f*normalize(wp.xz)*.095;
    vec3 n=normalize(vec3(slope.x,1.,slope.y)*vec3(.92,1.,.68));
    vec3 a=reflect(-e,n);
    float r=max(.0,dot(a,normalize(dir)));
    float fres=pow(1.-max(.0,dot(n,e)),3.);
    vec3 color=mix(ink*(.6+w*1.2),horizon*.63,fres);
    color+=tint*(pow(r,65.)*.52+pow(r,820.)*2.1+pow(r,2530.)*2.9);
    color+=tint*pow(abs(sin(l*26.)),12.)*f*1.3;
    color+=tint*.14*exp(-d*2.)*(.3+w);
    ALBEDO=color;
}
