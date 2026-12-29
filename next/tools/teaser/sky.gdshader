shader_type sky;
uniform vec3 zen:source_color;
uniform vec3 rim:source_color;
uniform vec3 sun:source_color;
uniform vec3 dir;
uniform float phase=0.;
uniform float eclipse=0.;
uniform float stamp=0.;
float hash(vec2 p){
    vec3 p3=fract(p.xyx*.1031);p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
float value(vec2 p){
    vec2 g=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(g),hash(g+vec2(1,0)),f.x),mix(hash(g+vec2(0,1)),hash(g+1.),f.x),f.y);
}
float fb(vec2 p){
    float v=0.,a=.5;
    for(int i=0;i<6;i++){
        v+=value(p)*a;p=mat2(vec2(1.66,-1.25),vec2(1.25,1.66))*p+13.;a*=.51;
    }
    return v;
}
void sky(){
    vec3 d=EYEDIR;
    float z=abs(d.y);
    float r=length(d-normalize(dir));
    float h=smoothstep(.0,.78,pow(z,.55));
    vec3 col=mix(rim,zen,h);
    vec2 p=d.xz/(.08+z)*vec2(1.25,2.)+vec2(stamp*.018,0.);
    float c=fb(p+fb(p*.46)*1.4);
    float f=smoothstep(.40,.76,c)*smoothstep(.018,.15,z);
    col=mix(col,mix(zen*.7,rim*1.1,1.-f),f*.67);
    col+=sun*(.034/(r+.078)+max(0.,.25-r)*1.2)*(1.-f*.56);
    col+=sun*(.008/(abs(r-phase)+.012))*(1.-f*.8);
    float disc=1.-smoothstep(phase-.001,phase+.001,r);
    if(phase>.001){
        col=mix(col,mix(sun*(4.+.7*value(d.xy*230.)),zen*.009,eclipse),disc);
        col+=sun*5.*(1.-smoothstep(.0005,.003,abs(r-phase)))*eclipse;
    }
    vec2 s=vec2(atan(d.z,d.x),asin(d.y))*440.;
    col+=step(.996,hash(floor(s)))*(1.-smoothstep(.0,.39,length(fract(s)-.5)))*.53*smoothstep(.15,.5,z);
    COLOR=col;
}
