shader_type spatial;
render_mode unshaded,cull_disabled,blend_add,depth_draw_never,fog_disabled;
uniform float energy=1.;
uniform float stamp;
void fragment(){
    float along=UV.x;
    float tip=UV.y;
    float v=along*along;
    float wave=sin(tip*38.+along*11.+stamp*27.)*.5+.5;
    float flux=sin(tip*147.-along*29.+stamp*41.)*.5+.5;
    float mask=pow(max(0.,1.-abs(tip-.81)),3.)*v;
    float edge=exp(-abs(tip-.81)*165.);
    vec3 col=mix(vec3(.009,.14,1.35),vec3(.32,1.7,1.34),tip);
    ALBEDO=col*(mask*(1.78+wave*.75+.61*flux)+edge*3.3*along)+vec3(1.25)*edge*along;
    ALPHA=energy;
}
