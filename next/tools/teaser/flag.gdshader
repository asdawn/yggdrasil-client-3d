shader_type spatial;
render_mode cull_disabled;
uniform float stamp;
uniform float sway=1.;
uniform vec3 dye:source_color;
void vertex(){
    float a=UV.y;
    VERTEX.z+=a*(sin(UV.x*7.+a*5.+stamp*2.6)*.11+cos(a*8.-stamp*3.1)*.11)*sway;
    VERTEX.x+=a*a*(.35+.18*cos(stamp*2.2+a*4.))*sway;
    VERTEX.y+=abs(UV.x-.5)*.54*a*a*sway;
}
void fragment(){
    float u=min(UV.x,1.-UV.x);
    vec2 v=(UV-.5)*vec2(1.,2.9);
    float r=length(v);
    float border=1.-smoothstep(.006,.012,min(abs(u-.057),abs(u-.087)));
    border+=1.-smoothstep(.009,.016,min(abs(r-.29),abs(r-.21)));
    border+=1.-smoothstep(.009,.021,abs(abs(v.x)*1.65+abs(v.y)*.54-.177));
    float fold=.81+.18*sin(UV.x*17.+UV.y*7.+stamp*2.6);
    ALBEDO=mix(dye,vec3(.9,.51,.115),clamp(border,0.,1.))*fold;
    ROUGHNESS=.72;EMISSION=ALBEDO*.085;
}
