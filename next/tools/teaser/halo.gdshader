shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled;
uniform vec3 tint:source_color;
uniform float streak=.0;
void vertex(){
    mat4 m=MODEL_MATRIX;
    m[0].xyz=INV_VIEW_MATRIX[0].xyz*length(m[0].xyz);
    m[1].xyz=INV_VIEW_MATRIX[1].xyz*length(m[1].xyz);
    m[2].xyz=INV_VIEW_MATRIX[2].xyz;
    MODELVIEW_MATRIX=VIEW_MATRIX*m;
}
void fragment(){
    vec2 p=UV*2.-1.;
    float r=length(p);
    float a=pow(max(1.-r,0.),3.);
    float b=exp(-r*17.);
    ALBEDO=tint*(a*.69+b*1.48)+vec3(.95*b);
    ALBEDO+=streak*tint*pow(max(0.,1.-abs(p.x)),2.)*exp(-abs(p.y)*74.);
    ALPHA=1.;
}
